class_name WindIndicator
extends Control
## Pixel wind gauge: direction arrow plus 0-10 strength pips. Shows the
## approximate strength, never the exact force.

var wind := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size.floor())
	draw_rect(r, Color("0c0a12"))
	draw_rect(r.grow(-1), Color(0.1, 0.09, 0.15))
	var font := UITheme.title_font
	draw_string(font, Vector2(4, 12), "WIND", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UITheme.DIM)
	var strength := absf(wind)
	var n := int(round(strength))
	var dir := signf(wind)
	if n == 0:
		draw_string(font, Vector2(40, 12), "CALM", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UITheme.CYAN)
		return
	# pips (10 max), coloured cyan -> red
	for i in 10:
		var on := i < n
		var c := UITheme.CYAN.lerp(UITheme.RED, i / 9.0) if on else Color(0.2, 0.19, 0.27)
		var x := 38 + (i if dir > 0 else 9 - i) * 5
		draw_rect(Rect2(x, 5, 4, 7), c)
	# arrow with a little motion
	var bob := 1 if int(_t * 6.0) % 2 == 0 else 0
	var ax := 92 + bob * int(dir)
	var col := UITheme.CYAN.lerp(UITheme.RED, n / 10.0)
	for k in 4:
		var x2 := ax + (k if dir > 0 else -k)
		draw_rect(Rect2(x2, 8 - (3 - k), 1, (3 - k) * 2 + 1), col)
	draw_rect(Rect2(ax - (6 if dir > 0 else -1), 7, 6, 3), col)
