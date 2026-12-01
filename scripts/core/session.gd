extends Node
## Session (autoload): settings for the match that is about to start, plus the
## result of the last match. Nothing here is saved to disk (see SaveManager).

const MODE_CAMPAIGN := "campaign"
const MODE_QUICK := "quick"
const MODE_LOCAL := "local"
const MODE_ONLINE := "online"

var mode: String = MODE_QUICK
var level: int = 0                 # campaign level (1-based), 0 when not in campaign
var arena_id: String = "school"
var match_seed: int = 1
## One entry per fighter slot:
## {char_id, controller ("human"|"ai"|"remote"), name, ai (0..3), hp}
var fighters: Array = []
var last_result: Dictionary = {}

## Remembered menu choices so screens reopen the way the player left them.
var quick_cfg := {"p1": "", "p2": "thor", "arena": "school", "ai": 1}
var local_cfg := {"p1": "", "p2": "robin", "arena": "desert"}
## Set before opening the character select screen.
var char_select_context := {"slot": "main", "return": "res://scenes/menus/main_menu.tscn"}

## Command-line autotest mode ("", "ai_match", "host", "client"), used by the
## automated end-to-end checks in tests/ and docs/TESTING.md.
var autotest: String = ""
var autotest_ip: String = "127.0.0.1"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autotest="):
			autotest = arg.get_slice("=", 1)
		elif arg.begins_with("--ip="):
			autotest_ip = arg.get_slice("=", 1)


func new_seed() -> int:
	return randi() % 1000000 + 1


func setup_campaign(lvl: int) -> void:
	var info := GameDB.level_info(lvl)
	mode = MODE_CAMPAIGN
	level = lvl
	arena_id = info.get("arena", "school")
	match_seed = 1000 + lvl * 7919  # same map every attempt of a level
	fighters = [
		_fighter(SaveManager.selected_character, "human", SaveManager.get_setting("player_name"), 0, 100),
		_fighter(info.get("enemy", "thor"), "ai", "", int(info.get("ai", 1)), int(info.get("enemy_hp", 100))),
	]


func setup_quick() -> void:
	mode = MODE_QUICK
	level = 0
	arena_id = quick_cfg["arena"]
	match_seed = new_seed()
	var p1: String = quick_cfg["p1"] if quick_cfg["p1"] != "" else SaveManager.selected_character
	fighters = [
		_fighter(p1, "human", SaveManager.get_setting("player_name"), 0, 100),
		_fighter(quick_cfg["p2"], "ai", "", int(quick_cfg["ai"]), 100),
	]


func setup_local() -> void:
	mode = MODE_LOCAL
	level = 0
	arena_id = local_cfg["arena"]
	match_seed = new_seed()
	var p1: String = local_cfg["p1"] if local_cfg["p1"] != "" else SaveManager.selected_character
	fighters = [
		_fighter(p1, "human", "PLAYER 1", 0, 100),
		_fighter(local_cfg["p2"], "human", "PLAYER 2", 0, 100),
	]


## cfg comes from the host: {seed, arena, chars:[a,b], names:[a,b]}
func setup_online(cfg: Dictionary, my_slot: int) -> void:
	mode = MODE_ONLINE
	level = 0
	arena_id = cfg.get("arena", "school")
	match_seed = int(cfg.get("seed", 1))
	var chars: Array = cfg.get("chars", ["rascal", "thor"])
	var names: Array = cfg.get("names", ["HOST", "GUEST"])
	fighters = []
	for i in 2:
		var ctrl := "human" if i == my_slot else "remote"
		if autotest != "" and i == my_slot:
			ctrl = "ai"  # automated network test: let the AI play for us
		fighters.append(_fighter(chars[i], ctrl, names[i], 2, 100))


func _fighter(char_id: String, controller: String, fname: String, ai: int, hp: int) -> Dictionary:
	var c := GameDB.get_character(char_id)
	if fname == "":
		fname = c.display_name if c else char_id
	return {"char_id": char_id, "controller": controller, "name": fname, "ai": ai, "hp": hp}


func is_online() -> bool:
	return mode == MODE_ONLINE
