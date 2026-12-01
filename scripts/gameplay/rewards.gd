class_name Rewards
extends RefCounted
## Chaos Coin rules. Pure functions so they are easy to test and balance.

const WIN := 50
const LOSS := 10
const HEADSHOT := 10
const SPECIAL_HIT := 5
const FATALITY := 40
const BRUTALITY := 25
const STYLE := 20

const FINISH_FATALITY := "FATALITY"
const FINISH_BRUTALITY := "BRUTALITY"
const FINISH_STYLE := "STYLE SHOT"


## Classify the finishing shot from the shot statistics of SimWorld.
static func finish_type(shot: Dictionary, victim_slot: int) -> String:
	var hit_slots: Array = shot.get("hit_slots", [])
	if not hit_slots.has(victim_slot):
		return ""
	var zone: String = shot.get("direct_zone", "")
	if zone == DamageCalc.ZONE_HEAD:
		return FINISH_FATALITY
	if zone != "":
		return FINISH_BRUTALITY
	if bool(shot.get("bounced", false)) or bool(shot.get("special_used", false)):
		return FINISH_STYLE
	return ""


static func finish_coins(kind: String) -> int:
	match kind:
		FINISH_FATALITY: return FATALITY
		FINISH_BRUTALITY: return BRUTALITY
		FINISH_STYLE: return STYLE
	return 0


## summary keys: won, headshots, special_hits, finish, level_reward, first_clear, object_coins
## Returns {"lines": [[label, coins], ...], "total": int}
static func match_coins(summary: Dictionary) -> Dictionary:
	var lines: Array = []
	var won := bool(summary.get("won", false))
	lines.append(["Victory" if won else "Good effort", WIN if won else LOSS])
	var hs := int(summary.get("headshots", 0))
	if hs > 0:
		lines.append(["Headshots x%d" % hs, hs * HEADSHOT])
	var sp := int(summary.get("special_hits", 0))
	if sp > 0:
		lines.append(["Special hits x%d" % sp, sp * SPECIAL_HIT])
	var fin: String = summary.get("finish", "")
	if won and fin != "":
		lines.append([fin.capitalize() if fin != FINISH_STYLE else "Style shot", finish_coins(fin)])
	var oc := int(summary.get("object_coins", 0))
	if oc > 0:
		lines.append(["Jackpot objects", oc])
	var lr := int(summary.get("level_reward", 0))
	if won and lr > 0:
		if bool(summary.get("first_clear", false)):
			lines.append(["Level clear (first time)", lr])
		else:
			lines.append(["Level replay", lr / 4])
	var total := 0
	for l in lines:
		total += int(l[1])
	return {"lines": lines, "total": total}
