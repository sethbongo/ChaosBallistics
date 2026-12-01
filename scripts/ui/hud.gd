class_name BattleHUD
extends CanvasLayer
## Arcade fighting-game HUD on the 640x360 pixel grid:
##   top     : face portraits, life bars (from the centre outwards), special
##             meters, turn timer, turn indicator, wind gauge
##   bottom  : weapon slots (+ selected weapon / special info), walk buttons,
##             pause button
##   sides   : ANGLE and POWER readouts while aiming
## It only displays things and emits signals; the Battle decides what happens.

signal weapon_selected(index: int)
signal pause_requested
signal walk_changed(dir: int)
signal intro_closed

const INK := Color("0c0a12")

var root: Control
var _hp_bars: Array[HealthBar] = []
var _sp_bars: Array[HealthBar] = []
var _names: Array[Label] = []
var _status: Array[Label] = []
var _faces: Array[CharacterPortrait] = []
var _timer_label: Label
var _turn_label: Label
var _wind: WindIndicator
var _weapon_row: HBoxContainer
var _weapon_info: Label
var _weapon_buttons: Array[Button] = []
var _weapon_box: VBoxContainer
var _move_box: Control
var _fuel_bar: HealthBar
var _angle_panel: PanelContainer
var _angle_label: Label
var _power_panel: PanelContainer
var _power_label: Label
var _power_gauge: PowerGauge
var _banner: Label
var _sub_banner: Label
var _ability: Label
var _waiting: Label
var _hint: Control
var _flash: ColorRect
var _interactive: Array[Control] = []
var _loadout: Array = []
var _special_ready := true
var _selected := 0
var _t := 0.0
var _banner_t := 0.0


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top()
	_build_bottom()
	_build_aim()
	_build_banners()
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)


func _process(delta: float) -> void:
	_t += delta
	if _ability.visible:
		_ability.modulate.a = 1.0 if int(_t * 5.0) % 2 == 0 else 0.55
	if _waiting.visible:
		_waiting.modulate.a = 1.0 if int(_t * 2.5) % 2 == 0 else 0.4
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			_banner.visible = false
			_sub_banner.visible = false
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 6.0)


# ------------------------------------------------------------------ building

func _frame_box(size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.flat_box(INK, Color("9aa2b4"), 1, 1))
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_top() -> void:
	for i in 2:
		var right := i == 1
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.size = Vector2(290, 48)
		root.add_child(box)
		if right:
			box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			box.offset_left = -294
			box.offset_right = -4
			box.offset_top = 4
		else:
			box.position = Vector2(4, 4)
		var face_frame := _frame_box(Vector2(42, 42))
		face_frame.position = Vector2(248 if right else 0, 0)
		box.add_child(face_frame)
		var face := CharacterPortrait.new()
		face.mode = "face"
		face.px_scale = 1
		face.flipped = right
		face.custom_minimum_size = Vector2(40, 40)
		face_frame.add_child(face)
		var bar := HealthBar.new()
		bar.mirrored = right
		bar.size = Vector2(200, 14)
		bar.position = Vector2(44 if right else 46, 2)
		box.add_child(bar)
		var nm := UITheme.label("", 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
		nm.size = Vector2(200, 10)
		nm.position = Vector2(44 if right else 46, 19)
		box.add_child(nm)
		var sp := HealthBar.new()
		sp.mirrored = right
		sp.segmented = false
		sp.fill_color = Color("4ad8f0")
		sp.low_color = Color("2a6ab8")
		sp.lag_color = Color("1a3a6a")
		sp.size = Vector2(96, 8)
		sp.position = Vector2(148 if right else 46, 32)
		box.add_child(sp)
		var st := UITheme.label("", 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT)
		st.size = Vector2(110, 10)
		st.position = Vector2(34 if right else 146, 31)
		box.add_child(st)
		_faces.append(face)
		_hp_bars.append(bar)
		_names.append(nm)
		_sp_bars.append(sp)
		_status.append(st)
	# centre: timer, turn, wind
	var col := UITheme.vbox(2)
	col.set_anchors_preset(Control.PRESET_CENTER_TOP)
	col.offset_left = -60
	col.offset_right = 60
	col.offset_top = 4
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)
	var tbox := _frame_box(Vector2(40, 28))
	tbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_timer_label = UITheme.label("--", 16, UITheme.GOLD)
	tbox.add_child(_timer_label)
	col.add_child(tbox)
	_turn_label = UITheme.label("", 8, UITheme.GOLD)
	col.add_child(_turn_label)
	_wind = WindIndicator.new()
	_wind.custom_minimum_size = Vector2(112, 17)
	_wind.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_wind)


