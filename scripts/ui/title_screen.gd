extends Control
## Title screen: metallic pixel logo over a stage, a line-up of fighters in
## their idle stances, blinking PRESS START.

const LINEUP := ["ashen_spartan", "zeus", "thor", "circe", "hercules", "loki", "phantom", "max_alloy"]

var _t := 0.0
var _start: Label


func _ready() -> void:
	var bg := ArcadeBackdrop.new()
	bg.stage = "volcano"
	bg.dim = 0.45
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var logo := TextureRect.new()
	logo.texture = UITheme.tex("res://assets/ui/logo.png")
	logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.offset_left = -170
	logo.offset_right = 170
	logo.offset_top = 18
	logo.offset_bottom = 114
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	var row := UITheme.hbox(0)
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.offset_top = -170
	row.offset_bottom = -54
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for i in LINEUP.size():
		var p := CharacterPortrait.new()
		p.mode = "sprite"
		p.px_scale = 2
		p.char_id = LINEUP[i]
		p.flipped = i >= LINEUP.size() / 2
		p.custom_minimum_size = Vector2(72, 116)
		row.add_child(p)
	_start = UITheme.label("PRESS START", 16, UITheme.TEXT)
	_start.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_start.offset_left = -200
	_start.offset_right = 200
	_start.offset_top = -46
	_start.offset_bottom = -26
	_start.add_theme_constant_override("outline_size", 4)
	_start.add_theme_color_override("font_outline_color", UITheme.INK)
	add_child(_start)
	var ver := UITheme.label("V" + str(ProjectSettings.get_setting("application/config/version")) + "  ITSD 85 LAB", 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -240
	ver.offset_top = -14
	ver.offset_right = -6
	ver.offset_bottom = -4
	add_child(ver)
	var cr := UITheme.label("FREE / OPEN SOURCE TOOLS", 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_LEFT)
	cr.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cr.offset_left = 6
	cr.offset_top = -14
	cr.offset_right = 240
	cr.offset_bottom = -4
	add_child(cr)
	AudioManager.play_music("menu")


func _process(delta: float) -> void:
	_t += delta
	_start.visible = int(_t * 2.2) % 2 == 0


## Uses _input (not _gui_input) so no Control on top can swallow the tap.
func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed) \
			or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		_begin()


func _begin() -> void:
	AudioManager.play("coin")
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")


func go_back() -> void:
	get_tree().quit()
