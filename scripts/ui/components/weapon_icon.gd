class_name WeaponIcon
extends Control
## A weapon's pixel-art projectile sprite at integer scale.

var weapon: WeaponData:
	set(v):
		weapon = v
		_tex = ProjectileView.texture_for(v.id) if v else null
		queue_redraw()
var px_scale: int = 0      # 0 = largest integer scale that fits
var animate := false
var _tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if _tex == null:
		return
	var s := _tex.get_size()
	var sc := px_scale if px_scale > 0 else maxi(1, int(minf(size.x / s.x, size.y / s.y)))
	draw_texture_rect(_tex, Rect2(((size - s * sc) * 0.5).floor(), s * sc), false)
