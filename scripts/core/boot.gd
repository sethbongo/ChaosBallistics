extends Control
## First scene: everything is already loaded by the autoloads (save file,
## database, theme). Decides where to go next.


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UITheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	await get_tree().process_frame
	match Session.autotest:
		"ai_match":
			# Automated check: an AI-vs-AI quick match must finish without errors.
			Session.quick_cfg = {"p1": "thor", "p2": "robin", "arena": "volcano", "ai": 3}
			Session.setup_quick()
			Session.fighters[0]["controller"] = "ai"
			Session.fighters[0]["ai"] = 3
			get_tree().change_scene_to_file("res://scenes/gameplay/battle.tscn")
		"host":
			get_tree().change_scene_to_file("res://scenes/multiplayer/lobby.tscn")
		"client":
			get_tree().change_scene_to_file("res://scenes/multiplayer/lobby.tscn")
		"tour":
			get_tree().change_scene_to_file("res://tests/screen_tour.tscn")
		"touch":
			Session.quick_cfg = {"p1": "robin", "p2": "thor", "arena": "school", "ai": 0}
			Session.setup_quick()
			var probe: Node = load("res://tests/touch_probe.gd").new()
			get_tree().root.add_child(probe)
			get_tree().change_scene_to_file("res://scenes/gameplay/battle.tscn")
		_:
			AudioManager.play_music("menu")
			get_tree().change_scene_to_file("res://scenes/menus/title.tscn")
