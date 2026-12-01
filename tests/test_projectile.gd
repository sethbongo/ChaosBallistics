extends TestCase
## Projectile physics: terrain collision, craters, bouncing, wind, gravity,
## determinism and specials.


func test_terrain_collision_and_crater() -> void:
	var s := flat_world()
	s.reset_shot(0)
	s._spawn(test_weapon(1.0), 0, Vector2(600, 400), Vector2.ZERO)
	run_until_done(s)
	ok(s.first_impact != null, "projectile hit the ground")
	if s.first_impact != null:
		near((s.first_impact as Vector2).y, 700.0, 6.0, "impact is at the ground surface")
	ok(s.ground_y(600) > 720.0, "explosion dug a crater (ground now at %.1f)" % s.ground_y(600))
	near(s.ground_y(300), 700.0, 0.01, "ground far away is untouched")


func test_bounce() -> void:
	var s := flat_world()
	s.reset_shot(0)
	var p := s._spawn(test_weapon(1.0, 2), 0, Vector2(560, 600), Vector2(150, 200))
	var bounced := false
	for i in 600:
		s.step()
		for ev in s.events:
			if ev["type"] == "bounce":
				bounced = true
		if s.projectiles.is_empty():
			break
	ok(bounced, "bouncing projectile bounced off the terrain")
	ok(p.bounces_left < 2, "bounce count decreased")
	ok(bool(s.shot["bounced"]), "shot is flagged as bounced (style shots)")


func _landing_x(arena: String, wind: float, angle: float, power: float) -> float:
	var s := flat_world(arena)
	s.wind = wind
	s.fighters[1].pos = Vector2(1580, 700)
	var r := s.simulate_shot(0, GameDB.get_weapon("chaos_bomb"), angle, power)
	return (r["impact"] as Vector2).x if r["impact"] != null else 99999.0


func test_wind_changes_trajectory() -> void:
	var calm := _landing_x("prison", 0.0, 45.0, 0.6)
	var tail := _landing_x("prison", 8.0, 45.0, 0.6)
	var head := _landing_x("prison", -8.0, 45.0, 0.6)
	ok(tail > calm + 20.0, "tailwind carries the shot farther (%.0f > %.0f)" % [tail, calm])
	ok(head < calm - 20.0, "headwind shortens the shot (%.0f < %.0f)" % [head, calm])


func test_more_power_goes_farther() -> void:
	ok(_landing_x("prison", 0.0, 45.0, 0.7) > _landing_x("prison", 0.0, 45.0, 0.5), "more power = more range")


func test_low_gravity_goes_farther() -> void:
	ok(_landing_x("moon", 0.0, 45.0, 0.35) > _landing_x("prison", 0.0, 45.0, 0.35) + 100.0, "moon gravity carries shots much farther")


func test_determinism() -> void:
	var results: Array = []
	for k in 2:
		var s := SimWorld.new()
		s.setup(GameDB.get_arena("volcano"), 4242, [{"char_id": "thor", "hp": 100}, {"char_id": "zeus", "hp": 100}])
		s.wind = 3.7
		s.fire(0, GameDB.get_character("thor").weapon, 52.0, 0.81)
		s.pending_ability_frame = 30
		run_until_done(s)
		s.fire(1, GameDB.get_character("zeus").weapon, 131.0, 0.77)
		run_until_done(s)
		results.append(var_to_bytes(s.snapshot()))
	ok(results[0] == results[1], "same inputs produce identical worlds (needed for online sync)")


func test_split_special() -> void:
	var s := flat_world()
	s.fire(0, GameDB.get_character("robin").weapon, 45.0, 0.6)
	s.step()
	s.step()
	ok(s.trigger_ability(), "special can be triggered in flight")
	eq(s.projectiles.size(), 3, "Three-Way Shot splits into 3 arrows")
	ok(not s.trigger_ability(), "special can only be used once per shot")
	eq(s.fighters[0].special_cooldown, 2, "special goes on cooldown")


func test_special_cooldown_recharges() -> void:
	var s := flat_world()
	s.fighters[0].special_cooldown = 2
	s.begin_turn(0)
	ok(not s.fighters[0].special_ready(), "not ready on the next turn")
	s.begin_turn(0)
	ok(s.fighters[0].special_ready(), "ready again the turn after")


func test_transmute_raises_terrain() -> void:
	var s := flat_world()
	s.reset_shot(0)
	var p := s._spawn(GameDB.get_character("circe").weapon, 0, Vector2(600, 600), Vector2(0, 50))
	p.armed = WeaponData.Special.TRANSMUTE
	run_until_done(s)
	ok(s.ground_y(600) < 690.0, "Transmutation raised a hill instead of a crater")


func test_volcano_collapse_limits_slopes() -> void:
	var s := SimWorld.new()
	s.setup(GameDB.get_arena("volcano"), 9, [{"char_id": "thor", "hp": 100}, {"char_id": "zeus", "hp": 100}])
	s.carve(Vector2(800, s.ground_y(800)), 70.0)
	var steepest := 0.0
	for i in range(150, 250):
		steepest = maxf(steepest, absf(s.heights[i + 1] - s.heights[i]))
	ok(steepest <= SimWorld.MAX_COLLAPSE_STEP + 0.5, "blasted volcano walls collapse to a safe slope (max step %.1f)" % steepest)


func test_lava_burns() -> void:
	var s := SimWorld.new()
	s.setup(GameDB.get_arena("volcano"), 9, [{"char_id": "thor", "hp": 100}, {"char_id": "zeus", "hp": 100}])
	s.fighters[0].pos.y = s.arena.lava_level + 10.0
	s.end_turn_effects()
	eq(int(s.fighters[0].hp), 100 - SimWorld.LAVA_DAMAGE, "standing in lava burns")


func test_obstacle_blocks_and_coins() -> void:
	var s := flat_world()
	var slot := ObstacleState.make("slot", Rect2(580, 610, 50, 90))
	s.obstacles.append(slot)
	s.reset_shot(0)
	s._spawn(test_weapon(0.0), 0, Vector2(450, 650), Vector2(800, 0))
	run_until_done(s)
	ok(s.fighters[1].hp == 100.0, "slot machine blocked the shot")
	ok(not slot.alive, "slot machine was destroyed")
	eq(int(s.shot["coins"]), 15, "destroying it awards bonus coins")


func test_metal_ricochet() -> void:
	var s := flat_world()
	s.obstacles.append(ObstacleState.make("metal", Rect2(600, 500, 30, 200)))
	s.reset_shot(0)
	var p := s._spawn(test_weapon(0.0), 0, Vector2(500, 600), Vector2(700, 0))
	for i in 30:
		s.step()
	ok(p.ricochets >= 1, "steel wall makes the projectile ricochet")
	ok(p.vel.x < 0.0, "it now flies back the other way")
