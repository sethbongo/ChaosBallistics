class_name AimGuide
extends Node2D
## Pixel-art aiming feedback: a stepped power arrow from the fighter's hand,
## an angle tick arc, and the first part of the trajectory as square dots
## (short and without wind, so it never gives away the full solution).

const PX := 2.5
const INK := Color(0.05, 0.03, 0.08)

var active := false
var origin := Vector2.ZERO
var angle_deg := 45.0
var power := 0.0
var dots := PackedVector2Array()
var color := Color("f2b632")
var _t := 0.0


func show_aim(o: Vector2, a: float, p: float, pts: PackedVector2Array, c: Color) -> void:
	active = true
	origin = o
	angle_deg = a
	power = p
	dots = pts
	color = c
	queue_redraw()


func hide_aim() -> void:
	active = false
	queue_redraw()


func _process(delta: float) -> void:
	if active:
		_t += delta
		queue_redraw()


func _px(p: Vector2, size_px: int, c: Color) -> void:
	var s := size_px * PX
	draw_rect(Rect2((p / PX).floor() * PX - Vector2(s, s) * 0.5, Vector2(s, s)), c)


func _draw() -> void:
	if not active:
		return
	var a := deg_to_rad(angle_deg)
	var dir := Vector2(cos(a), -sin(a))
	# angle arc: ticks every 15 degrees on the half circle, current angle bright
	for k in 13:
		var ang := deg_to_rad(k * 15.0)
		var p := origin + Vector2(cos(ang), -sin(ang)) * 70.0
		_px(p, 1, Color(1, 1, 1, 0.35))
	# power arrow: segments that turn red as power rises
	var segs := 4 + int(power * 14.0)
	for i in segs:
		var p2 := origin + dir * (20.0 + i * 8.0)
		var c := color.lerp(Color("e8302a"), float(i) / 18.0)
		_px(p2, 3, INK)
		_px(p2, 2, c)
	var tip := origin + dir * (20.0 + segs * 8.0)
	_px(tip, 4, INK)
	_px(tip, 3, Color(1, 1, 1))
	# trajectory dots: blink in sequence
	for i in dots.size():
		var on := (int(_t * 14.0) - i) % 6 != 0
		var k2 := 1.0 - float(i) / maxf(1.0, dots.size())
		if on:
			_px(dots[i], 3, Color(INK, 0.7 * k2 + 0.2))
			_px(dots[i], 2 if k2 > 0.5 else 1, Color(1, 1, 1, 0.5 + 0.5 * k2))
