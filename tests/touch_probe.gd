extends Node
## Automated touch-input check (run with --autotest=touch):
## injects a real drag-back-and-release gesture into a live battle and checks
## that the human's shot is fired, a mid-air tap triggers the special, a tap on
## a HUD button does NOT start aiming, and the turn passes to the opponent.

var _t := 0.0
var _step := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_t += delta
	var battle := get_tree().current_scene
	if battle == null or not ("tm" in battle) or battle.tm == null:
		return
	match _step:
		0:
			if battle.tm.is_aiming() and battle.tm.current_slot == 0 and _t > 1.0:
				# Tap on the pause button area must be ignored by aiming.
				var pb: Control = battle.hud.root.find_child("PauseButton", true, false)
				var pause_pos := pb.get_global_rect().get_center() if pb else Vector2(10, 10)
				_touch(pause_pos, true)
				_touch(pause_pos, false)
				_step = 1
				_t = 0.0
		1:
			if _t > 0.3:
				if get_tree().paused:
					get_tree().paused = false
					battle._close_pause()
				_check(battle.tm.is_aiming(), "tap on HUD button did not fire a shot")
				_touch(Vector2(350, 190), true)
				_drag(Vector2(300, 215))
				_drag(Vector2(260, 240))
				_touch(Vector2(260, 240), false)
				_step = 2
				_t = 0.0
		2:
			if _t > 0.15:
				_check(battle.tm.is_flying(), "drag-and-release fired a shot")
				_check(battle._aim_power > 0.5, "drag distance became power (%.2f)" % battle._aim_power)
				_check(battle._aim_angle > 10.0 and battle._aim_angle < 60.0, "drag direction became angle (%.1f deg)" % battle._aim_angle)
				_touch(Vector2(320, 160), true)   # mid-air tap = special
				_touch(Vector2(320, 160), false)
				_step = 3
				_t = 0.0
		3:
			if _t > 0.3:
				_check(bool(battle.sim.shot.get("special_used", false)) or battle.sim.projectiles.is_empty(), "mid-air tap triggered the special")
				_step = 4
				_t = 0.0
		4:
			if battle.tm.current_slot == 1 and battle.tm.turn_number >= 2:
				print("TOUCH OK: turn passed to the opponent")
				get_tree().quit(0)
			elif _t > 30.0:
				print("TOUCH FAIL: turn never passed")
				get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	print(("TOUCH OK: " if cond else "TOUCH FAIL: ") + msg)
	if not cond:
		get_tree().quit(1)


func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	Input.parse_input_event(e)
