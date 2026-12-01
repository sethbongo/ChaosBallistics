class_name StarRow
extends Control
## 0-3 rating stars using the pixel star icons at an integer scale.

var stars := 0:
	set(v):
		stars = v
		queue_redraw()
var total := 3
var px_scale := 1
var pop := 1.0   # result screen: the newest star "pops" by one scale step


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var full := UITheme.tex("res://assets/ui/icons/star.png")
	var empty := UITheme.tex("res://assets/ui/icons/star_empty.png")
	if full == null:
		return
	var s := 16 * px_scale
	var gap := 2 * px_scale
	var w := total * s + (total - 1) * gap
	var x0 := floorf((size.x - w) * 0.5)
	var y0 := floorf((size.y - s) * 0.5)
	for k in total:
		var t := full if k < stars else empty
		var extra := px_scale if (pop > 1.05 and k == stars - 1) else 0
		draw_texture_rect(t, Rect2(x0 + k * (s + gap) - extra, y0 - extra, s + extra * 2, s + extra * 2), false)
