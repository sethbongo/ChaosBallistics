extends TestCase
## Turn switching and match-ending rules (including FINISH THEM).


func test_turn_order() -> void:
	var tm := TurnManager.new()
	var seen: Array = []
	tm.turn_started.connect(func(slot: int, _n: int) -> void: seen.append(slot))
	tm.start(0)
	eq(tm.current_slot, 0, "player 1 starts")
	ok(tm.is_aiming(), "first phase is aiming")
	tm.on_fired()
	ok(tm.is_flying(), "after firing the shot is in flight")
	tm.on_settled()
	eq(tm.phase, TurnManager.Phase.RESOLVING, "then resolving")
	tm.next_turn()
	eq(tm.current_slot, 1, "player 2's turn next")
	tm.next_turn()
	eq(tm.current_slot, 0, "and back to player 1")
	eq(seen, [0, 1, 0], "turn_started signal fired for every turn")
	eq(tm.turn_number, 3, "turn counter")


func test_decide_next() -> void:
	var tm := TurnManager.new()
	tm.start(0)
	eq(tm.decide_after_shot([80.0, 40.0])["action"], "next", "both alive = next turn")


func test_finish_phase() -> void:
	var tm := TurnManager.new()
	tm.start(0)
	var d := tm.decide_after_shot([60.0, 0.0])
	eq(d["action"], "finish", "enemy at 0 HP = FINISH THEM phase, not instant end")
	eq(int(d["winner"]), 0, "winner takes the finishing shot")
	tm.begin_finish(int(d["winner"]), int(d["victim"]))
	ok(tm.is_finish(), "finish phase active")
	eq(tm.current_slot, 0, "winner shoots")
	tm.on_fired()
	eq(tm.decide_after_shot([60.0, 0.0])["action"], "over", "after the free shot the match ends")


func test_double_ko() -> void:
	var tm := TurnManager.new()
	tm.start(0)
	var d := tm.decide_after_shot([0.0, 0.0])
	eq(d["action"], "over", "both down = match over")
	eq(int(d["winner"]), -1, "draw")


func test_force_turn_online() -> void:
	var tm := TurnManager.new()
	tm.force_turn(1, 7, false)
	eq(tm.current_slot, 1, "host can set whose turn it is")
	eq(tm.turn_number, 7, "and the turn number")
	tm.force_turn(0, 8, true)
	ok(tm.is_finish(), "host can start the finish phase")
