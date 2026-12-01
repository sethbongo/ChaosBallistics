class_name DamageCalc
extends RefCounted
## Pure damage / hitbox math. Kept separate (and static) so it can be unit
## tested without running a battle.
##
## Fighter hitboxes are measured from the fighter's feet position (x, y), in
## world units (the pixel-art sprites use 1 px = 2.5 units):
##
##        ( head )      circle, center (0, -80), radius 14   (sprite head ~32 px up)
##       [  body  ]     rect x -15..15, y -66..-40           (torso 16..26 px)
##        [ legs ]      rect x -11..11, y -40..0             (legs 0..16 px)
##
## The sprite is drawn inside these shapes, so a hit on the drawn head really
## is a headshot.

const ZONE_NONE := ""
const ZONE_HEAD := "head"
const ZONE_BODY := "body"
const ZONE_LEGS := "legs"

const HEAD_CENTER := Vector2(0, -80)
const HEAD_RADIUS := 14.0
const BODY_RECT := Rect2(-15, -66, 30, 26)
const LEGS_RECT := Rect2(-11, -40, 22, 40)
const CENTER_OFFSET := Vector2(0, -45)   # middle of the fighter, used for splash
const BODY_RADIUS := 22.0                 # rough fighter "size" for splash distance

const HEADSHOT_MULT := 2.0
const BODY_MULT := 1.0
const LEGS_MULT := 0.7
const SPLASH_FACTOR := 0.6
const SELF_DAMAGE_FACTOR := 0.5


static func zone_multiplier(zone: String) -> float:
	match zone:
		ZONE_HEAD: return HEADSHOT_MULT
		ZONE_BODY: return BODY_MULT
		ZONE_LEGS: return LEGS_MULT
	return 0.0


## Which body part (if any) a projectile circle at `point` overlaps.
## Head is checked first so a projectile touching head and body counts as a headshot.
static func hit_zone(feet: Vector2, point: Vector2, radius: float) -> String:
	var local := point - feet
	if local.distance_to(HEAD_CENTER) <= HEAD_RADIUS + radius:
		return ZONE_HEAD
	if _circle_rect(local, radius, BODY_RECT):
		return ZONE_BODY
	if _circle_rect(local, radius, LEGS_RECT):
		return ZONE_LEGS
	return ZONE_NONE


static func _circle_rect(c: Vector2, r: float, rect: Rect2) -> bool:
	var closest := Vector2(clampf(c.x, rect.position.x, rect.end.x), clampf(c.y, rect.position.y, rect.end.y))
	return c.distance_squared_to(closest) <= r * r


## Damage for a direct hit on a body zone.
static func direct_damage(base: float, zone: String) -> int:
	return int(round(base * zone_multiplier(zone)))


## Splash damage from an explosion `dist` px from the fighter's center.
static func splash_damage(base: float, dist: float, radius: float, is_self: bool) -> int:
	var edge := maxf(0.0, dist - BODY_RADIUS)
	if radius <= 0.0 or edge >= radius:
		return 0
	var falloff := 1.0 - edge / radius
	var dmg := base * SPLASH_FACTOR * falloff
	if is_self:
		dmg *= SELF_DAMAGE_FACTOR
	return int(round(dmg))


## Knockback velocity applied to a fighter. Points away from the blast and
## always a little upward so fighters "pop" into the air.
static func knockback(blast: Vector2, fighter_center: Vector2, force: float, radius: float) -> Vector2:
	var reach := radius * 1.5 + BODY_RADIUS
	var d := blast.distance_to(fighter_center)
	if d >= reach or force <= 0.0:
		return Vector2.ZERO
	var dir := (fighter_center - blast)
	if dir.length() < 0.01:
		dir = Vector2(0, -1)
	dir = dir.normalized()
	dir.y = minf(dir.y, -0.45)          # always pop upward
	dir = dir.normalized()
	var falloff := clampf(1.0 - d / reach, 0.25, 1.0)
	return dir * force * falloff


## Campaign star rating from the player's remaining health.
static func stars_for_hp(hp_ratio: float) -> int:
	if hp_ratio >= 0.7:
		return 3
	if hp_ratio >= 0.35:
		return 2
	return 1
