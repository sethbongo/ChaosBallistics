class_name SimWorld
extends RefCounted
## Deterministic battle simulation: terrain, fighters, obstacles and
## projectiles, stepped at a fixed 60 Hz. It contains NO nodes or drawing.
##
## Why a separate simulation?
##  * The Battle scene only *displays* this state, so visuals can never change
##    the physics.
##  * The AI can clone the world and test hundreds of shots invisibly.
##  * Online play sends only the shot inputs (angle, power, weapon, ability
##    frame); both phones run the same simulation, and the host sends an
##    authoritative snapshot at the end of every turn to correct any drift.
##  * Unit tests can run it without a screen.
##
## Physics model (per frame, split into SUBSTEPS for accurate collisions):
##   acceleration = (wind * WIND_ACCEL * weapon.wind_factor,
##                   arena.gravity * weapon.gravity_modifier) + arena effects
##   velocity    += acceleration * dt          (semi-implicit Euler)
##   velocity    *= (1 - arena.drag * dt)      (water only)
##   position    += velocity * dt
## Launch velocity = (cos(angle), -sin(angle)) * weapon.speed * power.

const DT := 1.0 / 60.0
const SUBSTEPS := 4
const W := TerrainGen.WORLD_W
const H := TerrainGen.WORLD_H
const COL_W := TerrainGen.COL_W
const BEDROCK := TerrainGen.BEDROCK
const WIND_ACCEL := 22.0          # px/s^2 per wind unit (wind ranges -10..10)
const OWNER_GRACE := 8            # frames a new shot cannot hit its own thrower
const BOOMERANG_PULL := 260.0     # px/s^2 pulling boomerangs back
const HEAT_LIFT := 1150.0         # px/s^2 upward inside a heat column
const MAX_COLLAPSE_STEP := 9.0    # max height difference between columns (volcano)
const WALK_SPEED := 110.0
const FUEL_PER_PX := 0.55
const LAVA_DAMAGE := 15

const BUBBLE_WEAPON := preload("res://resources/weapons/bubble_mine.tres")

var arena: ArenaData
var heights: PackedFloat32Array
var fighters: Array[FighterState] = []
var obstacles: Array[ObstacleState] = []
var projectiles: Array[ProjectileState] = []
var heat_zones: Array = []      # [[x0, x1], ...]
var currents: Array = []        # [[y0, y1, accel], ...]
var wind: float = 0.0           # -10..10
var frame: int = 0              # frames since the current shot was fired
var events: Array = []          # presentation events, drained by the Battle scene
var preview: bool = false       # true for invisible AI / prediction copies
var shot: Dictionary = {}       # statistics of the current shot (rewards, finishers)
var pending_ability_frame: int = -1
var terrain_dirty: bool = false
var obstacles_dirty: bool = false
var first_impact = null         # Vector2 of the first explosion (AI uses it)
var _next_id: int = 1
var _rng_state: int = 12345


# ------------------------------------------------------------------ setup

## fighter_cfgs: [{char_id, hp}, ...] (Session.fighters entries work directly)
func setup(arena_data: ArenaData, seed_value: int, fighter_cfgs: Array) -> void:
	arena = arena_data
	var gen := TerrainGen.generate(arena, seed_value)
	heights = gen["heights"]
	obstacles.clear()
	for o in gen["obstacles"]:
		obstacles.append(o)
	heat_zones = gen["heat"]
	currents = gen["currents"]
	_rng_state = seed_value & 0x7fffffff
	fighters.clear()
	var spawns: Array = gen["spawns"]
	for i in fighter_cfgs.size():
		var cfg: Dictionary = fighter_cfgs[i]
		var f := FighterState.new()
		f.slot = i
		f.char_id = str(cfg.get("char_id", "rascal"))
		f.max_hp = float(cfg.get("hp", 100))
		f.hp = f.max_hp
		var sx: float = spawns[i % spawns.size()]
		f.pos = Vector2(sx, ground_y(sx))
		f.facing = 1 if sx < W * 0.5 else -1
		fighters.append(f)
	reset_shot(0)


