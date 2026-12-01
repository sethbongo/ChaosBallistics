class_name TerrainGen
extends RefCounted
## Builds a battlefield from an arena + seed. The same seed always gives the
## same map on every device (needed for online play and fair campaign retries).
##
## The terrain is a heightmap: heights[i] is the y of the ground surface at
## x = i * COL_W. A heightmap is cheap to draw, cheap to collide with and tiny
## to send over the network, and craters are easy to carve into it.

const WORLD_W := 1600.0
const WORLD_H := 900.0
const COL_W := 4.0
const BEDROCK := 880.0
const COLS := int(WORLD_W / COL_W) + 1


static func generate(arena: ArenaData, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := PackedFloat32Array()
	h.resize(COLS)
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var steps: Array[float] = []
	for i in 12:
		steps.append(rng.randf())
	for i in COLS:
		var x := i * COL_W
		var y := 620.0
		match arena.terrain_style:
			"hills":
				y = 610 + 70 * sin(x * 0.005 + p1) + 35 * sin(x * 0.011 + p2) + 12 * sin(x * 0.03 + p3)
			"dunes":
				y = 600 + 85 * sin(x * 0.0042 + p1) + 28 * sin(x * 0.012 + p2) + 6 * sin(x * 0.05 + p3)
			"volcano":
				y = 650 - 300 * _gauss(x, 800, 150) + 220 * _gauss(x, 470, 45) + 220 * _gauss(x, 1130, 45)
				y += 40 * _gauss(x, 800, 30) + 10 * sin(x * 0.02 + p1)   # crater dip at the summit
			"flat":
				y = 650 + 10 * sin(x * 0.006 + p1) + 4 * sin(x * 0.03 + p2)
			"craters":
				y = 620 + 35 * sin(x * 0.004 + p1) + 10 * sin(x * 0.02 + p2)
				for k in 4:
					var cx := 300.0 + k * 330.0 + steps[k] * 80.0
					y += 55 * _gauss(x, cx, 45)
			"cliffs":
				var seg := int(x / 200.0)
				var level := 540.0 + steps[seg % 12] * 160.0
				var nxt := 540.0 + steps[(seg + 1) % 12] * 160.0
				var t := clampf((fmod(x, 200.0) - 170.0) / 30.0, 0.0, 1.0)
				y = lerpf(level, nxt, t * t * (3.0 - 2.0 * t)) + 5 * sin(x * 0.05 + p1)
			"islands":
				y = 570 + 15 * sin(x * 0.01 + p1)
				var gap := _smooth_band(x, 560.0, 1040.0, 60.0)
				y = lerpf(y, 875.0, gap)
			"seabed":
				y = 640 + 45 * sin(x * 0.0045 + p1) + 20 * sin(x * 0.017 + p2) + 8 * sin(x * 0.06 + p3)
			"ruins":
				var seg2 := int(x / 160.0)
				y = 600 + (steps[seg2 % 12] - 0.5) * 120.0 + 4 * sin(x * 0.08 + p1)
			"city":
				var seg3 := int(x / 120.0)
				y = 650 + (steps[seg3 % 12] - 0.5) * 50.0
		h[i] = clampf(y, 260.0, BEDROCK)
	if arena.terrain_style in ["ruins", "city", "cliffs"]:
		h = smooth(h, 2)
	# Spawn points: left and right thirds, flattened so fighters stand nicely.
	var spawns := [140.0 + rng.randf() * 140.0, WORLD_W - 140.0 - rng.randf() * 140.0]
	if arena.terrain_style == "islands":
		spawns = [180.0 + rng.randf() * 160.0, WORLD_W - 180.0 - rng.randf() * 160.0]
	for sx in spawns:
		_flatten(h, sx, 28.0)
	var obstacles := _obstacles(arena, h, rng)
	var heat: Array = []
	if arena.heat_zones:
		heat = [[650.0, 740.0], [860.0, 950.0]]
	var currents: Array = []
	if arena.currents:
		currents = [[230.0, 330.0, 650.0], [400.0, 480.0, -650.0]]
	return {"heights": h, "spawns": spawns, "obstacles": obstacles, "heat": heat, "currents": currents}


static func _gauss(x: float, c: float, s: float) -> float:
	var d := (x - c) / s
	return exp(-0.5 * d * d)


static func _smooth_band(x: float, a: float, b: float, soft: float) -> float:
	var l := clampf((x - a) / soft, 0.0, 1.0)
	var r := clampf((b - x) / soft, 0.0, 1.0)
	return minf(l, r)


static func smooth(h: PackedFloat32Array, passes: int) -> PackedFloat32Array:
	var out := h.duplicate()
	for p in passes:
		var src := out.duplicate()
		for i in range(1, src.size() - 1):
			out[i] = (src[i - 1] + src[i] * 2.0 + src[i + 1]) * 0.25
	return out


static func _flatten(h: PackedFloat32Array, x: float, half: float) -> void:
	var a := clampi(int((x - half) / COL_W), 0, h.size() - 1)
	var b := clampi(int((x + half) / COL_W), 0, h.size() - 1)
	var avg := 0.0
	for i in range(a, b + 1):
		avg += h[i]
	avg /= float(b - a + 1)
	for i in range(a, b + 1):
		h[i] = avg


static func ground_at(h: PackedFloat32Array, x: float) -> float:
	var fx := clampf(x / COL_W, 0.0, float(h.size() - 1))
	var i := int(fx)
	var j := mini(i + 1, h.size() - 1)
	return lerpf(h[i], h[j], fx - float(i))


## Highest ground (smallest y) under a horizontal span, used to sit objects on the ground.
static func top_over(h: PackedFloat32Array, x0: float, x1: float) -> float:
	var best := BEDROCK
	var x := x0
	while x <= x1:
		best = minf(best, ground_at(h, x))
		x += COL_W
	return best


static func _obstacles(arena: ArenaData, h: PackedFloat32Array, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	match arena.obstacle_set:
		"school":
			var defs := [["desk", 520.0, 72.0, 44.0], ["locker", 690.0, 46.0, 116.0],
				["locker", 910.0, 46.0, 116.0], ["desk", 1080.0, 72.0, 44.0]]
			for d in defs:
				out.append(_on_ground(d[0], float(d[1]) + rng.randf_range(-30, 30), d[2], d[3], h))
		"prison":
			out.append(_on_ground("metal", 640.0 + rng.randf_range(-20, 20), 30.0, 180.0, h))
			out.append(_on_ground("metal", 960.0 + rng.randf_range(-20, 20), 30.0, 180.0, h))
			out.append(ObstacleState.make("metal", Rect2(720, 260, 160, 22)))
			out.back().floating = true
		"vegas":
			for x in [480.0, 690.0, 910.0, 1120.0]:
				out.append(_on_ground("slot", x + rng.randf_range(-25, 25), 58.0, 86.0, h))
		"sun":
			out.append(ObstacleState.make("platform", Rect2(610, 600, 120, 24)))
			out.append(ObstacleState.make("platform", Rect2(870, 600, 120, 24)))
			out.append(ObstacleState.make("platform", Rect2(740, 440, 120, 24)))
	return out


static func _on_ground(kind: String, cx: float, w: float, hh: float, h: PackedFloat32Array) -> ObstacleState:
	var top := top_over(h, cx - w * 0.5, cx + w * 0.5)
	return ObstacleState.make(kind, Rect2(cx - w * 0.5, top - hh + 4.0, w, hh))
