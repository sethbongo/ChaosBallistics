extends Node
## Net (autoload): online multiplayer for two phones on the same Wi-Fi or hotspot.
##
## Architecture (host/client, no dedicated server):
##  * One phone taps CREATE ROOM and becomes the host (ENet server, port 7777).
##  * The host announces the room on the LAN with a small UDP broadcast every
##    second (port 7778) so the other phone can see it in a list. Typing the
##    host's IP manually also works (some networks block broadcasts).
##  * The guest joins; both pick fighters and tap READY; the host picks the
##    arena and starts the match.
##  * During the match only small *events* are sent (turn start, shot inputs,
##    ability tap frame, walking position, match result). Both phones simulate
##    the projectile themselves (SimWorld is deterministic). After each shot the
##    host sends an authoritative snapshot (HP, positions, terrain heights) so
##    both screens always agree, and the host alone decides who won.
##  * If either side disconnects, the other gets a clear message and returns
##    to the menu - no crash, no frozen screen.

signal lobby_changed(lobby: Dictionary)
signal connected_to_host
signal net_error(message: String)
signal rooms_updated(rooms: Array)
signal turn_begin_received(data: Dictionary)
signal shot_received(data: Dictionary)
signal ability_received(turn: int, frame: int)
signal move_received(slot: int, x: float, facing: int)
signal match_over_received(data: Dictionary)
signal peer_left(message: String)

const PORT := 7777
const DISCOVERY_PORT := 7778
const GAME_ID := "chaos_ballistics"
const PROTOCOL := 1
const CONNECT_TIMEOUT := 6.0
const BATTLE_SCENE := "res://scenes/gameplay/battle.tscn"
const LOBBY_SCENE := "res://scenes/multiplayer/lobby.tscn"

## {"arena": id, "players": {peer_id: {name, char, ready, slot}}}
var lobby: Dictionary = {"arena": "school", "players": {}}
var my_slot: int = -1
var in_match: bool = false
var room_name: String = ""

var _peer: ENetMultiplayerPeer
var _connect_timer: float = -1.0
var _pending_name: String = ""
var _pending_char: String = ""
var _disc_out: PacketPeerUDP
var _disc_in: PacketPeerUDP
var _broadcast_t: float = 0.0
var _rooms: Dictionary = {}   # ip -> {name, t}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void:
		_fail("Could not connect to the host. Check the IP and that both phones are on the same Wi-Fi."))
	multiplayer.server_disconnected.connect(_on_server_gone)


# ------------------------------------------------------------------ status

## True if the device has a local network address (Wi-Fi / hotspot / LAN).
func has_network() -> bool:
	return my_ip() != ""


func my_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if not _is_ipv4(a) or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("192.168."):
			return a
		if best == "" or a.begins_with("10.") or a.begins_with("172."):
			best = a
	return best


func _is_ipv4(a: String) -> bool:
	return a.count(".") == 3 and a.is_valid_ip_address()


func is_active() -> bool:
	return _peer != null and multiplayer.multiplayer_peer == _peer \
		and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_host() -> bool:
	return is_active() and multiplayer.is_server()


func player_count() -> int:
	return (lobby.get("players", {}) as Dictionary).size()


# ------------------------------------------------------------------ rooms

func host_room(player_name: String) -> bool:
	leave()
	if not has_network():
		net_error.emit("No network connection. Connect to Wi-Fi or a phone hotspot to play online.")
		return false
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(PORT, 1)
	if err != OK:
		_peer = null
		net_error.emit("Could not create a room (port %d is busy)." % PORT)
		return false
	multiplayer.multiplayer_peer = _peer
	my_slot = 0
	room_name = player_name
	lobby = {"arena": "school", "players": {1: {"name": player_name, "char": SaveManager.selected_character, "ready": false, "slot": 0}}}
	_start_broadcast()
	lobby_changed.emit(lobby)
	return true


func join_room(ip: String, player_name: String) -> bool:
	leave()
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		net_error.emit("\"%s\" is not a valid IP address. Example: 192.168.1.23" % ip)
		return false
	if not has_network() and not ip.begins_with("127."):
		net_error.emit("No network connection. Connect to Wi-Fi or a phone hotspot to play online.")
		return false
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip, PORT)
	if err != OK:
		_peer = null
		net_error.emit("Could not start connecting to %s." % ip)
		return false
	multiplayer.multiplayer_peer = _peer
	my_slot = 1
	_pending_name = player_name
	_pending_char = SaveManager.selected_character
	_connect_timer = CONNECT_TIMEOUT
	return true