func reset_shot(owner: int) -> void:
	frame = 0
	first_impact = null
	pending_ability_frame = -1
	shot = {"owner": owner, "damage_dealt": 0, "headshot": false, "direct_zone": "",
		"special_used": false, "special_hit": false, "bounced": false, "coins": 0,
		"objects": 0, "hit_slots": [], "lightning": false}


func ground_y(x: float) -> float:
	return TerrainGen.ground_at(heights, x)


func terrain_normal(x: float) -> Vector2:
	var dy := ground_y(x + 4.0) - ground_y(x - 4.0)
	return Vector2(dy, -8.0).normalized()


func wind_accel() -> float:
	return wind * WIND_ACCEL


# ------------------------------------------------------------------ turns

## Called when a fighter's turn starts: refuel, tick status effects.
func begin_turn(slot: int) -> void:
	var f := fighters[slot]
	f.fuel = 100.0
	if f.stuck_turns > 0:
		f.fuel = 0.0
		f.stuck_turns -= 1
	if f.special_cooldown > 0:
		f.special_cooldown -= 1


## Effects applied once everything has settled after a shot (lava burns).
func end_turn_effects() -> void:
	if arena.lava_level <= 0.0:
		return
	for f in fighters:
		if f.hp > 0.0 and f.pos.y >= arena.lava_level - 2.0:
			f.hp = maxf(0.0, f.hp - LAVA_DAMAGE)
			_emit({"type": "hit", "slot": f.slot, "dmg": LAVA_DAMAGE, "zone": "lava", "pos": f.center(), "owner": -1})


func walk(slot: int, dir: int, dt: float) -> bool:
	var f := fighters[slot]
	f.facing = dir
	if f.airborne or f.fuel <= 0.0 or f.hp <= 0.0:
		return false
	var nx := clampf(f.pos.x + dir * WALK_SPEED * dt, 16.0, W - 16.0)
	var ny := ground_y(nx)
	var run := absf(nx - f.pos.x)
	if run < 0.01:
		return false
	if f.pos.y - ny > run * 1.8 + 0.5:
		return false   # too steep to climb
	var body := Rect2(nx - 10.0, ny - 80.0, 20.0, 78.0)
	for o in obstacles:
		if o.alive and o.rect.intersects(body):
			return false
	f.pos.x = nx
	if ny > f.pos.y + 6.0:
		f.airborne = true   # walked off a ledge: fall
	else:
		f.pos.y = ny
	f.fuel = maxf(0.0, f.fuel - run * FUEL_PER_PX)
	return true


# ------------------------------------------------------------------ shooting

func fire(slot: int, weapon: WeaponData, angle_deg: float, power: float) -> void:
	reset_shot(slot)
	var f := fighters[slot]
	var a := deg_to_rad(angle_deg)
	var dir := Vector2(cos(a), -sin(a))
	if absf(dir.x) > 0.05:
		f.facing = 1 if dir.x > 0.0 else -1
	var origin := f.pos + Vector2(0, -58) + dir * 30.0
	var p := _spawn(weapon, slot, origin, dir * weapon.speed * clampf(power, 0.05, 1.0))
	p.launch_dir = 1.0 if dir.x >= 0.0 else -1.0
	_emit({"type": "fire", "slot": slot, "weapon": weapon.id, "pos": origin})


func _spawn(weapon: WeaponData, owner: int, pos: Vector2, vel: Vector2) -> ProjectileState:
	var p := ProjectileState.new()
	p.id = _next_id
	_next_id += 1
	p.weapon = weapon
	p.owner_slot = owner
	p.pos = pos
	p.vel = vel
	p.radius = weapon.size * 0.7
	p.bounces_left = weapon.bounce_count
	p.bounciness = weapon.bounciness
	p.launch_dir = 1.0 if vel.x >= 0.0 else -1.0
	projectiles.append(p)
	return p


