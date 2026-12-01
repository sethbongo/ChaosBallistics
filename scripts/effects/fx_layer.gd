class_name FxLayer
extends Node2D
## Pixel-art effects: sprite-sheet explosions, hit sparks, dust and smoke
## puffs, square pixel particles, pixel lightning and expanding rings.
## Everything snaps to the art-pixel grid (1 px = 2.5 world units).
## Floating text is drawn in screen space so the pixel font stays crisp.

const PX := 2.5
const MAX_PARTICLES := 320
const INK := Color(0.05, 0.03, 0.08)

var _explosion: Texture2D = preload("res://assets/effects/explosion.png")
var _spark: Texture2D = preload("res://assets/effects/spark.png")
var _dust: Texture2D = preload("res://assets/effects/dust.png")
var _smoke: Texture2D = preload("res://assets/effects/smoke.png")

# particle pool (parallel arrays)
var _pos := PackedVector2Array()
var _vel := PackedVector2Array()
var _life := PackedFloat32Array()
var _max := PackedFloat32Array()
var _size := PackedInt32Array()
var _col := PackedColorArray()
var _grav := PackedFloat32Array()
var _next := 0

var _anims: Array = []    # [texture, frame_px, frames, pos, t, frame_time, scale]
var _rings: Array = []    # [pos, r, max_r, life, color]
var _bolts: Array = []    # [points, life]
var _text_layer: CanvasLayer


func _ready() -> void:
	_pos.resize(MAX_PARTICLES)
	_vel.resize(MAX_PARTICLES)
	_life.resize(MAX_PARTICLES)
	_max.resize(MAX_PARTICLES)
	_size.resize(MAX_PARTICLES)
	_col.resize(MAX_PARTICLES)
	_grav.resize(MAX_PARTICLES)
	_text_layer = CanvasLayer.new()
	_text_layer.layer = 6
	add_child(_text_layer)


func _snap(p: Vector2) -> Vector2:
	return (p / PX).floor() * PX


func emit(p: Vector2, v: Vector2, life: float, size_px: int, col: Color, grav: float = 0.0) -> void:
	var i := _next
	_next = (_next + 1) % MAX_PARTICLES
	_pos[i] = p
	_vel[i] = v
	_life[i] = life
	_max[i] = life
	_size[i] = size_px
	_col[i] = col
	_grav[i] = grav


func play_sheet(tex: Texture2D, frame_px: int, pos: Vector2, frame_time: float, scale_i: int = 1) -> void:
	var frames := int(tex.get_width() / frame_px)
	_anims.append([tex, frame_px, frames, pos, 0.0, frame_time, scale_i])


# ---- effects used by the battle ----------------------------------------------------

func explosion(p: Vector2, radius: float, col: Color, big: bool) -> void:
	play_sheet(_explosion, 48, p, 0.05)
	if big:
		for k in 3:
			var off := Vector2(randf_range(-1, 1), randf_range(-0.8, 0.4)) * radius * 0.7
			_later(0.05 + k * 0.07, play_sheet.bind(_explosion, 48, p + off, 0.05, 1))
	_rings.append([p, 4.0, radius * 1.3, 0.25, Color(1, 0.95, 0.7)])
	for k in (22 if big else 14):
		var a := randf() * TAU
		emit(p, Vector2(cos(a), sin(a) - 0.4) * randf_range(120, 360) * (radius / 50.0), randf_range(0.35, 0.7), 1, Color(1, randf_range(0.55, 0.95), 0.2), 500.0)
	debris(p, col, 10 if big else 6)
	for k in 2:
		_later(0.25 + k * 0.1, play_sheet.bind(_smoke, 16, p + Vector2(randf_range(-20, 20), randf_range(-30, -5)), 0.12, 2))


## Runs a callable after a delay; the tween belongs to this node, so nothing
## fires after the battle scene is gone.
func _later(delay: float, c: Callable) -> void:
	create_tween().tween_interval(delay).finished.connect(c)


func debris(p: Vector2, col: Color, count: int) -> void:
	for k in count:
		var a := randf_range(PI + 0.25, TAU - 0.25)
		emit(p, Vector2(cos(a), sin(a)) * randf_range(140, 380), randf_range(0.6, 1.1), 2 if k % 3 == 0 else 1, col.darkened(randf_range(0, 0.3)), 900.0)


func sparks(p: Vector2, col: Color, count: int, speed: float = 240.0) -> void:
	play_sheet(_spark, 24, p, 0.045)
	for k in count:
		var a := randf() * TAU
		emit(p, Vector2(cos(a), sin(a)) * randf_range(speed * 0.4, speed), randf_range(0.2, 0.45), 1, col, 300.0)


func dust(p: Vector2) -> void:
	play_sheet(_dust, 16, p + Vector2(-12, -6), 0.08, 1)
	play_sheet(_dust, 16, p + Vector2(12, -6), 0.08, 1)


func stars_burst(p: Vector2) -> void:
	play_sheet(_spark, 24, p, 0.05, 2)
	for k in 12:
		var a := k * TAU / 12.0
		emit(p, Vector2(cos(a), sin(a)) * 260.0, 0.5, 2 if k % 2 == 0 else 1, Color(1, 0.92, 0.35), 100.0)


func ring(p: Vector2, radius: float, col: Color, _width: float = 6.0, life: float = 0.35) -> void:
	_rings.append([p, 4.0, radius, life, col])