func leave() -> void:
	stop_listening()
	_stop_broadcast()
	_connect_timer = -1.0
	if _peer:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	lobby = {"arena": "school", "players": {}}
	my_slot = -1
	in_match = false


func _fail(message: String) -> void:
	var was_match := in_match
	leave()
	if was_match:
		peer_left.emit(message)
	else:
		net_error.emit(message)


func _process(delta: float) -> void:
	if _connect_timer > 0.0:
		_connect_timer -= delta
		if _connect_timer <= 0.0:
			_fail("Cannot reach the host. Check that both phones are on the same Wi-Fi and the IP is correct.")
	if _disc_out:
		_broadcast_t -= delta
		if _broadcast_t <= 0.0:
			_broadcast_t = 1.0
			_send_broadcast()
	if _disc_in:
		_poll_discovery()


func _on_connected() -> void:
	_connect_timer = -1.0
	_rpc_hello.rpc_id(1, _pending_name, _pending_char, PROTOCOL)
	connected_to_host.emit()


func _on_peer_connected(_id: int) -> void:
	pass  # the guest introduces itself with _rpc_hello


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	var players: Dictionary = lobby.get("players", {})
	players.erase(id)
	if in_match:
		in_match = false
		peer_left.emit("Your opponent disconnected. The match has ended.")
	else:
		_broadcast_lobby()
	_start_broadcast()   # room is open again


func _on_server_gone() -> void:
	_fail("The host closed the room or lost connection.")


