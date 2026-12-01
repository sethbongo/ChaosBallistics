class_name ProjectileView
extends Node2D
## Reusable projectile scene: draws one ProjectileState with its pixel-art
## sprite (assets/projectiles/<weapon>.png) and a trail of square pixels.
## Views are pooled by the battle, so split shots create no garbage.

const PX := 2.5          # world units per art pixel
const TRAIL_LEN := 14

static var _tex_cache: Dictionary = {}

var state: ProjectileState
var trail_color: Color = Color(1, 1, 1, 0.6)
var rainbow: bool = false
var _tex: Texture2D
var _trail: PackedVector2Array = PackedVector2Array()
var _t: float = 0.0
var _spin: float = 0.0


static func texture_for(weapon_id: String) -> Texture2D:
	if not _tex_cache.has(weapon_id):
		var path := "res://assets/projectiles/%s.png" % weapon_id
		_tex_cache[weapon_id] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[weapon_id]


func bind(p: ProjectileState, trail: Color, is_rainbow: bool) -> void:
	state = p
	trail_color = trail
	rainbow = is_rainbow
	_tex = texture_for(p.weapon.id)
	_trail.clear()
	_t = 0.0
	_spin = 0.0
	position = p.pos
	visible = true


func release() -> void:
	state = null
	visible = false
	_trail.clear()


func _process(delta: float) -> void:
	if state == null:
		return
	_t += delta
	position = state.pos
	_trail.append(state.pos)
	if _trail.size() > TRAIL_LEN:
		_trail.remove_at(0)
	if state.weapon.spin:
		_spin += delta * 16.0 * signf(state.vel.x if absf(state.vel.x) > 1.0 else 1.0)
	modulate.a = 0.25 if state.is_phasing() else 1.0
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	# pixel trail: squares that shrink and fade, snapped to the art-pixel grid
	var n := _trail.size()
	for i in range(n - 1):
		var k := float(i) / float(n)
		var c := trail_color
		if rainbow:
			c = Color.from_hsv(fmod(_t * 0.8 + k, 1.0), 0.85, 1.0)
		c.a = 0.25 + 0.6 * k
		var sz := (1.0 + floorf(k * 2.5)) * PX
		var p := ((_trail[i] - position) / PX).floor() * PX
		draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)
	if state.armed != WeaponData.Special.NONE or state.homing_until > state.age:
		var glow := Color(1, 0.25, 0.15, 0.5) if state.armed == WeaponData.Special.RAGE else Color(0.45, 0.9, 1.0, 0.5)
		var r := (8.0 + (2.0 if int(_t * 12.0) % 2 == 0 else 0.0)) * PX
		draw_rect(Rect2(-r, -PX, r * 2.0, PX * 2.0), glow)
		draw_rect(Rect2(-PX, -r, PX * 2.0, r * 2.0), glow)
	if _tex == null:
		draw_rect(Rect2(-3 * PX, -3 * PX, 6 * PX, 6 * PX), state.weapon.color)
		return
	var rot := _spin if state.weapon.spin else state.vel.angle()
	# rotate in 22.5 degree steps: keeps the pixel art from shimmering
	rot = snappedf(rot, PI / 8.0)
	var sc := 0.6 if state.is_decoy else 1.0
	draw_set_transform(Vector2.ZERO, rot, Vector2(PX, PX) * sc)
	var s := _tex.get_size()
	draw_texture(_tex, -s * 0.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)
