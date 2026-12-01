class_name ArenaAmbient
extends Node2D
## Animated stage life drawn as pixel particles on the art-pixel grid
## (1 px = 2.5 world units): embers and smoke on the volcano, blowing sand,
## bubbles and fish underwater, fireworks over Vegas, twinkling stars, dust
## storms, plus lava/plasma, heat columns and water currents (gameplay cues).

const PX := 2.5
const W := 1600.0

var sim: SimWorld
var arena: ArenaData
var _t := 0.0
var _parts: Array = []        # [pos, vel, life, max_life, color, size_px]
var _spawn_t := 0.0
var _streaks: Array = []
var _fish: Array = []
var _rng := RandomNumberGenerator.new()


func setup(s: SimWorld, a: ArenaData) -> void:
	sim = s
	arena = a
	_rng.seed = hash(a.id)
	for k in 16:
		_streaks.append([Vector2(_rng.randf_range(-300, W + 300), _rng.randf_range(60, 600)), _rng.randf_range(0.6, 1.4)])
	if a.id in ["underwater", "atlantis"]:
		for k in 6:
			_fish.append([Vector2(_rng.randf_range(-200, W + 200), _rng.randf_range(150, 520)), _rng.randf_range(20, 45) * (1 if k % 2 else -1), k % 3])


func _snap(p: Vector2) -> Vector2:
	return (p / PX).floor() * PX


func _emit(p: Vector2, v: Vector2, life: float, c: Color, size_px: int = 1) -> void:
	if _parts.size() > 220:
		return
	_parts.append([p, v, life, life, c, size_px])


func _process(delta: float) -> void:
	_t += delta
	if sim == null:
		return
	_spawn_t += delta
	while _spawn_t > 0.05:
		_spawn_t -= 0.05
		_spawn_ambient()
	var keep: Array = []
	for p in _parts:
		p[2] -= delta
		if p[2] > 0.0:
			p[0] += p[1] * delta
			keep.append(p)
	_parts = keep
	for s in _streaks:
		var pos: Vector2 = s[0]
		pos.x += sim.wind * 30.0 * float(s[1]) * delta
		if pos.x > W + 400:
			pos.x = -400
		elif pos.x < -400:
			pos.x = W + 400
		s[0] = pos
	for f in _fish:
		var fp: Vector2 = f[0]
		fp.x += float(f[1]) * delta
		fp.y += sin(_t + fp.x * 0.01) * 4.0 * delta
		if fp.x > W + 300:
			fp.x = -300
		elif fp.x < -300:
			fp.x = W + 300
		f[0] = fp
	queue_redraw()


func _spawn_ambient() -> void:
	var r := _rng
	match arena.id:
		"volcano":
			_emit(Vector2(r.randf_range(-200, W + 200), 900), Vector2(r.randf_range(-20, 20), r.randf_range(-120, -60)), r.randf_range(2.0, 5.0), Color(1.0, r.randf_range(0.4, 0.8), 0.1))
			if r.randf() < 0.15:
				_emit(Vector2(r.randf_range(0, W), 200), Vector2(r.randf_range(5, 25), -10), 6.0, Color(0.25, 0.18, 0.2, 0.6), 4)
		"desert", "mars":
			if r.randf() < 0.8:
				var dir := signf(sim.wind) if absf(sim.wind) > 0.3 else 1.0
				_emit(Vector2(-300.0 if dir > 0 else W + 300.0, r.randf_range(300, 760)), Vector2(dir * r.randf_range(250, 420), r.randf_range(-20, 20)), 6.0, Color(1.0, 0.82, 0.55, 0.7) if arena.id == "desert" else Color(0.95, 0.55, 0.35, 0.7))
		"underwater", "atlantis":
			if r.randf() < 0.5:
				_emit(Vector2(r.randf_range(-200, W + 200), 900), Vector2(r.randf_range(-8, 8), r.randf_range(-70, -35)), 12.0, Color(0.8, 0.97, 1.0, 0.8))
		"vegas":
			if r.randf() < 0.03:
				var c := Vector2(r.randf_range(100, W - 100), r.randf_range(80, 260))
				var col := Color.from_hsv(r.randf(), 0.8, 1.0)
				for k in 20:
					var a := k / 20.0 * TAU
					_emit(c, Vector2(cos(a), sin(a)) * r.randf_range(80, 140), 1.2, col)
		"moon", "sun", "prison", "school":
			if arena.id == "sun" and r.randf() < 0.6:
				_emit(Vector2(r.randf_range(-200, W + 200), 900), Vector2(r.randf_range(-15, 15), r.randf_range(-140, -80)), 4.0, Color(1, r.randf_range(0.7, 1.0), 0.3))
			if arena.id == "prison" and r.randf() < 0.1:
				_emit(Vector2(r.randf_range(0, W), 0), Vector2(r.randf_range(-6, 6), r.randf_range(15, 30)), 10.0, Color(0.85, 0.85, 0.9, 0.35))