@rpc("any_peer", "reliable")
func _rpc_hello(pname: String, char_id: String, protocol: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		_rpc_kick.rpc_id(id, "Game versions do not match. Install the same version on both phones.")
		return
	var players: Dictionary = lobby["players"]
	if players.size() >= 2 or in_match:
		_rpc_kick.rpc_id(id, "That room is full.")
		return
	players[id] = {"name": pname.substr(0, 14), "char": char_id, "ready": false, "slot": 1}
	_stop_broadcast()
	_broadcast_lobby()


@rpc("authority", "reliable")
func _rpc_kick(reason: String) -> void:
	_fail(reason)


func _broadcast_lobby() -> void:
	if multiplayer.is_server():
		_rpc_lobby.rpc(lobby)


@rpc("authority", "call_local", "reliable")
func _rpc_lobby(l: Dictionary) -> void:
	lobby = l
	lobby_changed.emit(lobby)


func set_choice(char_id: String, ready: bool) -> void:
	if not is_active():
		return
	if multiplayer.is_server():
		_apply_choice(1, char_id, ready)
	else:
		_rpc_choice.rpc_id(1, char_id, ready)


@rpc("any_peer", "reliable")
func _rpc_choice(char_id: String, ready: bool) -> void:
	if multiplayer.is_server():
		_apply_choice(multiplayer.get_remote_sender_id(), char_id, ready)


func _apply_choice(id: int, char_id: String, ready: bool) -> void:
	var players: Dictionary = lobby["players"]
	if not players.has(id) or not GameDB.characters.has(char_id):
		return
	players[id]["char"] = char_id
	players[id]["ready"] = ready
	_broadcast_lobby()


func set_arena(arena_id: String) -> void:
	if is_host() and GameDB.arenas.has(arena_id):
		lobby["arena"] = arena_id
		_broadcast_lobby()


func can_start() -> bool:
	if not is_host():
		return false
	var players: Dictionary = lobby["players"]
	if players.size() != 2:
		return false
	for id in players:
		if not bool(players[id]["ready"]):
			return false
	return true


func start_match() -> void:
	if not can_start():
		return
	var players: Dictionary = lobby["players"]
	var chars := ["rascal", "thor"]
	var names := ["HOST", "GUEST"]
	for id in players:
		var p: Dictionary = players[id]
		chars[int(p["slot"])] = p["char"]
		names[int(p["slot"])] = p["name"]
	var cfg := {"seed": randi() % 1000000 + 1, "arena": lobby["arena"], "chars": chars, "names": names}
	_rpc_start.rpc(cfg)


@rpc("authority", "call_local", "reliable")
func _rpc_start(cfg: Dictionary) -> void:
	in_match = true
	Session.setup_online(cfg, my_slot)
	SceneRouter.goto(BATTLE_SCENE)


## Host: return both players to the lobby for a rematch.
func back_to_lobby() -> void:
	if not is_host():
		return
	var players: Dictionary = lobby["players"]
	for id in players:
		players[id]["ready"] = false
	_rpc_back.rpc(lobby)


@rpc("authority", "call_local", "reliable")
func _rpc_back(l: Dictionary) -> void:
	in_match = false
	lobby = l
	SceneRouter.goto(LOBBY_SCENE)


# ------------------------------------------------------------------ match events

func send_turn_begin(data: Dictionary) -> void:
	if is_host():
		_rpc_turn_begin.rpc(data)


@rpc("authority", "call_local", "reliable")
func _rpc_turn_begin(data: Dictionary) -> void:
	turn_begin_received.emit(data)


func send_shot(data: Dictionary) -> void:
	if is_active():
		_rpc_shot.rpc(data)


@rpc("any_peer", "reliable")
func _rpc_shot(data: Dictionary) -> void:
	shot_received.emit(data)


func send_ability(turn: int, frame: int) -> void:
	if is_active():
		_rpc_ability.rpc(turn, frame)


@rpc("any_peer", "reliable")
func _rpc_ability(turn: int, frame: int) -> void:
	ability_received.emit(turn, frame)


func send_move(slot: int, x: float, facing: int) -> void:
	if is_active():
		_rpc_move.rpc(slot, x, facing)


@rpc("any_peer", "unreliable_ordered")
func _rpc_move(slot: int, x: float, facing: int) -> void:
	move_received.emit(slot, x, facing)


func send_match_over(data: Dictionary) -> void:
	if is_host():
		_rpc_over.rpc(data)


@rpc("authority", "call_local", "reliable")
func _rpc_over(data: Dictionary) -> void:
	in_match = false
	match_over_received.emit(data)


# ------------------------------------------------------------------ LAN discovery

func _start_broadcast() -> void:
	_stop_broadcast()
	_disc_out = PacketPeerUDP.new()
	_disc_out.set_broadcast_enabled(true)
	_broadcast_t = 0.0


func _stop_broadcast() -> void:
	if _disc_out:
		_disc_out.close()
	_disc_out = null


func _send_broadcast() -> void:
	var msg := JSON.stringify({"g": GAME_ID, "n": room_name, "p": PORT, "v": PROTOCOL}).to_utf8_buffer()
	var targets := ["255.255.255.255"]
	var ip := my_ip()
	if ip != "":
		var parts := ip.split(".")
		targets.append("%s.%s.%s.255" % [parts[0], parts[1], parts[2]])
	for addr in targets:
		_disc_out.set_dest_address(addr, DISCOVERY_PORT)
		_disc_out.put_packet(msg)


## Start listening for rooms announced on the LAN.
func start_listening() -> void:
	stop_listening()
	_rooms.clear()
	_disc_in = PacketPeerUDP.new()
	if _disc_in.bind(DISCOVERY_PORT) != OK:
		_disc_in = null   # port busy: manual IP entry still works


func stop_listening() -> void:
	if _disc_in:
		_disc_in.close()
	_disc_in = null


func _poll_discovery() -> void:
	var changed := false
	while _disc_in.get_available_packet_count() > 0:
		var pkt := _disc_in.get_packet()
		var ip := _disc_in.get_packet_ip()
		var data: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if data is Dictionary and data.get("g", "") == GAME_ID and int(data.get("v", 0)) == PROTOCOL:
			if not _rooms.has(ip):
				changed = true
			_rooms[ip] = {"name": str(data.get("n", "Room")), "t": Time.get_ticks_msec()}
	var now := Time.get_ticks_msec()
	for ip in _rooms.keys():
		if now - int(_rooms[ip]["t"]) > 4000:
			_rooms.erase(ip)
			changed = true
	if changed:
		var list: Array = []
		for ip in _rooms:
			list.append({"ip": ip, "name": _rooms[ip]["name"]})
		rooms_updated.emit(list)
