extends TestCase
## Damage calculation, splash falloff, self damage, knockback and star rating.


func test_zone_multipliers() -> void:
	eq(DamageCalc.direct_damage(30.0, DamageCalc.ZONE_BODY), 30, "body hit = base damage")
	eq(DamageCalc.direct_damage(30.0, DamageCalc.ZONE_HEAD), 60, "headshot = double damage")
	eq(DamageCalc.direct_damage(30.0, DamageCalc.ZONE_LEGS), 21, "legs = 70% damage")
	eq(DamageCalc.direct_damage(30.0, DamageCalc.ZONE_NONE), 0, "no zone = no damage")
	ok(DamageCalc.zone_multiplier("head") > DamageCalc.zone_multiplier("body"), "head worth more than body")


func test_splash_falloff() -> void:
	var close := DamageCalc.splash_damage(30.0, 0.0, 50.0, false)
	var mid := DamageCalc.splash_damage(30.0, 45.0, 50.0, false)
	var far := DamageCalc.splash_damage(30.0, 200.0, 50.0, false)
	eq(close, 18, "splash at center = 60% of base")
	ok(mid < close and mid > 0, "splash falls off with distance")
	eq(far, 0, "no splash outside the blast radius")


func test_self_damage_halved() -> void:
	var other := DamageCalc.splash_damage(40.0, 10.0, 60.0, false)
	var me := DamageCalc.splash_damage(40.0, 10.0, 60.0, true)
	near(float(me), float(other) * 0.5, 1.0, "self splash is half")


func test_knockback_direction() -> void:
	var right := DamageCalc.knockback(Vector2(100, 500), Vector2(140, 480), 300.0, 50.0)
	ok(right.x > 0.0, "blast on the left pushes right")
	ok(right.y < 0.0, "knockback always pops upward")
	var left := DamageCalc.knockback(Vector2(200, 500), Vector2(160, 480), 300.0, 50.0)
	ok(left.x < 0.0, "blast on the right pushes left")
	eq(DamageCalc.knockback(Vector2(0, 0), Vector2(900, 0), 300.0, 50.0), Vector2.ZERO, "no knockback when far away")
	var strong := DamageCalc.knockback(Vector2(100, 500), Vector2(140, 480), 600.0, 50.0)
	ok(strong.length() > right.length(), "heavier weapons push harder")


func test_knockback_moves_fighter() -> void:
	var s := flat_world()
	var before := s.fighters[1].pos
	var w := test_weapon()
	w.knockback = 450.0
	s.reset_shot(0)
	s._spawn(w, 0, Vector2(760, 690), Vector2(0, 100))   # lands just left of fighter 1
	run_until_done(s)
	ok(s.fighters[1].pos.x > before.x + 5.0, "explosion on the left knocked the enemy to the right (moved %.1f px)" % (s.fighters[1].pos.x - before.x))
	ok(not s.fighters[1].airborne, "fighter lands again after knockback")


func test_stars() -> void:
	eq(DamageCalc.stars_for_hp(1.0), 3, "full HP = 3 stars")
	eq(DamageCalc.stars_for_hp(0.5), 2, "half HP = 2 stars")
	eq(DamageCalc.stars_for_hp(0.1), 1, "low HP = 1 star")