func _draw() -> void:
	if sim == null:
		return
	var ws := absf(sim.wind)
	# wind streaks (stronger wind = longer, brighter): a visual hint, not a number
	if ws > 0.5:
		var col := Color(1, 1, 1, clampf(ws / 14.0, 0.08, 0.45))
		for s in _streaks:
			var p := _snap(s[0])
			var length := (3.0 + ws) * PX
			draw_rect(Rect2(p, Vector2(length, PX)), col)
	# stars twinkle (moon / vegas)
	if arena.id in ["moon", "vegas"]:
		for k in 24:
			var on := int(_t * 3.0 + k * 1.7) % 5 == 0
			if on:
				var sp := Vector2(fmod(k * 263.0, 2100.0) - 250.0, fmod(k * 97.0, 380.0) - 60.0)
				draw_rect(Rect2(_snap(sp), Vector2(PX, PX)), Color(1, 1, 1))
				draw_rect(Rect2(_snap(sp) + Vector2(-PX, 0), Vector2(PX * 3, PX * 0 + PX)), Color(1, 1, 1, 0.5))
	# fish
	for f in _fish:
		var fp := _snap(f[0])
		var dir := signf(float(f[1]))
		var colr: Color = [Color("ffb35c"), Color("7ce0ff"), Color("ff7a9a")][int(f[2])]
		draw_rect(Rect2(fp, Vector2(4 * PX, 2 * PX)), colr)
		draw_rect(Rect2(fp + Vector2((-1 if dir > 0 else 4) * PX, -PX * 0.0), Vector2(PX, 2 * PX)), colr.darkened(0.3))
		draw_rect(Rect2(fp + Vector2((3 if dir > 0 else 0) * PX, 0), Vector2(PX, PX)), Color(0.05, 0.05, 0.1))
	# heat columns
	for z in sim.heat_zones:
		var x0: float = z[0]
		var x1: float = z[1]
		var band := Color(1, 0.65, 0.15, 0.12 if int(_t * 6.0) % 2 == 0 else 0.18)
		draw_rect(Rect2(x0, -100, x1 - x0, 1100), band)
		for k in 8:
			var ph := fmod(_t * 0.8 + k / 8.0, 1.0)
			var px := lerpf(x0, x1, fmod(k * 0.37 + 0.13, 1.0))
			draw_rect(Rect2(_snap(Vector2(px, 880 - ph * 900)), Vector2(PX, PX * 2)), Color(1, 0.95, 0.5, 1.0 - ph))
	# water currents
	for c in sim.currents:
		var y0: float = c[0]
		var y1: float = c[1]
		var dir2 := signf(float(c[2]))
		draw_rect(Rect2(-800, y0, W + 1600, y1 - y0), Color(0.55, 1.0, 0.92, 0.07))
		for k in 14:
			var ph2 := fposmod(_t * 0.22 * dir2 + k / 14.0, 1.0)
			var x2 := -300.0 + ph2 * (W + 600.0)
			var yy := lerpf(y0 + 8.0, y1 - 8.0, fmod(k * 0.61, 1.0))
			var p2 := _snap(Vector2(x2, yy))
			draw_rect(Rect2(p2, Vector2(8 * PX, PX)), Color(0.75, 1.0, 0.95, 0.55))
			draw_rect(Rect2(p2 + Vector2((8 if dir2 > 0 else -1) * PX, -PX), Vector2(PX, PX * 3)), Color(0.75, 1.0, 0.95, 0.55))
	# particles
	for p in _parts:
		var k2: float = float(p[2]) / float(p[3])
		var c2: Color = p[4]
		c2.a *= clampf(k2 * 2.0, 0.0, 1.0)
		var sz: float = float(p[5]) * PX
		draw_rect(Rect2(_snap(p[0]), Vector2(sz, sz)), c2)
	# lava / plasma with a 2-frame pixel wave
	if arena.lava_level > 0.0:
		var ly := arena.lava_level
		var body := Color("e8481a") if arena.id == "volcano" else Color("ff9a10")
		var hi := Color("ffd84a")
		var frame := int(_t * 4.0) % 2
		var x := -800.0
		while x < W + 800.0:
			var col_i := int((x + 800.0) / PX)
			var wave := (1 if (col_i / 6 + frame) % 2 == 0 else 0) * PX
			var top := ly + wave
			draw_rect(Rect2(x, top, PX * 6, 1200), body)
			draw_rect(Rect2(x, top, PX * 6, PX), hi)
			if (col_i / 6 + frame) % 5 == 0:
				draw_rect(Rect2(x + PX * 2, top + PX * 3, PX * 2, PX), hi.darkened(0.1))
			x += PX * 6
