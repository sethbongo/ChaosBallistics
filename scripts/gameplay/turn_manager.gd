class_name TurnManager
extends RefCounted
## Turn order and match rules, independent of any scene so it can be tested.
##
##   AIMING -> FLIGHT -> RESOLVING -> (next player's AIMING)
##                               \-> FINISH_AIM -> FINISH_FLIGHT -> OVER
##
## When a fighter reaches 0 HP the match does not end immediately: the other
## fighter gets one free "FINISH THEM!" shot first.

signal turn_started(slot: int, turn_number: int)
signal phase_changed(phase: int)

enum Phase { WAITING, AIMING, FLIGHT, RESOLVING, FINISH_AIM, FINISH_FLIGHT, OVER }

var phase: int = Phase.WAITING
var current_slot: int = 0
var turn_number: int = 0
var player_count: int = 2
var finish_slot: int = -1     # who takes the finishing shot
var victim_slot: int = -1     # who is down
var winner: int = -1          # -1 = draw / none


func start(first_slot: int = 0) -> void:
	turn_number = 1
	current_slot = first_slot
	_set_phase(Phase.AIMING)
	turn_started.emit(current_slot, turn_number)


func next_turn() -> void:
	current_slot = (current_slot + 1) % player_count
	turn_number += 1
	_set_phase(Phase.AIMING)
	turn_started.emit(current_slot, turn_number)


## Jump straight to a given slot (used when the online host dictates the turn).
func force_turn(slot: int, number: int, finish: bool) -> void:
	current_slot = slot
	turn_number = number
	_set_phase(Phase.FINISH_AIM if finish else Phase.AIMING)
	turn_started.emit(current_slot, turn_number)


func on_fired() -> void:
	_set_phase(Phase.FINISH_FLIGHT if phase == Phase.FINISH_AIM else Phase.FLIGHT)


func on_settled() -> void:
	if phase == Phase.FLIGHT:
		_set_phase(Phase.RESOLVING)


func is_finish() -> bool:
	return phase == Phase.FINISH_AIM or phase == Phase.FINISH_FLIGHT


func is_aiming() -> bool:
	return phase == Phase.AIMING or phase == Phase.FINISH_AIM


func is_flying() -> bool:
	return phase == Phase.FLIGHT or phase == Phase.FINISH_FLIGHT


## Decide what happens after a shot has fully settled.
## hps: current HP of every fighter. Returns {"action": "next"|"finish"|"over", ...}
func decide_after_shot(hps: Array) -> Dictionary:
	if is_finish():
		return {"action": "over", "winner": finish_slot, "victim": victim_slot}
	var alive: Array = []
	for i in hps.size():
		if float(hps[i]) > 0.0:
			alive.append(i)
	if alive.is_empty():
		return {"action": "over", "winner": -1, "victim": -1}
	if alive.size() == 1:
		var w: int = alive[0]
		return {"action": "finish", "winner": w, "victim": (w + 1) % player_count}
	return {"action": "next"}


func begin_finish(winner_slot: int, victim: int) -> void:
	finish_slot = winner_slot
	victim_slot = victim
	current_slot = winner_slot
	turn_number += 1
	_set_phase(Phase.FINISH_AIM)
	turn_started.emit(current_slot, turn_number)


func end_match(winner_slot: int) -> void:
	winner = winner_slot
	_set_phase(Phase.OVER)


func _set_phase(p: int) -> void:
	phase = p
	phase_changed.emit(p)
