class_name TestCase
extends RefCounted
## Tiny test base class. Every method whose name starts with "test_" is run by
## tests/test_runner.gd. Use ok() / eq() / near() to check results.

var runner: Node
var current := ""


func ok(cond: bool, msg: String) -> void:
	runner.record(cond, "%s :: %s" % [current, msg])


func eq(a: Variant, b: Variant, msg: String) -> void:
	runner.record(a == b, "%s :: %s (got %s, expected %s)" % [current, msg, str(a), str(b)])


func near(a: float, b: float, tol: float, msg: String) -> void:
	runner.record(absf(a - b) <= tol, "%s :: %s (got %.3f, expected %.3f +/- %.3f)" % [current, msg, a, b, tol])


## A small flat test world: ground at y = 700, two fighters 400 px apart.
static func flat_world(arena_id: String = "prison") -> SimWorld:
	var s := SimWorld.new()
	var a: ArenaData = GameDB.get_arena(arena_id).duplicate()
	a.obstacle_set = "none"
	s.setup(a, 1, [{"char_id": "rascal", "hp": 100}, {"char_id": "thor", "hp": 100}])
	for i in s.heights.size():
		s.heights[i] = 700.0
	s.obstacles.clear()
	s.fighters[0].pos = Vector2(400, 700)
	s.fighters[1].pos = Vector2(800, 700)
	s.wind = 0.0
	s.events.clear()
	return s


static func test_weapon(gravity_mod: float = 0.0, bounces: int = 0) -> WeaponData:
	var w := WeaponData.new()
	w.id = "test"
	w.damage = 30.0
	w.explosion_radius = 40.0
	w.knockback = 200.0
	w.speed = 900.0
	w.gravity_modifier = gravity_mod
	w.wind_factor = 1.0
	w.bounce_count = bounces
	w.size = 6.0
	return w


static func run_until_done(s: SimWorld, max_frames: int = 1200) -> int:
	var n := 0
	while not s.is_settled() and n < max_frames:
		s.step()
		n += 1
	return n
