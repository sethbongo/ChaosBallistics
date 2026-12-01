extends Node
## UITheme (autoload): the arcade pixel-art interface kit.
##
## Everything is laid out on the 640x360 base viewport and drawn with:
##  * Press Start 2P (SIL OFL) pixel font, anti-aliasing OFF, sizes 8/16/24/32
##  * metallic 9-slice panels and beveled buttons (assets/ui, pixel art)
##  * sharp rectangles, strong contrast, 1-px drop shadows on text
## Factory helpers keep every screen consistent.

const BG := Color("0a0810")
const INK := Color("0c0a12")
const PANEL := Color("1a1824")
const TEXT := Color("f0ece4")
const DIM := Color("8a8698")
const GOLD := Color("f2b632")
const RED := Color("e8302a")
const CYAN := Color("4ad8f0")
const GREEN := Color("4adc78")
const BLUE := Color("4a8cf0")
const MUTED := Color("5a5670")
# legacy names used by a few gameplay scripts
const PRIMARY := RED
const SECONDARY := BLUE
const SUCCESS := GREEN
const DANGER := RED

const FONT_PATH := "res://assets/ui/fonts/PressStart2P-Regular.ttf"

var title_font: Font
var body_font: Font
var theme: Theme
var _tex: Dictionary = {}


func _ready() -> void:
	var f: FontFile = load(FONT_PATH)
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	title_font = f
	body_font = f
	theme = _build_theme()
	get_tree().root.theme = theme
	# Controls under CanvasLayers / Node2Ds don't inherit the window theme.
	var def := ThemeDB.get_default_theme()
	def.merge_with(theme)
	def.default_font = title_font
	def.default_font_size = 8
	ThemeDB.fallback_font = title_font
	ThemeDB.fallback_font_size = 8


func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


func text_scale() -> int:
	return 2 if bool(SaveManager.get_setting("large_text")) else 1


## 9-slice style from a pixel-art texture.
func tex_box(path: String, margin: int = 6, content: int = 6) -> StyleBox:
	var t := tex(path)
	if t == null:
		return flat_box(PANEL, Color(0.6, 0.62, 0.7), 2, content)
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = content
	sb.content_margin_right = content
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	return sb


func flat_box(bg: Color, border: Color = INK, border_w: int = 1, content: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	sb.content_margin_left = content
	sb.content_margin_right = content
	sb.content_margin_top = content
	sb.content_margin_bottom = content
	return sb


func button_box(style: String, state: String) -> StyleBox:
	return tex_box("res://assets/ui/buttons/%s_%s.png" % [style, state], 4, 4)


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = title_font
	t.default_font_size = 8
	for st in [["normal", "normal"], ["hover", "hover"], ["pressed", "pressed"], ["disabled", "pressed"]]:
		t.set_stylebox(st[0], "Button", button_box("steel", st[1]))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.53, 0.62))
	t.set_color("font_outline_color", "Button", INK)
	t.set_constant("outline_size", "Button", 2)
	t.set_font_size("font_size", "Button", 8)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", INK)
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 4)
	t.set_font_size("font_size", "Label", 8)
	t.set_stylebox("panel", "PanelContainer", tex_box("res://assets/ui/panel.png"))
	t.set_stylebox("panel", "Panel", tex_box("res://assets/ui/panel.png"))
	t.set_stylebox("normal", "LineEdit", flat_box(Color("07060c"), Color("7a8292"), 1, 6))
	t.set_stylebox("focus", "LineEdit", flat_box(Color("07060c"), GOLD, 1, 6))
	t.set_font_size("font_size", "LineEdit", 8)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	for sb_name in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("grabber", sb_name, flat_box(Color("7a8292"), INK, 0, 0))
		t.set_stylebox("grabber_highlight", sb_name, flat_box(GOLD, INK, 0, 0))
		t.set_stylebox("grabber_pressed", sb_name, flat_box(GOLD, INK, 0, 0))
		t.set_stylebox("scroll", sb_name, flat_box(Color("14121c"), INK, 0, 0))
	t.set_font("normal_font", "RichTextLabel", title_font)
	t.set_font("bold_font", "RichTextLabel", title_font)
	t.set_font_size("normal_font_size", "RichTextLabel", 8)
	t.set_font_size("bold_font_size", "RichTextLabel", 8)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_constant("line_separation", "RichTextLabel", 4)
	return t


# ---- factory helpers ----------------------------------------------------------

## Arcade button. style: red, blue, green, gold, steel, purple.
func button(text: String, style: String = "red", min_size: Vector2 = Vector2(120, 28), font_size: int = 8) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size * (1 if font_size >= 16 else text_scale()))
	restyle(b, style)
	b.pressed.connect(func() -> void: AudioManager.play("ui_click"))
	return b


