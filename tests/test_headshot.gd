extends TestCase
## Headshot detection uses the real hitbox geometry, not random rolls.


func test_hit_zone_geometry() -> void:
	var feet := Vector2(500, 700)
	eq(DamageCalc.hit_zone(feet, feet + Vector2(0, -78), 4.0), "head", "center of head")
	eq(DamageCalc.hit_zone(feet, feet + Vector2(0, -45), 4.0), "body", "center of body")
	eq(DamageCalc.hit_zone(feet, feet + Vector2(0, -10), 4.0), "legs", "legs")
	eq(DamageCalc.hit_zone(feet, feet + Vector2(60, -45), 4.0), "", "beside the fighter misses")
	eq(DamageCalc.hit_zone(feet, feet + Vector2(0, -100), 4.0), "", "above the head misses")
	eq(DamageCalc.hit_zone(feet, feet + Vector2(0, -98), 6.0), "head", "projectile radius grazes the head")


func _shoot_at(height: float) -> SimWorld:
	var s := flat_world()
	s.reset_shot(0)
	s._spawn(test_weapon(0.0), 0, Vector2(650, 700 - height), Vector2(900, 0))
	run_until_done(s)
	return s


func test_projectile_headshot() -> void:
	var s := _shoot_at(78.0)
	ok(bool(s.shot["headshot"]), "flying into the head is a headshot")
	eq(s.shot["direct_zone"], "head", "direct zone = head")
	eq(int(s.fighters[1].hp), 100 - 60, "headshot dealt double damage (30 x 2)")


func test_projectile_body_and_legs() -> void:
	var b := _shoot_at(45.0)
	eq(b.shot["direct_zone"], "body", "body shot detected")
	ok(not bool(b.shot["headshot"]), "body shot is not a headshot")
	eq(int(b.fighters[1].hp), 70, "body shot dealt base damage")
	var l := _shoot_at(10.0)
	eq(l.shot["direct_zone"], "legs", "leg shot detected")
	eq(int(l.fighters[1].hp), 79, "leg shot dealt 70% damage")


func test_headshot_event_emitted() -> void:
	var s := _shoot_at(78.0)
	var found := false
	for ev in s.events:
		if ev["type"] == "hit" and ev["zone"] == "head":
			found = true
	ok(found, "a 'hit' event with zone 'head' is emitted for the HUD")