## The original (non-split) projectile that can still use its special.
func main_projectile() -> ProjectileState:
	for p in projectiles:
		if p.alive and not p.is_child:
			return p
	return null


func can_use_ability() -> bool:
	var p := main_projectile()
	return p != null and p.weapon.has_special() and not p.special_used \
		and fighters[p.owner_slot].special_ready()


## Activates the mid-air special of the flying projectile (tap during flight).
func trigger_ability() -> bool:
	if not can_use_ability():
		return false
	var p := main_projectile()
	var w := p.weapon
	p.special_used = true
	shot["special_used"] = true
	fighters[p.owner_slot].special_cooldown = 2
	match w.special_effect:
		WeaponData.Special.SPLIT3:
			_split(p, 0.15, false, false)
		WeaponData.Special.SPLIT3_BOUNCE:
			_split(p, 0.18, true, false)
		WeaponData.Special.MIRROR:
			_split(p, 0.13, false, true)
		WeaponData.Special.CHAIN_LIGHTNING:
			_chain_lightning(p)
		WeaponData.Special.RECALL:
			p.vel = -p.vel * 0.95
			p.launch_dir = -p.launch_dir
		WeaponData.Special.HOMING:
			p.homing_until = p.age + 42
		WeaponData.Special.RAGE:
			p.armed = WeaponData.Special.RAGE
			p.radius_mult *= 1.9
			p.damage_mult *= 1.35
			p.knockback_mult *= 1.5
		WeaponData.Special.TRANSMUTE, WeaponData.Special.STICKY, WeaponData.Special.TIDAL_PULL:
			p.armed = w.special_effect
		WeaponData.Special.HEROIC_BOUNCE:
			p.armed = WeaponData.Special.HEROIC_BOUNCE
		WeaponData.Special.GRAVITY_FLIP:
			p.gravity_flip_until = p.age + 54
		WeaponData.Special.RICOCHET:
			p.bounces_left += 3
			p.bounciness = 0.85
			p.chaotic = true
		WeaponData.Special.BUBBLES:
			for k in 3:
				var b := _spawn(BUBBLE_WEAPON, p.owner_slot, p.pos + Vector2((k - 1) * 14.0, 0),
					p.vel * 0.3 + Vector2((k - 1) * 110.0, -80.0))
				b.is_child = true
				b.special_used = true
				b.lifetime = 60 * 5
		WeaponData.Special.STRETCH_DASH:
			var dx := signf(p.vel.x) if absf(p.vel.x) > 1.0 else p.launch_dir
			p.dash_until = p.age + 26
			p.dash_vel = Vector2(dx * 1500.0, 0.0)
		WeaponData.Special.SHOCKWAVE:
			_shockwave(p)
		WeaponData.Special.POWER_THROW:
			p.vel *= 1.5
			p.damage_mult *= 1.4
			p.knockback_mult *= 1.3
		WeaponData.Special.PHASE:
			p.phase_until = p.age + 40
	_emit({"type": "special", "pos": p.pos, "effect": w.special_effect, "slot": p.owner_slot, "name": w.special_name})
	return true


func _split(p: ProjectileState, spread: float, bouncy: bool, decoy: bool) -> void:
	for sgn in [-1.0, 1.0]:
		var c := _spawn(p.weapon, p.owner_slot, p.pos, p.vel.rotated(spread * sgn))
		c.is_child = true
		c.special_used = true
		c.launch_dir = p.launch_dir
		c.is_decoy = decoy
		c.damage_mult = p.damage_mult * (1.0 if decoy else 0.7)
		if bouncy:
			c.bounces_left = 2
	if not decoy:
		p.damage_mult *= 0.7
	if bouncy:
		p.bounces_left = 2


