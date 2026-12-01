extends TestCase
## Multiplayer state synchronization: what one phone sends, the other can
## rebuild exactly. (The live two-instance match test is in docs/TESTING.md.)


func _world(seed_value: int) -> SimWorld:
	var s := SimWorld.new()
	s.setup(GameDB.get_arena("desert"), seed_value, [{"char_id": "zeus", "hp": 100}, {"char_id": "hercules", "hp": 100}])
	return s


func test_snapshot_roundtrip() -> void:
	var host := _world(77)
	host.wind = -4.2
	host.fire(0, GameDB.get_character("zeus").weapon, 48.0, 0.83)
	run_until_done(host)
	host.fighters[1].stuck_turns = 1
	host.fighters[0].special_cooldown = 2
	# Encode exactly like an RPC would, then decode on the "other phone".
	var bytes := var_to_bytes(host.snapshot())
	var client := _world(77)
	client.apply_snapshot(bytes_to_var(bytes))
	eq(var_to_bytes(client.snapshot()), bytes, "client world matches host after applying the snapshot")
	eq(client.fighters[1].hp, host.fighters[1].hp, "HP synced")
	eq(client.fighters[0].pos, host.fighters[0].pos, "positions synced")
	eq(client.fighters[1].stuck_turns, 1, "status effects synced")
	near(client.wind, -4.2, 0.001, "wind synced")
	ok(client.heights == host.heights, "terrain (craters) synced")


func test_same_seed_same_map() -> void:
	ok(_world(5).heights == _world(5).heights, "both phones build the same map from the shared seed")
	ok(_world(5).heights != _world(6).heights, "different seeds give different maps")


func test_lockstep_shot_with_ability() -> void:
	# Both phones receive {weapon, angle, power} + ability frame and simulate.
	var a := _world(11)
	var b := _world(11)
	for s in [a, b]:
		s.wind = 2.5
		s.fire(1, GameDB.get_character("hercules").weapon, 133.0, 0.72)
		s.pending_ability_frame = 25
		run_until_done(s)
	ok(var_to_bytes(a.snapshot()) == var_to_bytes(b.snapshot()), "identical inputs -> identical results on both phones")


func test_shot_message_is_small() -> void:
	var msg := {"turn": 12, "w": 0, "a": 47.5, "p": 0.81, "x": 233.0}
	ok(var_to_bytes(msg).size() < 200, "a shot message is tiny (%d bytes)" % var_to_bytes(msg).size())
	var snap := var_to_bytes(_world(3).snapshot()).size()
	ok(snap < 4000, "a full snapshot stays small (%d bytes, sent once per turn)" % snap)


func test_invalid_ip_is_handled() -> void:
	var got: Array = []
	var cb := func(m: String) -> void: got.append(m)
	Net.net_error.connect(cb)
	var r := Net.join_room("not-an-ip", "Tester")
	Net.net_error.disconnect(cb)
	ok(not r, "invalid IP refused")
	ok(got.size() == 1, "a clear error message is emitted instead of crashing")
	ok(not Net.is_active(), "no connection left open")


func test_network_status_is_safe() -> void:
	var has := Net.has_network()
	ok(has == true or has == false, "network check never crashes (offline mode badge)")