func _build_bottom() -> void:
	_weapon_box = UITheme.vbox(2)
	_weapon_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_weapon_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_weapon_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_weapon_box.offset_bottom = -3
	_weapon_box.offset_top = -3
	root.add_child(_weapon_box)
	_weapon_info = UITheme.label("", 8, UITheme.TEXT)
	_weapon_box.add_child(_weapon_info)
	_weapon_row = UITheme.hbox(3)
	_weapon_box.add_child(_weapon_row)

	_move_box = UITheme.vbox(2)
	_move_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_move_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_move_box.offset_left = 4
	_move_box.offset_bottom = -4
	_move_box.offset_top = -4
	root.add_child(_move_box)
	var row := UITheme.hbox(3)
	for d in [-1, 1]:
		var b := UITheme.button("<" if d < 0 else ">", "steel", Vector2(42, 34), 16)
		b.button_down.connect(func() -> void: walk_changed.emit(d))
		b.button_up.connect(func() -> void: walk_changed.emit(0))
		row.add_child(b)
		_interactive.append(b)
	_move_box.add_child(row)
	_fuel_bar = HealthBar.new()
	_fuel_bar.segmented = false
	_fuel_bar.fill_color = Color("4adc78")
	_fuel_bar.custom_minimum_size = Vector2(87, 7)
	_move_box.add_child(_fuel_bar)

	var pause := UITheme.button("", "steel", Vector2(34, 34))
	var pic := UITheme.icon("pause")
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause.add_child(pic)
	pause.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pause.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pause.offset_right = -4
	pause.offset_bottom = -4
	pause.offset_left = -38
	pause.offset_top = -38
	pause.pressed.connect(func() -> void: pause_requested.emit())
	pause.name = "PauseButton"
	root.add_child(pause)
	_interactive.append(pause)


func _build_aim() -> void:
	_angle_panel = UITheme.panel("gold")
	var av := UITheme.vbox(4)
	av.add_child(UITheme.label("ANGLE", 8, UITheme.DIM))
	_angle_label = UITheme.label("45", 16, UITheme.GOLD)
	av.add_child(_angle_label)
	_angle_panel.add_child(av)
	_angle_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_angle_panel.offset_left = 4
	_angle_panel.offset_top = -26
	_angle_panel.custom_minimum_size = Vector2(70, 0)
	_angle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_angle_panel)

	_power_panel = UITheme.panel("red")
	var pv := UITheme.vbox(4)
	pv.add_child(UITheme.label("POWER", 8, UITheme.DIM))
	_power_gauge = PowerGauge.new()
	_power_gauge.custom_minimum_size = Vector2(16, 72)
	_power_gauge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pv.add_child(_power_gauge)
	_power_label = UITheme.label("0%", 8, UITheme.RED)
	pv.add_child(_power_label)
	_power_panel.add_child(pv)
	_power_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_power_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_power_panel.offset_right = -4
	_power_panel.offset_left = -70
	_power_panel.offset_top = -62
	_power_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_power_panel)
	hide_aim()


func _build_banners() -> void:
	_banner = UITheme.label("", 32, UITheme.GOLD)
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -320
	_banner.offset_right = 320
	_banner.offset_top = -64
	_banner.offset_bottom = -24
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.add_theme_color_override("font_outline_color", INK)
	_banner.add_theme_constant_override("shadow_offset_x", 3)
	_banner.add_theme_constant_override("shadow_offset_y", 3)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	root.add_child(_banner)
	_sub_banner = UITheme.label("", 8, UITheme.TEXT)
	_sub_banner.set_anchors_preset(Control.PRESET_CENTER)
	_sub_banner.offset_left = -320
	_sub_banner.offset_right = 320
	_sub_banner.offset_top = -18
	_sub_banner.offset_bottom = -6
	_sub_banner.add_theme_constant_override("outline_size", 3)
	_sub_banner.add_theme_color_override("font_outline_color", INK)
	_sub_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_banner.visible = false
	root.add_child(_sub_banner)
	_ability = UITheme.label("", 8, UITheme.CYAN)
	_ability.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ability.offset_left = -200
	_ability.offset_right = 200
	_ability.offset_top = -64
	_ability.offset_bottom = -50
	_ability.add_theme_constant_override("outline_size", 3)
	_ability.add_theme_color_override("font_outline_color", INK)
	_ability.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability.visible = false
	root.add_child(_ability)
	_waiting = UITheme.label("", 8, UITheme.CYAN)
	_waiting.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_waiting.offset_left = -200
	_waiting.offset_right = 200
	_waiting.offset_top = -30
	_waiting.offset_bottom = -16
	_waiting.add_theme_constant_override("outline_size", 3)
	_waiting.add_theme_color_override("font_outline_color", INK)
	_waiting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting.visible = false
	root.add_child(_waiting)


