extends Node
## Visual check: opens every screen and saves a screenshot of each.
##   Godot --resolution 1280x720 -- --autotest=tour [--shots=C:/path]
## Uses a temporary save file so real progress is untouched.


func _ready() -> void:
	var runner := TourRunner.new()
	get_tree().root.add_child.call_deferred(runner)


class TourRunner extends Node:
	var out := "user://shots"

	func _ready() -> void:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shots="):
				out = arg.get_slice("=", 1)
		DirAccess.make_dir_recursive_absolute(out)
		SaveManager.save_path = "user://tour_save.cfg"
		SaveManager.reset_progress()
		SaveManager.complete_level(1, 3)
		SaveManager.complete_level(2, 2)
		SaveManager.complete_level(3, 1)
		SaveManager.add_coins(480)
		SaveManager.add_stat("wins", 3)
		SaveManager.add_stat("headshots", 2)
		await _run()

	func _shot(name: String, wait: float) -> void:
		await get_tree().create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join(name + ".png"))
		print("shot: ", name)

	func _open(path: String) -> void:
		get_tree().change_scene_to_file(path)

	func _run() -> void:
		var screens := [
			["01_title", "res://scenes/menus/title.tscn"],
			["02_main_menu", "res://scenes/menus/main_menu.tscn"],
			["03_level_select", "res://scenes/menus/level_select.tscn"],
			["04_character_select", "res://scenes/menus/character_select.tscn"],
			["05_quick_match", "res://scenes/menus/quick_match.tscn"],
			["06_weapons", "res://scenes/menus/weapons.tscn"],
			["07_shop", "res://scenes/menus/shop.tscn"],
			["08_settings", "res://scenes/menus/settings.tscn"],
			["09_how_to_play", "res://scenes/menus/how_to_play.tscn"],
			["10_credits", "res://scenes/menus/credits.tscn"],
			["11_lobby", "res://scenes/multiplayer/lobby.tscn"],
		]
		Session.char_select_context = {"slot": "main", "return": "res://scenes/menus/main_menu.tscn", "mode": "quick"}
		for s in screens:
			_open(s[1])
			await _shot(s[0], 1.2)
		# Campaign intro card (level goal shown on level start).
		Session.autotest = ""
		Session.setup_campaign(1)
		_open("res://scenes/gameplay/battle.tscn")
		await _shot("12_battle_intro", 1.5)
		# Every arena in action (AI vs AI).
		Session.autotest = "tour"
		var chars := ["thor", "zeus", "robin", "hercules", "circe", "loki", "vex", "morpheus", "max_alloy", "phantom"]
		var i := 0
		for arena in GameDB.ARENA_IDS:
			Session.quick_cfg = {"p1": chars[i], "p2": chars[(i + 3) % chars.size()], "arena": arena, "ai": 3}
			Session.setup_quick()
			Session.fighters[0]["controller"] = "ai"
			_open("res://scenes/gameplay/battle.tscn")
			await _shot("2%d_arena_%s" % [i, arena], 2.6)
			i += 1
		# Result screen
		Session.autotest = ""
		Session.setup_campaign(2)
		Session.last_result = {"mode": "campaign", "won": true, "winner": 0, "level": 2, "stars": 3,
			"unlocked_level": 3, "unlocked_character": "robin", "finish": "FATALITY", "draw": false,
			"winner_name": "Player", "arena": "Dune Sea", "coins": 165,
			"coin_lines": [["Victory", 50], ["Headshots x2", 20], ["Fatality", 40], ["Level clear (first time)", 70]]}
		_open("res://scenes/menus/result.tscn")
		await _shot("40_result", 2.2)
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tour_save.cfg"))
		print("TOUR DONE -> ", ProjectSettings.globalize_path(out))
		get_tree().quit(0)
