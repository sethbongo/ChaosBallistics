extends Control
## Online lobby (two phones on the same Wi-Fi / hotspot):
##  1. CREATE ROOM (host) or JOIN a room found on the network / by IP.
##  2. Both pick a fighter and tap READY; the host picks the stage.
##  3. The host taps START when both are ready.
## Every failure ends in a clear message - never a crash or a frozen screen.

var _root: VBoxContainer
var _status: Label
var _rooms_box: VBoxContainer
var _ip_edit: LineEdit
var _is_ready := false
var _auto_t := 0.0
var _joining := false
var _t := 0.0
var _wait_label: Label


func _ready() -> void:
	Net.lobby_changed.connect(_on_lobby_changed)
	Net.net_error.connect(_on_error)
	Net.rooms_updated.connect(_on_rooms)
	Net.connected_to_host.connect(_on_connected_host)
	Net.peer_left.connect(_on_error)
	_root = UITheme.screen_root(self, 8, "vegas")
	if Net.is_active():
		_is_ready = false
		Net.set_choice(SaveManager.selected_character, false)
		_build_room()
	else:
		_build_choose()
	if Session.autotest == "host":
		Net.host_room("AutoHost")
	elif Session.autotest == "client":
		Net.join_room(Session.autotest_ip, "AutoGuest")


func _clear() -> void:
	for c in _root.get_children():
		c.queue_free()
	_wait_label = null


# ------------------------------------------------------------------ choose host / join