# ------------------------------------------------------------------ API

func setup_fighters(cfgs: Array, sim: SimWorld) -> void:
	for i in mini(2, cfgs.size()):
		var cfg: Dictionary = cfgs[i]
		_faces[i].char_id = cfg["char_id"]
		_names[i].text = str(cfg["name"]).to_upper()
		update_fighter(i, sim.fighters[i])


func update_fighter(i: int, f: FighterState) -> void:
	if i >= _hp_bars.size():
		return
	_hp_bars[i].set_values(f.hp, f.max_hp)
	_faces[i].locked = false
	_sp_bars[i].set_values(100.0 if f.special_ready() else (50.0 if f.special_cooldown == 1 else 10.0), 100.0)
	if f.stuck_turns > 0:
		_status[i].text = "STUCK"
		_status[i].add_theme_color_override("font_color", Color("ff7ab8"))
	elif f.special_ready():
		_status[i].text = "SP READY"
		_status[i].add_theme_color_override("font_color", UITheme.CYAN)
	else:
		_status[i].text = "SP ..."
		_status[i].add_theme_color_override("font_color", UITheme.DIM)


func set_turn_text(text: String, color: Color) -> void:
	_turn_label.text = text
	_turn_label.add_theme_color_override("font_color", color)


func set_timer(seconds: float) -> void:
	_timer_label.text = "--" if seconds < 0.0 else "%02d" % ceili(seconds)
	_timer_label.add_theme_color_override("font_color", UITheme.RED if seconds >= 0.0 and seconds < 6.0 else UITheme.GOLD)


func set_wind(w: float) -> void:
	_wind.wind = w


