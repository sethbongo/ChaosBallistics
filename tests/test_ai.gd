extends TestCase
## The computer opponent finds real shots through the simulation.


func test_ai_plan_is_valid() -> void:
	var s := flat_world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var plan: Dictionary = await AIBrain.plan(s, 0, GameDB.loadout_for("rascal"), 1, rng)
	ok(float(plan["power"]) >= 0.0 and float(plan["power"]) <= 1.0, "power in range")
	ok(float(plan["angle"]) > 0.0 and float(plan["angle"]) < 90.0, "aims toward the enemy on the right")
	ok(int(plan["weapon"]) >= 0 and int(plan["weapon"]) < 4, "valid weapon index")


func test_brutal_ai_is_accurate() -> void:
	var hits := 0
	for k in 4:
		var s := flat_world()
		s.fighters[1].pos = Vector2(1100, 700)
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + k
		var plan: Dictionary = await AIBrain.plan(s, 0, [GameDB.get_weapon("chaos_bomb")], 3, rng)
		var r := s.simulate_shot(0, GameDB.get_weapon("chaos_bomb"), plan["angle"], plan["power"])
		if float(r["damage"][1]) > 0.0:
			hits += 1
	ok(hits >= 3, "brutal AI damages the target in most attempts (%d/4)" % hits)