func _nearest_enemy(p: ProjectileState) -> FighterState:
	var best: FighterState = null
	var best_d := INF
	for f in fighters:
		if f.slot == p.owner_slot:
			continue
		var d := f.center().distance_to(p.pos)
		if d < best_d:
			best_d = d
			best = f
	return best


func _chain_lightning(p: ProjectileState) -> void:
	shot["lightning"] = true
	var target := _nearest_enemy(p)
	if target and target.center().distance_to(p.pos) <= 360.0:
		_emit({"type": "lightning", "from": p.pos, "to": target.center()})
		_damage(target, 14, p.owner_slot, "shock", false, p)
	else:
		var gx := p.pos.x
		var gp := Vector2(gx, ground_y(gx))
		_emit({"type": "lightning", "from": p.pos, "to": gp})
		carve(gp, 22.0)


func _shockwave(p: ProjectileState) -> void:
	_emit({"type": "shockwave", "pos": p.pos})
	for f in fighters:
		if f.slot == p.owner_slot:
			continue
		var d := f.center() - p.pos
		if absf(d.y) < 150.0 and absf(d.x) < 560.0:
			var push := signf(d.x if absf(d.x) > 1.0 else p.launch_dir) * 560.0 * (1.0 - absf(d.x) / 560.0 * 0.6)
			_launch(f, Vector2(push, -220.0))
			_damage(f, 10, p.owner_slot, "shock", false, p)


# ------------------------------------------------------------------ stepping

func step() -> void:
	frame += 1
	if pending_ability_frame >= 0 and frame >= pending_ability_frame:
		pending_ability_frame = -1
		trigger_ability()
	var count := projectiles.size()
	for i in count:
		var p := projectiles[i]
		if p.alive:
			_step_projectile(p)
	if projectiles.size() > 0:
		var keep: Array[ProjectileState] = []
		for p in projectiles:
			if p.alive:
				keep.append(p)
		projectiles = keep
	_step_fighters()
	_step_obstacles()


func is_settled() -> bool:
	if not projectiles.is_empty():
		return false
	for f in fighters:
		if f.airborne:
			return false
	return true


func _acceleration(p: ProjectileState) -> Vector2:
	var w := p.weapon
	var g := arena.gravity * w.gravity_modifier
	if p.age < p.gravity_flip_until:
		g = -g * 0.9
	var acc := Vector2(wind * WIND_ACCEL * w.wind_factor, g)
	if w.trajectory_type == WeaponData.Trajectory.BOOMERANG:
		acc.x -= p.launch_dir * BOOMERANG_PULL
	for z in heat_zones:
		if p.pos.x >= z[0] and p.pos.x <= z[1]:
			acc.y -= HEAT_LIFT
	for c in currents:
		if p.pos.y >= c[0] and p.pos.y <= c[1]:
			acc.x += c[2]
	return acc


func _step_projectile(p: ProjectileState) -> void:
	p.age += 1
	if p.age > p.lifetime:
		if p.weapon.id == "bubble_mine":
			_impact(p, p.pos, null, "")
		else:
			p.alive = false
		return
	if p.age < p.homing_until:
		var t := _nearest_enemy(p)
		if t:
			var desired := (t.center() - p.pos).normalized() * maxf(p.vel.length(), 650.0)
			p.vel = p.vel.lerp(desired, 0.14)
	if p.dash_until > 0 and p.age >= p.dash_until:
		p.vel = p.dash_vel * 0.45
		p.dash_until = -1
	var h := DT / SUBSTEPS
	for s in SUBSTEPS:
		var acc := _acceleration(p)
		if p.age < p.dash_until:
			p.vel = p.dash_vel
			acc = Vector2.ZERO
		p.vel += acc * h
		if arena.drag > 0.0:
			p.vel *= (1.0 - arena.drag * h)
		var prev := p.pos
		p.pos += p.vel * h
		if _collide(p, prev):
			return


