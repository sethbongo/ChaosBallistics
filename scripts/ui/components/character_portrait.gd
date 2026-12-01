class_name CharacterPortrait
extends Control
## Shows a fighter in UI at an INTEGER pixel scale (never blurry):
##   mode "portrait" - the 64x64 arcade bust portrait
##   mode "face"     - a 40x40 crop of the portrait (HUD, roster tiles)
##   mode "sprite"   - the animated full-body sprite (anim = idle/victory/...)
## locked = dark silhouette (palette shader), skin = palette swap.

var char_id: String = "rascal":
	set(v):
		char_id = v
		_load()
var mode: String = "portrait"
var anim: String = "idle"
var flipped: bool = false
var px_scale: int = 1
var show_bg: bool = true
var locked: bool = false:
	set(v):
		locked = v
		_apply_mat()
		_update_lock()
var skin: String = "default":
	set(v):
		skin = v
		_apply_mat()
var zoom: float = 1.0   # legacy, ignored (scale is always an integer)

var _portrait: Texture2D
var _sheet: Texture2D
var _mat: ShaderMaterial
var _lock_icon: TextureRect
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_t = randf() * 3.0
	_mat = FighterSprites.make_material(skin)
	material = _mat
	_load()
	_apply_mat()
	_update_lock()


## The padlock is a child node so the silhouette shader does not darken it.
func _update_lock() -> void:
	if not is_inside_tree():
		return
	if locked and _lock_icon == null:
		_lock_icon = TextureRect.new()
		_lock_icon.texture = UITheme.tex("res://assets/ui/icons/lock.png")
		_lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_lock_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_lock_icon)
	if _lock_icon:
		_lock_icon.visible = locked


func _load() -> void:
	_portrait = FighterSprites.portrait(char_id)
	_sheet = FighterSprites.sheet(char_id)
	queue_redraw()


func _apply_mat() -> void:
	if _mat:
		_mat.set_shader_parameter("mode", 4 if locked else FighterSprites.SKINS.get(skin, 0))


func _process(delta: float) -> void:
	_t += delta
	if mode == "sprite":
		queue_redraw()


func _auto_scale(content: Vector2) -> int:
	if px_scale > 0:
		return px_scale
	return maxi(1, int(minf(size.x / content.x, size.y / content.y)))


func _draw() -> void:
	match mode:
		"sprite":
			if _sheet == null:
				return
			var sc := _auto_scale(Vector2(40, 48))
			var idx := FighterSprites.frame_at(anim, _t)
			var base := (Vector2(size.x * 0.5, size.y - 4.0 * sc)).floor()
			draw_set_transform(base, 0.0, Vector2(sc * (-1 if flipped else 1), sc))
			draw_texture_rect_region(_sheet, Rect2(-FighterSprites.ORIGIN, FighterSprites.FRAME), FighterSprites.region(idx))
			draw_set_transform_matrix(Transform2D.IDENTITY)
		"face":
			if _portrait == null:
				return
			var sc2 := _auto_scale(Vector2(40, 40))
			var dst := Rect2(((size - Vector2(40, 40) * sc2) * 0.5).floor(), Vector2(40, 40) * sc2)
			if flipped:
				draw_set_transform(Vector2(dst.position.x * 2 + dst.size.x, 0), 0.0, Vector2(-1, 1))
			draw_texture_rect_region(_portrait, dst, Rect2(10, 6, 40, 40))
			draw_set_transform_matrix(Transform2D.IDENTITY)
		_:
			if _portrait == null:
				return
			var sc3 := _auto_scale(Vector2(64, 64))
			var dst2 := Rect2(((size - Vector2(64, 64) * sc3) * 0.5).floor(), Vector2(64, 64) * sc3)
			if flipped:
				draw_set_transform(Vector2(dst2.position.x * 2 + dst2.size.x, 0), 0.0, Vector2(-1, 1))
			draw_texture_rect(_portrait, dst2, false)
			draw_set_transform_matrix(Transform2D.IDENTITY)
