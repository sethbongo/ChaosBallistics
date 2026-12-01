extends Control
## Quick Match (you vs CPU) and Local VS (two players, one phone) setup:
## pick fighters, stage and CPU difficulty, then FIGHT.

var _local := false
var _cfg: Dictionary
var _stage_name: Label
var _stage_desc: Label
var _thumb: TextureRect
var _diff_btn: Button


func _ready() -> void:
	_local = Session.char_select_context.get("mode", "quick") == "local"
	_cfg = Session.local_cfg if _local else Session.quick_cfg
	if _cfg["p1"] == "":
		_cfg["p1"] = SaveManager.selected_character
	var root := UITheme.screen_root(self, 8, "school")
	root.add_child(UITheme.header("LOCAL VERSUS" if _local else "QUICK MATCH", go_back))
	var body := UITheme.hbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	body.add_child(_fighter_slot("1P" if _local else "YOU", "p1", false))
	var mid := UITheme.vbox(5)
	mid.custom_minimum_size = Vector2(220, 0)
	mid.add_child(UITheme.label("STAGE", 8, UITheme.CYAN))
	var frame := UITheme.panel("steel")
	_thumb = TextureRect.new()
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_thumb.custom_minimum_size = Vector2(200, 80)
	frame.add_child(_thumb)
	mid.add_child(frame)
	var arow := UITheme.hbox(4)
	var prev := UITheme.button("<", "blue", Vector2(34, 28), 16)
	prev.pressed.connect(_cycle.bind(-1))
	_stage_name = UITheme.label("", 8, UITheme.GOLD)
	_stage_name.custom_minimum_size = Vector2(140, 0)
	var nxt := UITheme.button(">", "blue", Vector2(34, 28), 16)
	nxt.pressed.connect(_cycle.bind(1))
	arow.add_child(prev)
	arow.add_child(_stage_name)
	arow.add_child(nxt)
	mid.add_child(arow)
	_stage_desc = UITheme.body("", 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_stage_desc.custom_minimum_size = Vector2(216, 40)
	mid.add_child(_stage_desc)
	if not _local:
		_diff_btn = UITheme.button("", "steel", Vector2(216, 28))
		_diff_btn.pressed.connect(func() -> void:
			_cfg["ai"] = (int(_cfg["ai"]) + 1) % 4
			_refresh())
		mid.add_child(_diff_btn)
	var start := UITheme.button("FIGHT!", "red", Vector2(216, 34), 16)
	start.pressed.connect(_start)
	mid.add_child(start)
	body.add_child(mid)
	body.add_child(_fighter_slot("2P" if _local else "CPU", "p2", true))
	_refresh()


func _fighter_slot(title: String, key: String, flip: bool) -> Control:
	var p := UITheme.panel("red" if key == "p2" else "steel")
	var v := UITheme.vbox(3)
	p.add_child(v)
	v.add_child(UITheme.label(title, 16, UITheme.RED if key == "p2" else UITheme.CYAN))
	var por := CharacterPortrait.new()
	por.char_id = _cfg[key]
	por.flipped = flip
	por.px_scale = 2
	por.custom_minimum_size = Vector2(128, 128)
	v.add_child(por)
	var c := GameDB.get_character(_cfg[key])
	var nm := UITheme.label(c.display_name.to_upper(), 8, UITheme.TEXT)
	nm.custom_minimum_size = Vector2(150, 0)
	nm.clip_text = true
	v.add_child(nm)
	v.add_child(UITheme.label(c.weapon.special_name.to_upper(), 8, UITheme.DIM))
	var b := UITheme.button("CHANGE", "blue", Vector2(130, 26))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		Session.char_select_context = {"slot": ("local_" if _local else "quick_") + key,
			"return": "res://scenes/menus/quick_match.tscn", "mode": "local" if _local else "quick"}
		SceneRouter.goto("res://scenes/menus/character_select.tscn"))
	v.add_child(b)
	return p


func _cycle(d: int) -> void:
	var ids := GameDB.ARENA_IDS
	var i := ids.find(_cfg["arena"])
	_cfg["arena"] = ids[(i + d + ids.size()) % ids.size()]
	_refresh()


func _refresh() -> void:
	var a := GameDB.get_arena(_cfg["arena"])
	_stage_name.text = a.display_name.to_upper()
	_stage_desc.text = a.mechanic_text.to_upper()
	_thumb.texture = preload("res://scripts/ui/level_select.gd").thumbnail(a.id, 196, 76)
	if _diff_btn:
		_diff_btn.text = "CPU LEVEL: " + GameDB.AI_NAMES[int(_cfg["ai"])]


func _start() -> void:
	if _local:
		Session.setup_local()
	else:
		Session.setup_quick()
	SceneRouter.goto("res://scenes/gameplay/battle.tscn")


func go_back() -> void:
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