## Returns true when the projectile stops moving this substep.
func _collide(p: ProjectileState, prev: Vector2) -> bool:
	if p.pos.x < -150.0 or p.pos.x > W + 150.0 or p.pos.y > H + 80.0 or p.pos.y < -4000.0:
		p.alive = false
		_emit({"type": "miss", "pos": p.pos})
		return true
	for f in fighters:
		if f.slot == p.owner_slot and p.age < OWNER_GRACE:
			continue
		var zone := DamageCalc.hit_zone(f.pos, p.pos, p.radius)
		if zone != DamageCalc.ZONE_NONE:
			_impact(p, p.pos, f, zone)
			return true
	var phasing := p.is_phasing()
	if not phasing:
		for o in obstacles:
			if not o.alive or not DamageCalc._circle_rect(p.pos, p.radius, o.rect):
				continue
			if o.bouncy and p.ricochets < 4:
				_bounce_rect(p, prev, o, 0.92)
				p.ricochets += 1
				_emit({"type": "bounce", "pos": p.pos, "metal": true})
				return false
			if p.bounces_left > 0:
				_bounce_rect(p, prev, o, p.bounciness)
				p.bounces_left -= 1
				_emit({"type": "bounce", "pos": p.pos, "metal": false})
				return false
			_impact(p, p.pos, null, "")
			return true
	if phasing or p.pos.x < 0.0 or p.pos.x > W:
		return false
	var gy := ground_y(p.pos.x)
	if p.pos.y + p.radius * 0.5 < gy:
		return false
	if p.armed == WeaponData.Special.HEROIC_BOUNCE:
		p.armed = WeaponData.Special.NONE
		var t := _nearest_enemy(p)
		p.pos.y = gy - p.radius - 1.0
		if t:
			var spd := maxf(p.vel.length() * 0.85, 650.0)
			p.vel = (t.head() + Vector2(0, -50) - p.pos).normalized() * spd
		else:
			p.vel = Vector2(p.vel.x, -absf(p.vel.y))
		p.bounced = true
		shot["bounced"] = true
		_emit({"type": "bounce", "pos": p.pos, "metal": false, "heroic": true})
		return false
	if p.bounces_left > 0:
		p.bounces_left -= 1
		_bounce_terrain(p, gy)
		return not p.alive
	_impact(p, Vector2(p.pos.x, minf(p.pos.y, gy)), null, "")
	return true


func _bounce_terrain(p: ProjectileState, gy: float) -> void:
	var n := terrain_normal(p.pos.x)
	p.pos.y = gy - p.radius * 0.5 - 1.0
	var v := p.vel
	var vn := v.dot(n)
	if vn < 0.0:
		v -= 2.0 * vn * n
	v *= p.bounciness
	if p.chaotic:
		v = v.rotated((_rand() - 0.5) * 1.1)
		if v.dot(n) < 0.0:
			v = -v
	p.vel = v
	p.bounced = true
	shot["bounced"] = true
	_emit({"type": "bounce", "pos": p.pos, "metal": false})
	if v.length() < 70.0:
		_impact(p, p.pos, null, "")


func _bounce_rect(p: ProjectileState, prev: Vector2, o: ObstacleState, keep: float) -> void:
	var r := o.rect.grow(p.radius)
	var was_side := prev.x <= r.position.x or prev.x >= r.end.x
	var was_vert := prev.y <= r.position.y or prev.y >= r.end.y
	if was_side and not was_vert:
		p.vel.x = -p.vel.x
	elif was_vert and not was_side:
		p.vel.y = -p.vel.y
	else:
		p.vel = -p.vel
	p.vel *= keep
	p.pos = prev
	p.bounced = true
	shot["bounced"] = true


# ------------------------------------------------------------------ impacts