func _build_choose() -> void:
	_clear()
	_root.add_child(UITheme.header("ONLINE VERSUS", go_back))
	_status = UITheme.label("", 8, UITheme.CYAN)
	var body := UITheme.hbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(body)
	# host side
	var hp := UITheme.panel("gold")
	hp.custom_minimum_size = Vector2(260, 0)
	var hv := UITheme.vbox(8)
	hp.add_child(hv)
	hv.add_child(UITheme.label("HOST A MATCH", 16, UITheme.GOLD))
	var hb := UITheme.body("CREATE A ROOM ON THIS PHONE. THE OTHER PLAYER JOINS FROM THE LIST OR TYPES THIS PHONE'S IP.", 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	hb.custom_minimum_size = Vector2(240, 0)
	hv.add_child(hb)
	hv.add_child(UITheme.label("YOUR IP: " + (Net.my_ip() if Net.has_network() else "NO NETWORK"), 8, UITheme.CYAN))
	var create := UITheme.button("CREATE ROOM", "red", Vector2(200, 36), 16)
	create.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	create.pressed.connect(func() -> void:
		if Net.host_room(str(SaveManager.get_setting("player_name"))):
			_is_ready = false
			_build_room())
	hv.add_child(create)
	body.add_child(hp)
	# join side
	var jp := UITheme.panel("steel")
	jp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var jv := UITheme.vbox(6)
	jp.add_child(jv)
	jv.add_child(UITheme.label("JOIN A MATCH", 16, UITheme.GOLD))
	jv.add_child(UITheme.label("ROOMS ON THIS NETWORK:", 8, UITheme.DIM))
	_rooms_box = UITheme.vbox(4)
	_rooms_box.custom_minimum_size = Vector2(0, 80)
	_rooms_box.add_child(UITheme.label("SEARCHING...", 8, UITheme.MUTED))
	jv.add_child(_rooms_box)
	var row := UITheme.hbox(4)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "HOST IP  E.G. 192.168.1.23"
	_ip_edit.custom_minimum_size = Vector2(200, 30)
	_ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	row.add_child(_ip_edit)
	var join := UITheme.button("JOIN", "blue", Vector2(80, 30))
	join.pressed.connect(func() -> void: _join(_ip_edit.text))
	row.add_child(join)
	jv.add_child(row)
	body.add_child(jp)
	_root.add_child(_status)
	Net.start_listening()


func _join(ip: String) -> void:
	if _joining:
		return
	_set_status("CONNECTING TO %s ..." % ip, UITheme.CYAN)
	if Net.join_room(ip, str(SaveManager.get_setting("player_name"))):
		_joining = true


func _on_rooms(rooms: Array) -> void:
	if _rooms_box == null or not is_instance_valid(_rooms_box):
		return
	for c in _rooms_box.get_children():
		c.queue_free()
	if rooms.is_empty():
		_rooms_box.add_child(UITheme.label("SEARCHING...", 8, UITheme.MUTED))
		return
	for room in rooms:
		var ip: String = room["ip"]
		var b := UITheme.button("%s  (%s)" % [str(room["name"]).to_upper(), ip], "blue", Vector2(0, 28))
		b.pressed.connect(func() -> void: _join(ip))
		_rooms_box.add_child(b)


# ------------------------------------------------------------------ room

func _build_room() -> void:
	_clear()
	_rooms_box = null
	_root.add_child(UITheme.header("ROOM", go_back))
	var lobby := Net.lobby
	var players: Dictionary = lobby.get("players", {})
	var host := Net.is_host()
	var info := "ROOM IP: %s  - SHARE IT WITH YOUR OPPONENT" % Net.my_ip() if host else "CONNECTED TO THE HOST"
	_root.add_child(UITheme.label(info, 8, UITheme.CYAN))
	var body := UITheme.hbox(8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.add_child(body)
	var mine: Dictionary = {}
	var theirs: Dictionary = {}
	for id in players:
		var p: Dictionary = players[id]
		if int(p["slot"]) == Net.my_slot:
			mine = p
		else:
			theirs = p
	body.add_child(_player_card(mine, true))
	# middle: stage + start
	var mid := UITheme.vbox(5)
	mid.custom_minimum_size = Vector2(200, 0)
	var arena := GameDB.get_arena(lobby.get("arena", "school"))
	mid.add_child(UITheme.label("STAGE", 8, UITheme.CYAN))
	var thumb := TextureRect.new()
	thumb.texture = preload("res://scripts/ui/level_select.gd").thumbnail(arena.id, 180, 64)
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	thumb.custom_minimum_size = Vector2(180, 64)
	var tf := UITheme.panel("steel")
	tf.add_child(thumb)
	mid.add_child(tf)
	var arow := UITheme.hbox(4)
	if host:
		var prev := UITheme.button("<", "blue", Vector2(30, 26), 16)
		prev.pressed.connect(_cycle_arena.bind(-1))
		arow.add_child(prev)
	var al := UITheme.label(arena.display_name.to_upper(), 8, UITheme.GOLD)
	al.custom_minimum_size = Vector2(120, 0)
	arow.add_child(al)
	if host:
		var nxt := UITheme.button(">", "blue", Vector2(30, 26), 16)
		nxt.pressed.connect(_cycle_arena.bind(1))
		arow.add_child(nxt)
	mid.add_child(arow)
	if host:
		var start := UITheme.button("START MATCH", "red", Vector2(190, 34), 16)
		start.disabled = not Net.can_start()
		start.pressed.connect(func() -> void: Net.start_match())
		mid.add_child(start)
		if players.size() < 2:
			_wait_label = UITheme.label("WAITING FOR OPPONENT", 8, UITheme.GOLD)
			mid.add_child(_wait_label)
		elif not Net.can_start():
			mid.add_child(UITheme.label("BOTH PLAYERS MUST BE READY", 8, UITheme.TEXT))
	else:
		mid.add_child(UITheme.body("THE HOST PICKS THE STAGE AND STARTS THE MATCH.", 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	body.add_child(mid)
	body.add_child(_player_card(theirs, false))
	_status = UITheme.label("", 8, UITheme.CYAN)
	_root.add_child(_status)


func _player_card(p: Dictionary, me: bool) -> Control:
	var panel := UITheme.panel("steel" if me else "red")
	panel.custom_minimum_size = Vector2(190, 0)
	var v := UITheme.vbox(4)
	panel.add_child(v)
	v.add_child(UITheme.label("YOU" if me else "OPPONENT", 8, UITheme.CYAN if me else UITheme.RED))
	if p.is_empty():
		var w := UITheme.label("WAITING FOR\nOPPONENT", 8, UITheme.GOLD)
		if _wait_label == null:
			_wait_label = w
		v.add_child(w)
		return panel
	var portrait := CharacterPortrait.new()
	portrait.char_id = p["char"]
	portrait.flipped = not me
	portrait.px_scale = 2
	portrait.custom_minimum_size = Vector2(128, 128)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(portrait)
	v.add_child(UITheme.label(str(p["name"]).to_upper(), 8, UITheme.TEXT))
	v.add_child(UITheme.label(GameDB.get_character(p["char"]).display_name.to_upper(), 8, UITheme.DIM))
	if me:
		var change := UITheme.button("CHANGE FIGHTER", "blue", Vector2(170, 26))
		change.disabled = bool(p["ready"])
		change.pressed.connect(func() -> void:
			Session.char_select_context = {"slot": "online", "return": "res://scenes/multiplayer/lobby.tscn"}
			SceneRouter.goto("res://scenes/menus/character_select.tscn"))
		v.add_child(change)
		var rb := UITheme.button("READY!" if not bool(p["ready"]) else "NOT READY", "green" if not bool(p["ready"]) else "steel", Vector2(170, 30))
		rb.pressed.connect(func() -> void:
			_is_ready = not bool(p["ready"])
			Net.set_choice(SaveManager.selected_character, _is_ready))
		v.add_child(rb)
	else:
		v.add_child(UITheme.label("READY!" if bool(p["ready"]) else "CHOOSING...", 8, UITheme.GREEN if bool(p["ready"]) else UITheme.MUTED))
	return panel


func _cycle_arena(d: int) -> void:
	var ids := GameDB.ARENA_IDS
	var i := ids.find(str(Net.lobby.get("arena", "school")))
	Net.set_arena(ids[(i + d + ids.size()) % ids.size()])


func _on_lobby_changed(_lobby: Dictionary) -> void:
	_joining = false
	Net.stop_listening()
	_build_room()


func _on_error(message: String) -> void:
	_joining = false
	if Session.autotest != "":
		print("AUTOTEST FAIL: ", message)
		get_tree().quit(1)
		return
	_build_choose()
	_set_status("", UITheme.RED)
	UITheme.message(self, "CONNECTION PROBLEM", message.to_upper())


func _on_connected_host() -> void:
	_set_status("CONNECTED! JOINING ROOM...", UITheme.GREEN)


func _set_status(text: String, col: Color) -> void:
	if _status and is_instance_valid(_status):
		_status.text = text
		_status.add_theme_color_override("font_color", col)


func _process(delta: float) -> void:
	_t += delta
	if _wait_label and is_instance_valid(_wait_label):
		_wait_label.visible = int(_t * 2.0) % 2 == 0
	# Automated two-instance network test: ready up and start automatically.
	if Session.autotest == "" or not Net.is_active():
		return
	_auto_t += delta
	if _auto_t < 0.5:
		return
	_auto_t = 0.0
	var players: Dictionary = Net.lobby.get("players", {})
	if players.size() == 2:
		for id in players:
			if int(players[id]["slot"]) == Net.my_slot and not bool(players[id]["ready"]):
				Net.set_arena("desert")
				Net.set_choice("zeus" if Net.my_slot == 0 else "hercules", true)
		if Net.can_start():
			Net.start_match()


func go_back() -> void:
	Net.leave()
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
