class_name CoinIcon
extends Control
## The pixel-art Chaos Coin icon.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var t := UITheme.tex("res://assets/ui/icons/coin.png")
	if t:
		var sc := maxi(1, int(minf(size.x, size.y) / 16.0))
		draw_texture_rect(t, Rect2(((size - Vector2(16, 16) * sc) * 0.5).floor(), Vector2(16, 16) * sc), false)