func set_weapons(loadout: Array, selected: int, special_ready: bool) -> void:
	for b in _weapon_buttons:
		_interactive.erase(b)
		b.queue_free()
	_weapon_buttons.clear()
	_loadout = loadout
	_special_ready = special_ready
	_selected = selected
	for i in loadout.size():
		var w: WeaponData = loadout[i]
		var b := UITheme.button("", "steel", Vector2(40, 40))
		var icon := WeaponIcon.new()
		icon.weapon = w
		icon.px_scale = 1
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(icon)
		if w.has_special():
			var tag := UITheme.label("SP", 8, UITheme.CYAN if special_ready else UITheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
			tag.position = Vector2(3, 2)
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(tag)
		var num := UITheme.label(str(i + 1), 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
		num.position = Vector2(28, 29)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(num)
		b.pressed.connect(func() -> void: weapon_selected.emit(i))
		_weapon_row.add_child(b)
		_weapon_buttons.append(b)
		_interactive.append(b)
	_highlight()


func select_weapon(i: int) -> void:
	_selected = i
	_highlight()


func _highlight() -> void:
	for i in _weapon_buttons.size():
		UITheme.restyle(_weapon_buttons[i], "gold" if i == _selected else "steel")
	if _selected < _loadout.size():
		var w: WeaponData = _loadout[_selected]
		var txt := w.display_name.to_upper()
		if w.has_special():
			txt += "  SP: " + (w.special_name.to_upper() if _special_ready else "CHARGING")
		_weapon_info.text = txt


func set_controls_visible(weapons: bool, move: bool, fuel: float = 100.0) -> void:
	_weapon_box.visible = weapons
	_move_box.visible = move
	_fuel_bar.set_values(fuel, 100.0)


func show_aim(angle: float, power: float) -> void:
	_angle_panel.visible = true
	_power_panel.visible = true
	_angle_label.text = "%d" % int(round(angle))
	_power_label.text = "%d%%" % int(round(power * 100.0))
	_power_gauge.value = power


func hide_aim() -> void:
	_angle_panel.visible = false
	_power_panel.visible = false


func show_ability(text: String) -> void:
	_ability.text = text
	_ability.visible = text != ""


func show_waiting(text: String) -> void:
	_waiting.text = text
	_waiting.visible = text != ""


func banner(text: String, color: Color = UITheme.GOLD, duration: float = 1.3, sub: String = "", font_size: int = 32) -> void:
	var fs := 32 if font_size >= 60 else (16 if font_size >= 30 else 8)
	if font_size == 32:
		fs = 32
	if text.length() * fs > 600:
		fs = 16
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.add_theme_font_size_override("font_size", fs)
	_banner.visible = true
	_sub_banner.text = sub
	_sub_banner.visible = sub != ""
	_banner_t = duration + 0.25
	# arcade "slam": appear one frame large, then snap to size
	_banner.pivot_offset = Vector2(320, 20)
	_banner.scale = Vector2(2, 2)
	var tw := _banner.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(func() -> void: _banner.scale = Vector2.ONE)


## Full-screen impact frame (white flash) for headshots / big hits.
func flash(strength: float = 0.6) -> void:
	_flash.color = Color(1, 1, 1, clampf(strength, 0.0, 1.0))


## True when a screen point is over a HUD button (so it should not start aiming).
func blocks(screen_pos: Vector2) -> bool:
	for c in _interactive:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().grow(3).has_point(screen_pos):
			return true
	return false


## VS-style intro card with the level goal. Emits intro_closed.
func show_intro(title: String, goal: String, mechanic: String, stars_text: String, auto_close: float = -1.0, chars: Array = []) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var v := UITheme.vbox(6)
	center.add_child(v)
	v.add_child(UITheme.label(title, 16, UITheme.GOLD))
	if chars.size() == 2:
		var row := UITheme.hbox(10)
		for i in 2:
			var p := CharacterPortrait.new()
			p.char_id = chars[i]
			p.px_scale = 2
			p.flipped = i == 1
			p.custom_minimum_size = Vector2(128, 128)
			var fr := _frame_box(Vector2(130, 130))
			fr.add_child(p)
			row.add_child(fr)
			if i == 0:
				var vs := UITheme.label("VS", 32, UITheme.RED)
				vs.add_theme_constant_override("outline_size", 6)
				vs.add_theme_color_override("font_outline_color", INK)
				row.add_child(vs)
		v.add_child(row)
	var info := UITheme.panel("steel")
	info.custom_minimum_size = Vector2(440, 0)
	var iv := UITheme.vbox(5)
	info.add_child(iv)
	var g := UITheme.body("GOAL: " + goal, 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	g.custom_minimum_size = Vector2(420, 0)
	iv.add_child(g)
	if mechanic != "":
		var m := UITheme.body(mechanic, 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
		m.custom_minimum_size = Vector2(420, 0)
		iv.add_child(m)
	if stars_text != "":
		iv.add_child(UITheme.label(stars_text, 8, UITheme.GOLD))
	v.add_child(info)
	var close := func() -> void:
		if is_instance_valid(dim):
			dim.queue_free()
			intro_closed.emit()
	if auto_close > 0.0:
		get_tree().create_timer(auto_close).timeout.connect(close)
	else:
		var b := UITheme.button("FIGHT!", "red", Vector2(150, 32), 16)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(close)
		v.add_child(b)


## First-time aiming hint.
func show_hint(text: String) -> void:
	hide_hint()
	var p := UITheme.panel("gold")
	var l := UITheme.body(text, 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size = Vector2(340, 0)
	p.add_child(l)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -180
	p.offset_right = 180
	p.offset_top = 10
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	_hint = p


func hide_hint() -> void:
	if _hint and is_instance_valid(_hint):
		_hint.queue_free()
	_hint = null


## Vertical stepped power gauge.
class PowerGauge extends Control:
	var value := 0.0:
		set(v):
			value = v
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size.floor())
		draw_rect(r, Color("0c0a12"))
		draw_rect(r.grow(-1), Color("3a3c4c"))
		var inner := r.grow(-2)
		var steps := 12
		var h := floorf(inner.size.y / steps)
		for i in steps:
			var on := float(i) < value * steps
			var c := Color("4adc78").lerp(Color("e8302a"), float(i) / steps)
			var y := inner.end.y - (i + 1) * h
			draw_rect(Rect2(inner.position.x, y + 1, inner.size.x, h - 1), c if on else Color(0.1, 0.09, 0.14))