func _impact(p: ProjectileState, point: Vector2, target: FighterState, zone: String) -> void:
	p.alive = false
	if first_impact == null:
		first_impact = point
	var w := p.weapon
	var dmg := w.damage * p.damage_mult
	var radius := w.explosion_radius * p.radius_mult
	var kb := w.knockback * p.knockback_mult
	if p.is_decoy:
		dmg *= 0.3
		radius *= 0.55
		kb *= 0.3
	var owner := p.owner_slot
	_emit({"type": "explosion", "pos": point, "radius": radius, "weapon": w.id, "color": w.color,
		"big": radius >= 58.0, "armed": p.armed, "decoy": p.is_decoy})
	if target != null:
		_damage(target, DamageCalc.direct_damage(dmg, zone), owner, zone, true, p)
	for f in fighters:
		if f == target:
			continue
		var sd := DamageCalc.splash_damage(dmg, point.distance_to(f.center()), radius, f.slot == owner)
		if sd > 0:
			_damage(f, sd, owner, "splash", false, p)
	for f in fighters:
		var kv := DamageCalc.knockback(point, f.center(), kb, radius)
		if p.armed == WeaponData.Special.TIDAL_PULL and f.slot != owner:
			var to_c := point - f.center()
			if to_c.length() < 280.0:
				kv = to_c.normalized() * minf(to_c.length() * 3.2, 520.0) + Vector2(0, -170)
		if kv != Vector2.ZERO:
			_launch(f, kv)
	if p.armed == WeaponData.Special.TIDAL_PULL:
		_emit({"type": "vortex", "pos": point})
		for f in fighters:
			if f.slot != owner and f.center().distance_to(point) < 240.0:
				_damage(f, 6, owner, "splash", false, p)
	if p.armed == WeaponData.Special.STICKY:
		_emit({"type": "sticky", "pos": point, "radius": radius * 1.4})
		for f in fighters:
			if f.slot != owner and f.center().distance_to(point) < radius * 1.4 + 20.0:
				f.stuck_turns = 1
				_damage(f, 6, owner, "splash", false, p)
	if p.armed == WeaponData.Special.TRANSMUTE:
		raise_mound(point, radius * 1.3)
		_emit({"type": "transmute", "pos": point, "radius": radius * 1.3})
	else:
		carve(point, radius * w.crater_scale * (0.6 if p.is_decoy else 1.0))
	_damage_obstacles(point, radius, dmg, owner)


func _damage(f: FighterState, amount: int, owner: int, zone: String, direct: bool, p: ProjectileState) -> void:
	if amount <= 0:
		return
	f.hp = maxf(0.0, f.hp - amount)
	if f.slot != owner and owner >= 0:
		shot["damage_dealt"] = int(shot["damage_dealt"]) + amount
		if not shot["hit_slots"].has(f.slot):
			shot["hit_slots"].append(f.slot)
		if direct:
			var cur: String = shot["direct_zone"]
			if cur == "" or DamageCalc.zone_multiplier(zone) > DamageCalc.zone_multiplier(cur):
				shot["direct_zone"] = zone
		if zone == DamageCalc.ZONE_HEAD:
			shot["headshot"] = true
		if p != null and (p.special_used or p.is_child):
			shot["special_hit"] = true
	var where := f.head() if zone == DamageCalc.ZONE_HEAD else f.center()
	_emit({"type": "hit", "slot": f.slot, "dmg": amount, "zone": zone, "pos": where, "owner": owner, "direct": direct})


func _launch(f: FighterState, v: Vector2) -> void:
	f.vel += v
	f.airborne = true
	_emit({"type": "knockback", "slot": f.slot, "force": v.length()})


func _damage_obstacles(point: Vector2, radius: float, dmg: float, owner: int) -> void:
	for o in obstacles:
		if not o.alive or not o.destructible:
			continue
		var closest := Vector2(clampf(point.x, o.rect.position.x, o.rect.end.x), clampf(point.y, o.rect.position.y, o.rect.end.y))
		var d := closest.distance_to(point)
		if d > radius:
			continue
		o.hp -= dmg * (1.0 - 0.5 * d / maxf(radius, 1.0))
		obstacles_dirty = true
		if o.hp <= 0.0:
			o.alive = false
			shot["objects"] = int(shot["objects"]) + 1
			if o.coins > 0 and owner == int(shot["owner"]):
				shot["coins"] = int(shot["coins"]) + o.coins
			_emit({"type": "obstacle_destroyed", "kind": o.kind, "rect": o.rect, "coins": o.coins, "slot": owner})


