class_name AIBrain
extends RefCounted
## Computer opponent. It does not cheat with formulas: it tries real shots in
## an invisible copy of the simulation (wind, gravity, terrain and all), picks
## the best one, then adds aiming error that depends on its difficulty.

## [max angle error (deg), max power error (fraction)] per difficulty level.
const ERRORS := [[8.0, 0.11], [4.5, 0.065], [2.2, 0.035], [0.9, 0.015]]
const SPECIAL_CHANCE := [0.3, 0.5, 0.7, 0.85]

## Specials the AI knows how to use without re-planning the trajectory, and
## the flight frame at which it triggers them.
const SAFE_SPECIALS := {
	WeaponData.Special.SPLIT3: 28, WeaponData.Special.SPLIT3_BOUNCE: 28,
	WeaponData.Special.MIRROR: 24, WeaponData.Special.BUBBLES: 30,
	WeaponData.Special.RAGE: 10, WeaponData.Special.TIDAL_PULL: 10,
	WeaponData.Special.STICKY: 10, WeaponData.Special.HOMING: 30,
	WeaponData.Special.CHAIN_LIGHTNING: -1, WeaponData.Special.SHOCKWAVE: -1,
}


## Returns {"weapon": index, "angle": deg, "power": 0..1, "ability_frame": int}.
## Pass a SceneTree to spread the work over several frames (keeps 60 fps on phones).
static func plan(sim: SimWorld, slot: int, loadout: Array, level: int, rng: RandomNumberGenerator, tree: SceneTree = null) -> Dictionary:
	level = clampi(level, 0, 3)
	var me := sim.fighters[slot]
	var target := sim.fighters[(slot + 1) % sim.fighters.size()]
	var dir := 1.0 if target.pos.x >= me.pos.x else -1.0

	# Pick a weapon: mostly the signature weapon, sometimes a shared one.
	var widx := 0
	var roll := rng.randf()
	if roll > 0.72 and loadout.size() > 1:
		widx = 1 + rng.randi() % (loadout.size() - 1)
	var weapon: WeaponData = loadout[widx]

	var best := {"score": INF, "angle": 45.0, "power": 0.7}
	var angles: Array[float] = [22.0, 32.0, 40.0, 48.0, 56.0, 64.0, 72.0]
	if level == 0:
		angles = [35.0, 45.0, 55.0, 65.0]
	var sims := 0
	for base_angle in angles:
		var angle := base_angle if dir > 0.0 else 180.0 - base_angle
		var lo := 0.12
		var hi := 1.0
		for it in 8:
			var pw := (lo + hi) * 0.5
			var r := sim.simulate_shot(slot, weapon, angle, pw)
			sims += 1
			var score := _score(r, target, slot)
			if score < best["score"]:
				best = {"score": score, "angle": angle, "power": pw}
			var imp = r["impact"]
			if imp == null:
				hi = pw          # flew off the map: too much power
			elif (imp.x - target.pos.x) * dir > 0.0:
				hi = pw          # overshot
			else:
				lo = pw          # short
			if tree != null and sims % 6 == 0:
				await tree.process_frame
		if best["score"] < 8.0:
			break

	# Human-like error.
	var err: Array = ERRORS[level]
	var angle_out: float = best["angle"] + rng.randf_range(-err[0], err[0])
	var power_out: float = clampf(best["power"] + rng.randf_range(-err[1], err[1]), 0.08, 1.0)

	var ability_frame := -1
	if weapon.has_special() and me.special_ready() and SAFE_SPECIALS.has(weapon.special_effect) \
			and rng.randf() < SPECIAL_CHANCE[level]:
		ability_frame = int(SAFE_SPECIALS[weapon.special_effect])
		if ability_frame < 0:
			ability_frame = _closest_approach_frame(sim, slot, weapon, angle_out, power_out, target)
	return {"weapon": widx, "angle": angle_out, "power": power_out, "ability_frame": ability_frame}


static func _score(r: Dictionary, target: FighterState, slot: int) -> float:
	var imp = r["impact"]
	var dmg: Dictionary = r["damage"]
	var score := 9999.0
	if imp != null:
		score = (imp as Vector2).distance_to(target.center())
	score -= float(dmg.get(target.slot, 0.0)) * 3.0
	score += float(dmg.get(slot, 0.0)) * 4.0   # avoid hurting itself
	return score


## Flight frame where the projectile passes closest to the target (for
## lightning / shockwave specials).
static func _closest_approach_frame(sim: SimWorld, slot: int, weapon: WeaponData, angle: float, power: float, target: FighterState) -> int:
	var s := sim.clone_preview()
	s.fire(slot, weapon, angle, power)
	var best_f := 30
	var best_d := INF
	var guard := 0
	while not s.projectiles.is_empty() and guard < 600:
		s.step()
		guard += 1
		if s.projectiles.is_empty():
			break
		var d := s.projectiles[0].pos.distance_to(target.center())
		if d < best_d:
			best_d = d
			best_f = s.frame
	return maxi(best_f - 4, 2)
