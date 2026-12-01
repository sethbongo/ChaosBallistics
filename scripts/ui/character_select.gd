extends Control
## Arcade roster screen: big portrait + full-body sprite + stats on the left,
## a 6x3 grid of face tiles on the right with a blinking selection cursor.
##
## Session.char_select_context decides what SELECT does:
##   {"slot": "main" | "quick_p1" | "quick_p2" | "local_p1" | "local_p2" | "online", "return": scene}

var _ctx: Dictionary
var _current := ""
var _tiles: Dictionary = {}     # id -> Button
var _portrait: CharacterPortrait
var _sprite: CharacterPortrait
var _name: Label
var _title: Label
var _info: VBoxContainer
var _action: Control
var _t := 0.0


func _ready() -> void:
	_ctx = Session.char_select_context
	var slot: String = _ctx.get("slot", "main")
	_current = _initial_for(slot)
	var title := "SELECT YOUR FIGHTER"
	match slot:
		"quick_p2": title = "SELECT OPPONENT"
		"local_p1": title = "PLAYER 1 SELECT"
		"local_p2": title = "PLAYER 2 SELECT"
	var root := UITheme.screen_root(self, 8, "prison")
	root.add_child(UITheme.header(title, go_back))
	var body := UITheme.hbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# left: selected fighter
	var left := UITheme.panel("gold")
	left.custom_minimum_size = Vector2(250, 0)
	var lv := UITheme.vbox(4)
	lv.alignment = BoxContainer.ALIGNMENT_BEGIN
	left.add_child(lv)
	var hero := UITheme.hbox(4)
	_portrait = CharacterPortrait.new()
	_portrait.px_scale = 2
	_portrait.custom_minimum_size = Vector2(128, 128)
	hero.add_child(_portrait)
	_sprite = CharacterPortrait.new()
	_sprite.mode = "sprite"
	_sprite.px_scale = 2
	_sprite.anim = "idle"
	_sprite.custom_minimum_size = Vector2(100, 128)
	hero.add_child(_sprite)
	lv.add_child(hero)
	_name = UITheme.label("", 16, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	_name.clip_text = true
	lv.add_child(_name)
	_title = UITheme.label("", 8, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	lv.add_child(_title)
	_info = UITheme.vbox(3)
	_info.alignment = BoxContainer.ALIGNMENT_BEGIN
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_info)
	body.add_child(left)

	# right: roster grid
	var right := UITheme.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	for id in GameDB.CHARACTER_IDS:
		grid.add_child(_tile(id))
	var gc := CenterContainer.new()
	gc.add_child(grid)
	right.add_child(gc)
	_action = UITheme.vbox(4)
	right.add_child(_action)
	body.add_child(right)
	_show(_current)


func _initial_for(slot: String) -> String:
	match slot:
		"quick_p1":
			return Session.quick_cfg["p1"] if Session.quick_cfg["p1"] != "" else SaveManager.selected_character
		"quick_p2":
			return Session.quick_cfg["p2"]
		"local_p1":
			return Session.local_cfg["p1"] if Session.local_cfg["p1"] != "" else SaveManager.selected_character
		"local_p2":
			return Session.local_cfg["p2"]
	return SaveManager.selected_character


func _usable(id: String) -> bool:
	# Any fighter can be the computer opponent; players need it unlocked.
	return _ctx.get("slot", "main") == "quick_p2" or SaveManager.is_character_unlocked(id)


func _tile(id: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(46, 46)
	b.focus_mode = Control.FOCUS_NONE
	UITheme.restyle(b, "steel")
	var face := CharacterPortrait.new()
	face.mode = "face"
	face.px_scale = 1
	face.char_id = id
	face.locked = not _usable(id)
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(face)
	b.pressed.connect(func() -> void:
		AudioManager.play("ui_click")
		_show(id))
	_tiles[id] = b
	return b


var _blink := -1


func _process(delta: float) -> void:
	_t += delta
	var on := int(_t * 4.0) % 2
	if _tiles.has(_current) and on != _blink:
		_blink = on
		UITheme.restyle(_tiles[_current], "gold" if on == 0 else "red")


func _show(id: String) -> void:
	if _tiles.has(_current):
		UITheme.restyle(_tiles[_current], "steel")
	_current = id
	var ch := GameDB.get_character(id)
	var w := ch.weapon
	var usable := _usable(id)
	_portrait.char_id = id
	_portrait.locked = not usable
	_portrait.skin = SaveManager.equipped_skin if _ctx.get("slot", "main") in ["main", "online"] else "default"
	_sprite.char_id = id
	_sprite.locked = not usable
	_name.text = ch.display_name.to_upper()
	_title.text = ch.title
	for c in _info.get_children():
		c.queue_free()
	var wrow := UITheme.hbox(4)
	wrow.alignment = BoxContainer.ALIGNMENT_BEGIN
	var icon := WeaponIcon.new()
	icon.weapon = w
	icon.px_scale = 1
	icon.custom_minimum_size = Vector2(24, 24)
	wrow.add_child(icon)
	wrow.add_child(UITheme.label(w.display_name.to_upper(), 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	_info.add_child(wrow)
	_info.add_child(UITheme.label("%s  DMG %d  PUSH %d" % [w.trajectory_label().to_upper(), int(w.damage), int(w.knockback)], 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_LEFT))
	_info.add_child(UITheme.label("SP: " + w.special_name.to_upper(), 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	var sd := UITheme.body(w.special_description.to_upper(), 8, UITheme.TEXT)
	sd.custom_minimum_size = Vector2(236, 0)
	_info.add_child(sd)
	for c in _action.get_children():
		c.queue_free()
	var pers := UITheme.body(ch.personality.to_upper(), 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	pers.custom_minimum_size = Vector2(280, 0)
	_action.add_child(pers)
	if usable:
		var b := UITheme.button("SELECT", "red", Vector2(220, 32), 16)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(_select.bind(id))
		_action.add_child(b)
	elif ch.unlock_cost > 0:
		var b2 := UITheme.button("UNLOCK  %d COINS" % ch.unlock_cost, "gold", Vector2(220, 32))
		b2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b2.disabled = SaveManager.coins < ch.unlock_cost
		b2.pressed.connect(func() -> void:
			if SaveManager.buy_character(id):
				AudioManager.play("unlock")
				UITheme.toast(self, ch.display_name.to_upper() + " UNLOCKED!", UITheme.GREEN)
				(_tiles[id].get_child(0) as CharacterPortrait).locked = false
				_show(id))
		_action.add_child(b2)
	else:
		_action.add_child(UITheme.label("LOCKED: CLEAR STAGE %d" % ch.unlock_level, 8, UITheme.GOLD))


func _select(id: String) -> void:
	var slot: String = _ctx.get("slot", "main")
	match slot:
		"quick_p1":
			Session.quick_cfg["p1"] = id
		"quick_p2":
			Session.quick_cfg["p2"] = id
		"local_p1":
			Session.local_cfg["p1"] = id
		"local_p2":
			Session.local_cfg["p2"] = id
		_:
			SaveManager.selected_character = id
			SaveManager.save_game()
	AudioManager.play_voice("voice_attack", GameDB.get_character(id).voice_pitch)
	go_back()


func go_back() -> void:
	SceneRouter.goto(str(_ctx.get("return", "res://scenes/menus/main_menu.tscn")))