# ------------------------------------------------------------------ terrain

## Digs a circular crater. Columns whose surface is inside the circle are
## lowered to the bottom of the circle.
func carve(c: Vector2, r: float) -> void:
	if preview:
		return
	r = maxf(r, 6.0)
	var i0 := clampi(int((c.x - r) / COL_W), 0, heights.size() - 1)
	var i1 := clampi(int((c.x + r) / COL_W) + 1, 0, heights.size() - 1)
	var changed := false
	for i in range(i0, i1 + 1):
		var dx := i * COL_W - c.x
		if absf(dx) > r:
			continue
		var dy := sqrt(r * r - dx * dx)
		var bottom := minf(c.y + dy, BEDROCK)
		var top := c.y - dy
		if heights[i] < bottom and heights[i] >= top - 6.0:
			heights[i] = bottom
			changed = true
	if changed:
		terrain_dirty = true
		if arena.collapse:
			_collapse(i0 - 16, i1 + 16)


## Raises a rounded hill (Circe's Transmutation).
func raise_mound(c: Vector2, r: float) -> void:
	if preview:
		return
	var i0 := clampi(int((c.x - r) / COL_W), 0, heights.size() - 1)
	var i1 := clampi(int((c.x + r) / COL_W) + 1, 0, heights.size() - 1)
	for i in range(i0, i1 + 1):
		var dx := i * COL_W - c.x
		if absf(dx) > r:
			continue
		var dy := sqrt(r * r - dx * dx)
		heights[i] = maxf(minf(heights[i], c.y + 12.0 - dy * 1.1), 200.0)
	terrain_dirty = true


## Sand-pile relaxation: steep blasted walls slump down (volcano arena).
func _collapse(a: int, b: int) -> void:
	a = clampi(a, 0, heights.size() - 2)
	b = clampi(b, 1, heights.size() - 1)
	var moved := 0.0
	for it in 40:
		var any := false
		for i in range(a, b):
			var diff := heights[i + 1] - heights[i]
			if absf(diff) > MAX_COLLAPSE_STEP:
				var m := (absf(diff) - MAX_COLLAPSE_STEP) * 0.5
				if diff > 0.0:          # column i is higher (smaller y)
					heights[i] += m
					heights[i + 1] -= m
				else:
					heights[i] -= m
					heights[i + 1] += m
				moved += m
				any = true
		if not any:
			break
	if moved > 40.0:
		_emit({"type": "collapse", "x": (a + b) * 0.5 * COL_W})


func _step_fighters() -> void:
	var g := maxf(arena.gravity, 260.0)
	for f in fighters:
		var gy := ground_y(f.pos.x)
		if not f.airborne:
			if f.pos.y < gy - 2.0:
				f.airborne = true
			elif f.pos.y > gy:
				f.pos.y = gy
		if not f.airborne:
			continue
		f.vel.y += g * DT
		if arena.drag > 0.0:
			f.vel *= (1.0 - arena.drag * DT)
		f.pos += f.vel * DT
		if f.pos.x < 16.0:
			f.pos.x = 16.0
			f.vel.x = absf(f.vel.x) * 0.3
		elif f.pos.x > W - 16.0:
			f.pos.x = W - 16.0
			f.vel.x = -absf(f.vel.x) * 0.3
		gy = ground_y(f.pos.x)
		if f.pos.y >= gy and f.vel.y >= 0.0:
			f.pos.y = gy
			f.vel = Vector2.ZERO
			f.airborne = false
			_emit({"type": "land", "slot": f.slot})


