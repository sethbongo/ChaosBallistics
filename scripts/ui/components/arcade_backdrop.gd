class_name ArcadeBackdrop
extends Control
## Menu backdrop: a slice of a pixel-art stage, darkened, with CRT scanlines,
## a slowly drifting ember field and a dark vignette band top and bottom.

const STAGES := ["volcano", "vegas", "prison", "moon", "desert", "atlantis", "mars", "sun", "school", "underwater"]

var stage: String = ""
var dim: float = 0.62
var _bg: Texture2D
var _t := 0.0
var _embers: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if stage == "":
		stage = STAGES[(Time.get_ticks_msec() / 7000) % STAGES.size()]
	var p := "res://assets/terrain/%s_bg.png" % stage
	_bg = load(p) if ResourceLoader.exists(p) else null
	for k in 30:
		_embers.append(Vector3(randf() * 900.0, randf() * 400.0, randf_range(8.0, 22.0)))


func _process(delta: float) -> void:
	_t += delta
	for i in _embers.size():
		var e: Vector3 = _embers[i]
		e.y -= e.z * delta
		e.x += sin(_t + i) * 4.0 * delta
		if e.y < -4:
			e.y = size.y + 4
			e.x = randf() * size.x
		_embers[i] = e
	queue_redraw()


func _draw() -> void:
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), UITheme.BG)
	if _bg:
		var bw := _bg.get_width()
		var src_x := clampi(int((bw - s.x) * 0.5 + sin(_t * 0.05) * 40.0), 0, maxi(0, bw - int(s.x)))
		var src := Rect2(src_x, 300 - int(s.y), minf(s.x, bw), s.y)
		draw_texture_rect_region(_bg, Rect2(Vector2.ZERO, src.size), src)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.01, 0.05, dim))
	# CRT scanlines
	var y := 0
	while y < int(s.y):
		draw_rect(Rect2(0, y, s.x, 1), Color(0, 0, 0, 0.18))
		y += 2
	# vignette bands
	for k in 6:
		var a := 0.12 * (6 - k) / 6.0
		draw_rect(Rect2(0, k * 3, s.x, 3), Color(0, 0, 0, a))
		draw_rect(Rect2(0, s.y - (k + 1) * 3, s.x, 3), Color(0, 0, 0, a))
	for e in _embers:
		var on := int(_t * 6.0 + e.x) % 7 != 0
		if on:
			draw_rect(Rect2(floorf(e.x), floorf(e.y), 1, 1), Color(1.0, 0.6, 0.2, 0.8))
