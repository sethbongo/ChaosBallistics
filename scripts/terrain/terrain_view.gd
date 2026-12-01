class_name TerrainView
extends Node2D
## Reusable terrain scene: renders the destructible heightmap as pixel art.
##
## The ground is an Image at art-pixel resolution (1 px = 2.5 world units).
## Each pixel column is a 1-px blit from the arena's fill texture (depth-banded
## rock/sand/concrete) topped by a crust strip. When a crater changes the
## heightmap only the affected columns are re-blitted and the texture updated,
## so destruction is cheap even on phones. Obstacles are pixel sprites.

const PX := 2.5
const X0 := -500.0            # world x of image column 0
const Y0 := -100.0            # world y of image row 0
const IMG_W := 1040
const IMG_H := 440

var sim: SimWorld
var arena: ArenaData
var _img: Image
var _tex: ImageTexture
var _fill: Image
var _crust: Image
var _last_heights: PackedFloat32Array
var _obs_tex: Dictionary = {}
var _t := 0.0


func setup(s: SimWorld, a: ArenaData) -> void:
	sim = s
	arena = a
	_fill = _load_image("res://assets/terrain/%s_fill.png" % a.id, Color(0.4, 0.3, 0.2))
	_crust = _load_image("res://assets/terrain/%s_crust.png" % a.id, Color(0.5, 0.8, 0.3))
	_img = Image.create(IMG_W, IMG_H, false, Image.FORMAT_RGBA8)
	for x in IMG_W:
		_paint_column(x)
	_tex = ImageTexture.create_from_image(_img)
	_last_heights = sim.heights.duplicate()
	for k in ["desk", "locker", "metal_wall", "metal_beam", "slot", "platform"]:
		var p := "res://assets/terrain/obstacles/%s.png" % k
		if ResourceLoader.exists(p):
			_obs_tex[k] = load(p)
	queue_redraw()


func _load_image(path: String, fallback: Color) -> Image:
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		return img
	var img2 := Image.create(128, 8, false, Image.FORMAT_RGBA8)
	img2.fill(fallback)
	return img2


func _surface_row(col: int) -> int:
	var world_x := X0 + (col + 0.5) * PX
	var gx := clampf(world_x, 0.0, SimWorld.W)
	return int(floor((sim.ground_y(gx) - Y0) / PX))


func _paint_column(col: int) -> void:
	_img.fill_rect(Rect2i(col, 0, 1, IMG_H), Color(0, 0, 0, 0))
	var top := clampi(_surface_row(col), 0, IMG_H - 1)
	var fx := col % _fill.get_width()
	var fh := mini(_fill.get_height(), IMG_H)
	if top < fh:
		_img.blit_rect(_fill, Rect2i(fx, top, 1, fh - top), Vector2i(col, top))
	var cx := col % _crust.get_width()
	var ch := _crust.get_height()
	var y0 := top - 1
	if y0 < 0:
		_img.blit_rect(_crust, Rect2i(cx, -y0, 1, ch + y0), Vector2i(col, 0))
	else:
		_img.blend_rect(_crust, Rect2i(cx, 0, 1, ch), Vector2i(col, y0))
	# shadow side of slopes: darken the crust where the ground drops to the right
	var right := _surface_row(col + 1)
	if right > top + 1 and top + 1 < IMG_H:
		var c := _img.get_pixel(col, mini(top + 1, IMG_H - 1))
		_img.set_pixel(col, mini(top + 1, IMG_H - 1), c.darkened(0.25))


## Re-paints only columns whose ground changed since the last refresh.
func refresh() -> void:
	if sim == null:
		return
	var h := sim.heights
	var changed_min := -1
	var changed_max := -1
	for i in h.size():
		if i >= _last_heights.size() or absf(h[i] - _last_heights[i]) > 0.01:
			if changed_min < 0:
				changed_min = i
			changed_max = i
	if changed_min >= 0:
		var x0 := int(floor((changed_min * SimWorld.COL_W - X0) / PX)) - 3
		var x1 := int(ceil((changed_max * SimWorld.COL_W - X0) / PX)) + 3
		for col in range(clampi(x0, 0, IMG_W - 1), clampi(x1, 0, IMG_W - 1) + 1):
			_paint_column(col)
		_tex.update(_img)
		_last_heights = h.duplicate()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if arena and arena.obstacle_set == "vegas":
		queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	draw_set_transform(Vector2(X0, Y0), 0.0, Vector2(PX, PX))
	draw_texture(_tex, Vector2.ZERO)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for o in sim.obstacles:
		if o.alive:
			_draw_obstacle(o)


func _draw_obstacle(o: ObstacleState) -> void:
	var key := o.kind
	if key == "metal":
		key = "metal_wall" if o.rect.size.y > o.rect.size.x else "metal_beam"
	var r := o.rect
	var tex: Texture2D = _obs_tex.get(key)
	var pos := (r.position / PX).floor() * PX
	if tex:
		# sprites include a 1px outline margin
		draw_set_transform(pos - Vector2(PX, PX), 0.0, Vector2(PX, PX))
		draw_texture(tex, Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		draw_rect(r, Color(0.5, 0.5, 0.55))
	if key == "slot" and int(_t * 5.0) % 2 == 0:
		for i in 3:
			draw_rect(Rect2(pos + Vector2((4 + i * 6) * PX, 2 * PX), Vector2(PX, PX)), Color(1, 0.95, 0.5))
	if o.destructible and o.hp < o.max_hp * 0.6:
		var c := pos + (r.size * 0.5 / PX).floor() * PX
		for p in [Vector2(-2, -3), Vector2(-1, -2), Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 2), Vector2(2, 1)]:
			draw_rect(Rect2(c + p * PX, Vector2(PX, PX)), Color(0.08, 0.05, 0.1))
