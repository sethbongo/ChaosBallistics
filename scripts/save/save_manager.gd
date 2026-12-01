extends Node
## SaveManager (autoload): stores all player progression locally on the device.
##
## Data is written to `user://save.cfg` with Godot's ConfigFile. On Android,
## user:// is the app's private storage folder, so progress survives closing
## the app and works with no internet connection at all.
##
## The unlock rule is simple and testable:
##   level 1 is always unlocked; clearing level n unlocks level n + 1.

signal coins_changed(total: int)
signal progress_changed

const DEFAULT_PATH := "user://save.cfg"
const SAVE_VERSION := 1

const DEFAULT_SETTINGS := {
	"sound_on": true,
	"music_volume": 0.7,
	"sfx_volume": 0.9,
	"voice_volume": 0.8,
	"vibration": true,
	"screen_shake": true,
	"aim_guide": 1,          # 0 = off, 1 = short, 2 = long (trajectory preview length)
	"turn_timer": true,
	"player_name": "Player",
	"tutorial_done": false,
	"large_text": false,
}

## Cosmetics that can be bought with Chaos Coins (no real-money purchases).
const TRAILS := {
	"default": {"name": "Classic", "cost": 0, "color": Color(1, 1, 1, 0.5)},
	"fire": {"name": "Fire Trail", "cost": 150, "color": Color(1.0, 0.45, 0.1, 0.8)},
	"rainbow": {"name": "Rainbow Trail", "cost": 300, "color": Color(1, 1, 1, 0.9)},
	"frost": {"name": "Frost Trail", "cost": 150, "color": Color(0.6, 0.9, 1.0, 0.8)},
	"shadow": {"name": "Shadow Trail", "cost": 200, "color": Color(0.25, 0.1, 0.35, 0.85)},
}
const SKINS := {
	"default": {"name": "Classic", "cost": 0},
	"gold": {"name": "Golden", "cost": 250},
	"shadow": {"name": "Shadow", "cost": 250},
	"neon": {"name": "Neon", "cost": 350},
}
## Challenges reward coins once their stat reaches the goal.
const CHALLENGES := [
	{"id": "first_win", "name": "First Victory", "stat": "wins", "goal": 1, "reward": 50},
	{"id": "headhunter", "name": "Headhunter: 5 headshots", "stat": "headshots", "goal": 5, "reward": 100},
	{"id": "finisher", "name": "Finisher: 3 Fatalities", "stat": "fatalities", "goal": 3, "reward": 150},
	{"id": "stylish", "name": "Show-off: 5 style shots", "stat": "style_shots", "goal": 5, "reward": 120},
	{"id": "specialist", "name": "Specialist: 10 special hits", "stat": "special_hits", "goal": 10, "reward": 120},
	{"id": "veteran", "name": "Veteran: win 10 matches", "stat": "wins", "goal": 10, "reward": 200},
	{"id": "demolition", "name": "Demolition: destroy 10 objects", "stat": "objects_destroyed", "goal": 10, "reward": 100},
	{"id": "champion", "name": "Champion: clear the campaign", "stat": "campaign_clears", "goal": 1, "reward": 500},
]

var save_path: String = DEFAULT_PATH

# ---- saved data -------------------------------------------------------------
var unlocked_levels: int = 1                 # highest campaign level the player may open
var completed_levels: Dictionary = {}        # level (int) -> best stars (1..3)
var coins: int = 0
var selected_character: String = "rascal"
var unlocked_characters: Array = []
var settings: Dictionary = DEFAULT_SETTINGS.duplicate(true)
var campaign_progress: int = 1               # level the player should play next
var owned_trails: Array = ["default"]
var owned_skins: Array = ["default"]
var equipped_trail: String = "default"
var equipped_skin: String = "default"
var stats: Dictionary = {}
var claimed_challenges: Array = []


func _ready() -> void:
	load_game()


# ---- level progression --------------------------------------------------------

func is_level_unlocked(level: int) -> bool:
	return level >= 1 and level <= unlocked_levels


func is_level_completed(level: int) -> bool:
	return completed_levels.has(level)


func get_stars(level: int) -> int:
	return int(completed_levels.get(level, 0))


func total_stars() -> int:
	var t := 0
	for k in completed_levels:
		t += int(completed_levels[k])
	return t


## Call when the player clears a campaign level. Saves immediately.
## Returns what changed so the result screen can celebrate it.
func complete_level(level: int, stars: int, total_levels: int = -1) -> Dictionary:
	if total_levels < 0:
		total_levels = GameDB.level_count()
	stars = clampi(stars, 1, 3)
	var result := {"first_clear": not completed_levels.has(level), "unlocked_level": 0, "unlocked_character": ""}
	if not is_level_unlocked(level) or level > total_levels:
		result["first_clear"] = false
		return result   # a locked level can never be completed
	completed_levels[level] = maxi(stars, int(completed_levels.get(level, 0)))
	if level >= unlocked_levels and level < total_levels:
		unlocked_levels = level + 1
		result["unlocked_level"] = level + 1
	campaign_progress = mini(maxi(campaign_progress, level + 1), total_levels)
	# Characters tied to this level become playable.
	for id in GameDB.CHARACTER_IDS:
		var c := GameDB.get_character(id)
		if c and c.unlock_level == level and not unlocked_characters.has(id):
			unlocked_characters.append(id)
			result["unlocked_character"] = id
	if level == total_levels and result["first_clear"]:
		add_stat("campaign_clears", 1)
	save_game()
	progress_changed.emit()
	return result


# ---- characters & coins -------------------------------------------------------

func is_character_unlocked(id: String) -> bool:
	return unlocked_characters.has(id)


