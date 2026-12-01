class_name ArenaBackground
extends Node2D
## Pixel-art stage backdrop (assets/terrain/<arena>_bg.png) plus an optional
## overlay layer (<arena>_fx.png) that is animated: neon signs flicker in
## Vegas, fluorescent lights stutter in the prison, flares pulse on the Sun.

const PX := 2.5
const ORIGIN := Vector2(-500, -100)

var arena: ArenaData
var _bg: Texture2D
var _fx: Texture2D
var _t := 0.0
var _flicker := 1.0
var _sky := Color.BLACK


func setup(a: ArenaData) -> void:
	arena = a
	var p := "res://assets/terrain/%s_bg.png" % a.id
	_bg = load(p) if ResourceLoader.exists(p) else null
	if _bg:
		_sky = _bg.get_image().get_pixel(4, 0)   # colour used above the painted sky
	var f := "res://assets/terrain/%s_fx.png" % a.id
	_fx = load(f) if ResourceLoader.exists(f) else null
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _fx == null:
		return
	match arena.id:
		"vegas":
			# neon: mostly on, occasional stutter frames
			_flicker = 0.25 if fmod(_t * 7.3, 11.0) < 0.6 else 1.0
		"prison":
			_flicker = 0.35 if fmod(_t * 3.1, 7.0) < 0.25 or fmod(_t * 9.7, 13.0) < 0.3 else 1.0
		"sun":
			_flicker = 0.55 + 0.45 * (1 if int(_t * 4.0) % 3 != 0 else 0)
		"volcano", "atlantis":
			_flicker = 0.7 + 0.3 * (1 if int(_t * 3.0) % 2 == 0 else 0)
		_:
			_flicker = 1.0
	queue_redraw()


func _draw() -> void:
	if _bg == null:
		draw_rect(Rect2(-1400, -1600, 4400, 3600), arena.sky_top if arena else Color.BLACK)
		return
	# solid colour beyond the painted area for very tall/wide screens
	draw_rect(Rect2(-2000, -2000, 5600, 1900), _sky)
	draw_set_transform(ORIGIN, 0.0, Vector2(PX, PX))
	draw_texture(_bg, Vector2.ZERO)
	if _fx:
		draw_texture(_fx, Vector2.ZERO, Color(1, 1, 1, _flicker))
	draw_set_transform_matrix(Transform2D.IDENTITY)