func _step_obstacles() -> void:
	for o in obstacles:
		if not o.alive or o.floating:
			continue
		var gy := TerrainGen.top_over(heights, o.rect.position.x + 4.0, o.rect.end.x - 4.0)
		var gap := gy - (o.rect.end.y - 4.0)
		if gap > 1.0:
			o.rect.position.y += minf(gap, 9.0)
			obstacles_dirty = true


# ------------------------------------------------------------------ AI / preview helpers

func clone_preview() -> SimWorld:
	var s := SimWorld.new()
	s.arena = arena
	s.heights = heights
	for f in fighters:
		s.fighters.append(f.copy())
	for o in obstacles:
		s.obstacles.append(o.copy())
	s.heat_zones = heat_zones
	s.currents = currents
	s.wind = wind
	s.preview = true
	s._rng_state = _rng_state
	return s


## Runs a shot invisibly and reports where it landed and what it did.
func simulate_shot(slot: int, weapon: WeaponData, angle_deg: float, power: float, ability_frame: int = -1) -> Dictionary:
	var s := clone_preview()
	s.fire(slot, weapon, angle_deg, power)
	s.pending_ability_frame = ability_frame
	var guard := 0
	while not s.projectiles.is_empty() and guard < 900:
		s.step()
		guard += 1
	var dmg := {}
	for i in fighters.size():
		dmg[i] = fighters[i].hp - s.fighters[i].hp
	return {"impact": s.first_impact, "damage": dmg, "headshot": s.shot["headshot"], "zone": s.shot["direct_zone"]}


## Points of the first part of a trajectory for the aiming guide. Wind and
## arena currents are deliberately ignored so the guide never gives away the
## exact solution - players still have to read the wind and remember shots.
func predict_points(slot: int, weapon: WeaponData, angle_deg: float, power: float, frames: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var f := fighters[slot]
	var a := deg_to_rad(angle_deg)
	var dir := Vector2(cos(a), -sin(a))
	var pos := f.pos + Vector2(0, -58) + dir * 30.0
	var vel := dir * weapon.speed * clampf(power, 0.05, 1.0)
	var launch := 1.0 if dir.x >= 0.0 else -1.0
	for i in frames:
		var acc := Vector2(0, arena.gravity * weapon.gravity_modifier)
		if weapon.trajectory_type == WeaponData.Trajectory.BOOMERANG:
			acc.x -= launch * BOOMERANG_PULL
		vel += acc * DT
		if arena.drag > 0.0:
			vel *= (1.0 - arena.drag * DT)
		pos += vel * DT
		if i % 3 == 0:
			pts.append(pos)
		if pos.y >= ground_y(pos.x):
			break
	return pts


# ------------------------------------------------------------------ network snapshot

func snapshot() -> Dictionary:
	var fs: Array = []
	for f in fighters:
		fs.append(f.to_array())
	var os: Array = []
	for o in obstacles:
		os.append([o.alive, o.hp, o.rect.position.x, o.rect.position.y])
	return {"h": heights, "f": fs, "o": os, "wind": wind}


func apply_snapshot(d: Dictionary) -> void:
	heights = d["h"]
	var fs: Array = d["f"]
	for i in mini(fs.size(), fighters.size()):
		fighters[i].from_array(fs[i])
	var os: Array = d["o"]
	for i in mini(os.size(), obstacles.size()):
		var o := obstacles[i]
		o.alive = bool(os[i][0])
		o.hp = float(os[i][1])
		o.rect.position = Vector2(float(os[i][2]), float(os[i][3]))
	wind = float(d.get("wind", wind))
	projectiles.clear()
	terrain_dirty = true
	obstacles_dirty = true


# ------------------------------------------------------------------ misc

func _emit(ev: Dictionary) -> void:
	if not preview:
		events.append(ev)


## Deterministic pseudo-random number (same on every device).
func _rand() -> float:
	_rng_state = (_rng_state * 1103515245 + 12345) & 0x7fffffff
	return float(_rng_state) / 2147483647.0