func unlock_character(id: String) -> void:
	if not unlocked_characters.has(id):
		unlocked_characters.append(id)
		save_game()


func buy_character(id: String) -> bool:
	var c := GameDB.get_character(id)
	if c == null or c.unlock_cost <= 0 or is_character_unlocked(id):
		return false
	if not spend_coins(c.unlock_cost):
		return false
	unlock_character(id)
	return true


func add_coins(amount: int) -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	save_game()
	coins_changed.emit(coins)


func spend_coins(amount: int) -> bool:
	if amount < 0 or coins < amount:
		return false
	coins -= amount
	save_game()
	coins_changed.emit(coins)
	return true


func buy_cosmetic(kind: String, id: String) -> bool:
	var table: Dictionary = TRAILS if kind == "trail" else SKINS
	var owned: Array = owned_trails if kind == "trail" else owned_skins
	if not table.has(id) or owned.has(id):
		return false
	if not spend_coins(int(table[id]["cost"])):
		return false
	owned.append(id)
	save_game()
	return true


func equip_cosmetic(kind: String, id: String) -> void:
	if kind == "trail" and owned_trails.has(id):
		equipped_trail = id
	elif kind == "skin" and owned_skins.has(id):
		equipped_skin = id
	save_game()


# ---- stats & challenges -------------------------------------------------------

func add_stat(stat: String, amount: int = 1) -> void:
	stats[stat] = int(stats.get(stat, 0)) + amount


func get_stat(stat: String) -> int:
	return int(stats.get(stat, 0))


func challenge_ready(ch: Dictionary) -> bool:
	return get_stat(ch["stat"]) >= int(ch["goal"]) and not claimed_challenges.has(ch["id"])


func claim_challenge(id: String) -> int:
	for ch in CHALLENGES:
		if ch["id"] == id and challenge_ready(ch):
			claimed_challenges.append(id)
			add_coins(int(ch["reward"]))
			return int(ch["reward"])
	return 0


# ---- settings -----------------------------------------------------------------

func get_setting(key: String) -> Variant:
	return settings.get(key, DEFAULT_SETTINGS.get(key))


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	save_game()


# ---- persistence --------------------------------------------------------------

func default_unlocked_characters() -> Array:
	var out: Array = []
	for id in GameDB.CHARACTER_IDS:
		var c := GameDB.get_character(id)
		if c and c.is_default_unlocked():
			out.append(id)
	return out


func reset_progress() -> void:
	unlocked_levels = 1
	completed_levels = {}
	coins = 0
	selected_character = "rascal"
	unlocked_characters = default_unlocked_characters()
	campaign_progress = 1
	owned_trails = ["default"]
	owned_skins = ["default"]
	equipped_trail = "default"
	equipped_skin = "default"
	stats = {}
	claimed_challenges = []
	var keep_name: String = str(settings.get("player_name", "Player"))
	settings = DEFAULT_SETTINGS.duplicate(true)
	settings["player_name"] = keep_name
	save_game()
	progress_changed.emit()
	coins_changed.emit(coins)


func save_game() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("progress", "unlocked_levels", unlocked_levels)
	cfg.set_value("progress", "completed_levels", completed_levels)
	cfg.set_value("progress", "campaign_progress", campaign_progress)
	cfg.set_value("player", "coins", coins)
	cfg.set_value("player", "selected_character", selected_character)
	cfg.set_value("player", "unlocked_characters", unlocked_characters)
	cfg.set_value("player", "owned_trails", owned_trails)
	cfg.set_value("player", "owned_skins", owned_skins)
	cfg.set_value("player", "equipped_trail", equipped_trail)
	cfg.set_value("player", "equipped_skin", equipped_skin)
	cfg.set_value("player", "stats", stats)
	cfg.set_value("player", "claimed_challenges", claimed_challenges)
	cfg.set_value("settings", "values", settings)
	var err := cfg.save(save_path)
	if err != OK:
		push_warning("Could not save progress (%d)" % err)
	return err == OK


func load_game() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		# First launch (or unreadable file): start fresh and create the file.
		reset_progress()
		return false
	unlocked_levels = int(cfg.get_value("progress", "unlocked_levels", 1))
	completed_levels = _int_keys(cfg.get_value("progress", "completed_levels", {}))
	campaign_progress = int(cfg.get_value("progress", "campaign_progress", 1))
	coins = int(cfg.get_value("player", "coins", 0))
	selected_character = str(cfg.get_value("player", "selected_character", "rascal"))
	unlocked_characters = cfg.get_value("player", "unlocked_characters", default_unlocked_characters())
	owned_trails = cfg.get_value("player", "owned_trails", ["default"])
	owned_skins = cfg.get_value("player", "owned_skins", ["default"])
	equipped_trail = str(cfg.get_value("player", "equipped_trail", "default"))
	equipped_skin = str(cfg.get_value("player", "equipped_skin", "default"))
	stats = cfg.get_value("player", "stats", {})
	claimed_challenges = cfg.get_value("player", "claimed_challenges", [])
	settings = DEFAULT_SETTINGS.duplicate(true)
	var stored: Dictionary = cfg.get_value("settings", "values", {})
	for k in stored:
		settings[k] = stored[k]
	# Make sure default characters are always available (e.g. after an update).
	for id in default_unlocked_characters():
		if not unlocked_characters.has(id):
			unlocked_characters.append(id)
	unlocked_levels = clampi(unlocked_levels, 1, GameDB.level_count())
	if not GameDB.characters.has(selected_character):
		selected_character = "rascal"
	return true


func _int_keys(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[int(k)] = int(d[k])
	return out
