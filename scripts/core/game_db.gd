extends Node
## GameDB (autoload): central registry of characters, weapons, arenas and the
## campaign level list. Paths are listed explicitly because exported Android
## builds cannot reliably scan res:// folders.

const CHARACTER_IDS: Array[String] = [
	"rascal", "circe", "loki", "hercules", "ashen_spartan", "noodle_pup",
	"pip", "robin", "thor", "butcher", "sunny_gills", "poseidon",
	"vex", "morpheus", "max_alloy", "zeus", "dr_taffy", "phantom",
]

const ARENA_IDS: Array[String] = [
	"school", "desert", "volcano", "prison", "underwater",
	"atlantis", "vegas", "moon", "mars", "sun",
]

## Shared weapons every fighter carries next to their signature weapon.
const SHARED_WEAPON_IDS: Array[String] = ["chaos_bomb", "boing_grenade", "spark_bolt"]

## Campaign: one level per arena, each harder or with a new mechanic.
## ai: 0 = easy .. 3 = brutal. enemy_hp lets later bosses be tougher.
const CAMPAIGN: Array[Dictionary] = [
	{"arena": "school", "enemy": "pip", "ai": 0, "enemy_hp": 80, "reward": 60,
		"goal": "Defeat Pip the Brave. Learn to aim: drag back, release to fire!"},
	{"arena": "desert", "enemy": "robin", "ai": 0, "enemy_hp": 90, "reward": 70,
		"goal": "Defeat Robin Hood. Watch the wind arrow - it is strong here."},
	{"arena": "volcano", "enemy": "thor", "ai": 1, "enemy_hp": 100, "reward": 80,
		"goal": "Defeat Thor. Knock him toward the lava!"},
	{"arena": "prison", "enemy": "butcher", "ai": 1, "enemy_hp": 100, "reward": 90,
		"goal": "Defeat the Prison Butcher. Bank shots off the steel walls."},
	{"arena": "underwater", "enemy": "sunny_gills", "ai": 1, "enemy_hp": 110, "reward": 100,
		"goal": "Defeat Sunny Gills. Water drag slows every shot - add power."},
	{"arena": "atlantis", "enemy": "poseidon", "ai": 2, "enemy_hp": 110, "reward": 120,
		"goal": "Defeat Poseidon in his own palace. Mind the currents."},
	{"arena": "vegas", "enemy": "vex", "ai": 2, "enemy_hp": 115, "reward": 130,
		"goal": "Defeat Vex Nocturne. Smash slot machines for coins!"},
	{"arena": "moon", "enemy": "morpheus", "ai": 2, "enemy_hp": 120, "reward": 140,
		"goal": "Defeat Morpheus. Low gravity - use much less power."},
	{"arena": "mars", "enemy": "max_alloy", "ai": 3, "enemy_hp": 125, "reward": 160,
		"goal": "Defeat Max Alloy on the cliffs of Mars."},
	{"arena": "sun", "enemy": "zeus", "ai": 3, "enemy_hp": 140, "reward": 250,
		"goal": "FINAL BOSS: Defeat Zeus on the surface of the Sun!"},
]

const AI_NAMES := ["EASY", "NORMAL", "HARD", "BRUTAL"]

var characters: Dictionary = {}  # id -> CharacterData
var arenas: Dictionary = {}      # id -> ArenaData
var weapons: Dictionary = {}     # id -> WeaponData (shared + signature)


func _ready() -> void:
	load_all()


func load_all() -> void:
	if not characters.is_empty():
		return
	for id in CHARACTER_IDS:
		var c := load("res://resources/characters/%s.tres" % id) as CharacterData
		if c == null:
			push_error("Missing character resource: " + id)
			continue
		characters[id] = c
		if c.weapon:
			weapons[c.weapon.id] = c.weapon
	for id in ARENA_IDS:
		var a := load("res://resources/arenas/%s.tres" % id) as ArenaData
		if a:
			arenas[id] = a
	for id in SHARED_WEAPON_IDS + ["bubble_mine"]:
		var w := load("res://resources/weapons/%s.tres" % id) as WeaponData
		if w:
			weapons[id] = w


func get_character(id: String) -> CharacterData:
	load_all()
	return characters.get(id, characters.get("rascal")) as CharacterData


func get_arena(id: String) -> ArenaData:
	load_all()
	return arenas.get(id, arenas.get("school")) as ArenaData


func get_weapon(id: String) -> WeaponData:
	load_all()
	return weapons.get(id) as WeaponData


## The weapon bar for a fighter: signature first, then the shared weapons.
func loadout_for(char_id: String) -> Array[WeaponData]:
	var out: Array[WeaponData] = []
	var c := get_character(char_id)
	if c and c.weapon:
		out.append(c.weapon)
	for id in SHARED_WEAPON_IDS:
		var w := get_weapon(id)
		if w:
			out.append(w)
	return out


func level_count() -> int:
	return CAMPAIGN.size()


func level_info(level: int) -> Dictionary:
	## level is 1-based.
	if level < 1 or level > CAMPAIGN.size():
		return {}
	return CAMPAIGN[level - 1]


## Which campaign level unlocks a character (0 = none).
func character_unlock_level(id: String) -> int:
	var c := get_character(id)
	return c.unlock_level if c else 0