func restyle(b: Button, style: String) -> void:
	b.add_theme_stylebox_override("normal", button_box(style, "normal"))
	b.add_theme_stylebox_override("hover", button_box(style, "hover"))
	b.add_theme_stylebox_override("pressed", button_box(style, "pressed"))
	b.add_theme_stylebox_override("disabled", button_box("steel", "pressed"))


## Kept for older call sites: maps a Color to the closest button style.
func recolor(b: Button, color: Color) -> void:
	var style := "steel"
	if color.is_equal_approx(GOLD) or color.r > 0.8 and color.g > 0.6 and color.b < 0.4:
		style = "gold"
	elif color.r > 0.7 and color.g < 0.4:
		style = "red"
	elif color.g > 0.6 and color.r < 0.5:
		style = "green"
	elif color.b > 0.7 and color.r < 0.5:
		style = "blue"
	restyle(b, style)


func label(text: String, font_size: int = 8, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size * (1 if font_size >= 16 else text_scale()))
	l.add_theme_color_override("font_color", color)
	return l


## Wrapping paragraph text.
func body(text: String, font_size: int = 8, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, font_size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return l


func panel(kind: String = "steel") -> PanelContainer:
	var p := PanelContainer.new()
	var path := "res://assets/ui/panel.png"
	if kind == "gold":
		path = "res://assets/ui/panel_gold.png"
	elif kind == "red":
		path = "res://assets/ui/panel_red.png"
	p.add_theme_stylebox_override("panel", tex_box(path))
	return p


func hbox(sep: int = 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h


func vbox(sep: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	return v


func margin(node: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(node)
	return m


func icon(name: String, scale_i: int = 1) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("res://assets/ui/icons/%s.png" % name)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(16, 16) * scale_i
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Screen header: back button, title, coin counter.
func header(title_text: String, on_back: Callable) -> HBoxContainer:
	var h := hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var back := button("< BACK", "steel", Vector2(72, 24))
	back.pressed.connect(on_back)
	h.add_child(back)
	var t := label(title_text, 16, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(coin_badge())
	return h


func coin_badge() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat_box(Color("0c0a12"), Color("c8902a"), 1, 4))
	var h := hbox(4)
	h.add_child(icon("coin"))
	var l := CoinCounter.new()
	l.add_theme_color_override("font_color", GOLD)
	h.add_child(l)
	p.add_child(h)
	p.custom_minimum_size = Vector2(72, 24)
	return p


## Fills a screen with an arcade backdrop and returns a padded root column.
func screen_root(parent: Control, pad: int = 8, stage: String = "") -> VBoxContainer:
	var bg := ArcadeBackdrop.new()
	bg.stage = stage
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)
	var v := vbox(6)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	var m := margin(v, pad, pad, pad, pad)
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(m)
	return v


## Modal message box.
func message(parent: Node, title_text: String, text: String, ok_text: String = "OK", on_ok: Callable = Callable()) -> Control:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.process_mode = Node.PROCESS_MODE_ALWAYS
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var p := panel("gold")
	p.custom_minimum_size = Vector2(320, 0)
	center.add_child(p)
	var v := vbox(8)
	p.add_child(margin(v, 6, 4, 6, 4))
	v.add_child(label(title_text, 16, GOLD))
	var b := body(text, 8, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	b.custom_minimum_size = Vector2(296, 0)
	v.add_child(b)
	var row := hbox(8)
	row.name = "Buttons"
	v.add_child(row)
	var ok := button(ok_text, "green", Vector2(110, 28))
	ok.pressed.connect(func() -> void:
		dim.queue_free()
		if on_ok.is_valid(): on_ok.call())
	row.add_child(ok)
	parent.add_child(dim)
	return dim


func confirm(parent: Node, title_text: String, text: String, on_yes: Callable, yes_text: String = "YES") -> void:
	var dlg := message(parent, title_text, text, yes_text, on_yes)
	var row: HBoxContainer = dlg.find_child("Buttons", true, false)
	var no := button("CANCEL", "steel", Vector2(110, 28))
	no.pressed.connect(func() -> void: dlg.queue_free())
	row.add_child(no)
	row.move_child(no, 0)


## Small notification near the top of the screen (blinks out).
func toast(parent: Node, text: String, color: Color = GOLD) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat_box(Color(0.03, 0.02, 0.06, 0.92), color.darkened(0.3), 1, 4))
	var l := label(text, 8, color)
	p.add_child(l)
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -6
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(1.8)
	tw.tween_callback(p.queue_free)
