class_name HealthBar
extends Control
## Arcade fighting-game life bar: yellow life over a red "damage taken"
## segment that drains after a hit, inside a metallic frame. Pixel sharp.

var max_value := 100.0
var value := 100.0
var mirrored := false
var fill_color := Color("f8d838")
var low_color := Color("ff7a1a")
var lag_color := Color("c82020")
var segmented := true
var _lag := 100.0


var _first := true


func set_values(v: float, m: float) -> void:
	max_value = maxf(1.0, m)
	value = clampf(v, 0.0, max_value)
	if _lag < value or _first:
		_lag = value   # the first value snaps; later drops show the red lag segment
	_first = false
	queue_redraw()


func _process(delta: float) -> void:
	if _lag > value:
		_lag = maxf(value, _lag - max_value * delta * 0.5)
		queue_redraw()


func _seg(inner: Rect2, ratio: float, col: Color) -> void:
	if ratio <= 0.0:
		return
	var w := floorf(inner.size.x * clampf(ratio, 0.0, 1.0))
	var r := Rect2(inner.position, Vector2(w, inner.size.y))
	if mirrored:
		r.position.x = inner.end.x - w
	draw_rect(r, col)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), col.lightened(0.45))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), col.darkened(0.35))


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size.floor())
	draw_rect(r, Color("0c0a12"))
	draw_rect(r.grow(-1), Color("9aa2b4"))
	draw_rect(r.grow(-2), Color("3a3c4c"))
	var inner := r.grow(-3)
	draw_rect(inner, Color("1a0a10"))
	var ratio := value / max_value
	_seg(inner, _lag / max_value, lag_color)
	_seg(inner, ratio, fill_color if ratio > 0.3 else low_color)
	if segmented and inner.size.x > 40:
		var x := inner.position.x + 8
		while x < inner.end.x:
			draw_rect(Rect2(x, inner.position.y, 1, inner.size.y), Color(0, 0, 0, 0.25))
			x += 8