func lightning(from: Vector2, to: Vector2) -> void:
	var pts := PackedVector2Array([from])
	for k in range(1, 10):
		var q := from.lerp(to, k / 10.0)
		pts.append(q + Vector2(randf_range(-18, 18), randf_range(-18, 18)))
	pts.append(to)
	_bolts.append([pts, 0.3])
	sparks(to, Color(1, 1, 0.7), 12, 320.0)


func shockwave(p: Vector2) -> void:
	_rings.append([p, 10.0, 520.0, 0.45, Color(1, 0.35, 0.45)])
	_rings.append([p, 10.0, 380.0, 0.4, Color(1, 1, 1)])


func vortex(p: Vector2) -> void:
	for k in 28:
		var a := k * TAU / 28.0
		emit(p + Vector2(cos(a), sin(a)) * 200.0, -Vector2(cos(a + 0.6), sin(a + 0.6)) * 380.0, 0.5, 1, Color(0.45, 0.9, 1.0), 0.0)


func burst_color(p: Vector2, col: Color, count: int) -> void:
	for k in count:
		var a := randf() * TAU
		emit(p, Vector2(cos(a), sin(a)) * randf_range(70, 260), randf_range(0.35, 0.8), 1 + int(k % 4 == 0), col, 120.0)


## Floating text (damage numbers, HEADSHOT!, +COINS) in screen space.
func text(p: Vector2, s: String, col: Color, size: int = 34, rise: float = 70.0, life: float = 1.0) -> void:
	var l := Label.new()
	l.text = s
	var fs := 16 if size >= 36 else 8
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", INK)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("outline_size", 2)
	l.add_theme_color_override("font_outline_color", INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(200, fs + 4)
	var screen := get_viewport().get_canvas_transform() * p
	l.position = (screen - Vector2(100, fs)).floor()
	_text_layer.add_child(l)
	var tw := l.create_tween()
	var rise_px := floorf(rise * 0.3)
	tw.tween_property(l, "position:y", l.position.y - rise_px, life).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	# blink out (no smooth fade: arcade style)
	var blink := l.create_tween()
	blink.tween_interval(life * 0.75)
	blink.tween_callback(l.hide)


## Speech line above a fighter (screen space, pixel panel).
func speech(p: Vector2, s: String) -> void:
	var pnl := PanelContainer.new()
	pnl.add_theme_stylebox_override("panel", UITheme.flat_box(Color(0.95, 0.93, 0.88), Color(0.05, 0.03, 0.08), 1, 3))
	var l := Label.new()
	l.text = s.to_upper()
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", Color(0.08, 0.05, 0.1))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	pnl.add_child(l)
	_text_layer.add_child(pnl)
	await get_tree().process_frame
	if not is_instance_valid(pnl):
		return
	var screen := get_viewport().get_canvas_transform() * p
	pnl.position = (screen - Vector2(pnl.size.x * 0.5, pnl.size.y)).floor()
	var tw := pnl.create_tween()
	tw.tween_interval(1.4)
	tw.tween_callback(pnl.queue_free)


func _process(delta: float) -> void:
	for i in MAX_PARTICLES:
		if _life[i] <= 0.0:
			continue
		_life[i] -= delta
		var v := _vel[i]
		v.y += _grav[i] * delta
		_vel[i] = v
		_pos[i] += v * delta
	var ka: Array = []
	for a in _anims:
		a[4] += delta
		if int(float(a[4]) / float(a[5])) < int(a[2]):
			ka.append(a)
	_anims = ka
	var kr: Array = []
	for r in _rings:
		r[3] -= delta
		if r[3] > 0.0:
			r[1] = lerpf(float(r[1]), float(r[2]), 0.28)
			kr.append(r)
	_rings = kr
	var kb: Array = []
	for b in _bolts:
		b[1] -= delta
		if b[1] > 0.0:
			kb.append(b)
	_bolts = kb
	queue_redraw()


func _draw() -> void:
	for a in _anims:
		var tex: Texture2D = a[0]
		var fp: int = a[1]
		var frame := int(float(a[4]) / float(a[5]))
		var sc: float = float(a[6]) * PX
		var p := _snap(a[3])
		draw_set_transform(p, 0.0, Vector2(sc, sc))
		draw_texture_rect_region(tex, Rect2(Vector2(-fp, -fp) * 0.5, Vector2(fp, fp)), Rect2(frame * fp, 0, fp, fp))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for r in _rings:
		var col: Color = r[4]
		var steps := 48
		var rr: float = r[1]
		for k in steps:
			if k % 2 == 1 and float(r[3]) < 0.15:
				continue
			var ang := k * TAU / steps
			draw_rect(Rect2(_snap(r[0] + Vector2(cos(ang), sin(ang)) * rr), Vector2(PX * 2, PX * 2)), col)
	for b in _bolts:
		var pts: PackedVector2Array = b[0]
		for i in range(pts.size() - 1):
			var a0: Vector2 = pts[i]
			var a1: Vector2 = pts[i + 1]
			var n := int(a0.distance_to(a1) / PX) + 1
			for s in n:
				var q := _snap(a0.lerp(a1, float(s) / n))
				draw_rect(Rect2(q - Vector2(PX, PX), Vector2(PX * 3, PX * 3)), Color(0.55, 0.75, 1.0, 0.6))
				draw_rect(Rect2(q, Vector2(PX, PX)), Color(1, 1, 0.85))
	for i in MAX_PARTICLES:
		if _life[i] <= 0.0:
			continue
		var k2 := _life[i] / _max[i]
		var c := _col[i]
		if k2 < 0.3 and int(_life[i] * 30.0) % 2 == 0:
			continue   # flicker out
		var sz := _size[i] * PX
		draw_rect(Rect2(_snap(_pos[i]), Vector2(sz, sz)), c)
