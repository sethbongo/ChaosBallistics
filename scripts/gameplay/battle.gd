extends Node2D
## Battle scene controller. Connects the deterministic SimWorld (physics and
## rules) with the visible scene (characters, terrain, effects, HUD) and with
## the three kinds of player controller:
##   "human"  - touch input on this device
##   "ai"     - AIBrain searches real shots in a copy of the simulation
##   "remote" - the opponent's phone, through the Net autoload
##
## Turn flow: TurnManager decides whose turn it is -> the controller aims ->
## SimWorld.fire() -> SimWorld.step() each physics frame -> when everything
## settles, TurnManager.decide_after_shot() -> next turn / FINISH THEM / over.

const MAX_DRAG := 125.0          # viewport px (640x360 base) of drag for 100% power
const TURN_TIME := 30.0
const ABILITY_DELAY := 3         # frames of input delay online (keeps phones in sync)
const RESULT_SCENE := "res://scenes/menus/result.tscn"
const CHARACTER_SCENE := preload("res://scenes/characters/character.tscn")
const PROJECTILE_SCENE := preload("res://scenes/projectiles/projectile.tscn")

@onready var background: ArenaBackground = $Background
@onready var terrain_view: TerrainView = $Terrain
@onready var ambient: ArenaAmbient = $Ambient
@onready var chars_root: Node2D = $Characters
@onready var aim_guide: AimGuide = $AimGuide
@onready var proj_root: Node2D = $Projectiles
@onready var fx: FxLayer = $FX
@onready var cam: BattleCamera = $Camera
@onready var hud: BattleHUD = $HUD

var sim: SimWorld
var tm: TurnManager
var arena: ArenaData
var characters: Array[Character] = []
var loadouts: Array = []                 # per slot: Array of WeaponData
var selected_weapon: Array[int] = [0, 0]
var online := false
var my_slot := 0                         # whose side this device plays (rewards, "YOUR TURN")
var rng := RandomNumberGenerator.new()

var _started := false
var _flight := false
var _resolving := false
var _match_over := false
var _touch_index := -1
var _aim_start := Vector2.ZERO
var _aim_angle := 45.0
var _aim_power := 0.0
var _walk_dir := 0
var _move_send_t := 0.0
var _turn_time := -1.0
var _pending_turn: Variant = null        # online: turn_begin that arrived during our animation
var _pending_over: Variant = null
var _views: Dictionary = {}              # projectile id -> ProjectileView
var _view_pool: Array[ProjectileView] = []
var _pause: PauseMenu
var _shot_stats := {"headshots": 0, "special_hits": 0, "object_coins": 0, "objects": 0, "style": 0}
var _finish_kind := ""
var _autotest_timer := 0.0
var _hitstop := 0                  # frames of hit-stop remaining


func _ready() -> void:
	arena = GameDB.get_arena(Session.arena_id)
	online = Session.is_online()
	my_slot = Net.my_slot if online else 0
	rng.seed = Session.match_seed
	sim = SimWorld.new()
	sim.setup(arena, Session.match_seed, Session.fighters)
	tm = TurnManager.new()
	tm.player_count = sim.fighters.size()
	tm.turn_started.connect(_on_turn_started)

	background.setup(arena)
	terrain_view.setup(sim, arena)
	ambient.setup(sim, arena)
	for i in sim.fighters.size():
		var cfg: Dictionary = Session.fighters[i]
		var ch: Character = CHARACTER_SCENE.instantiate()
		chars_root.add_child(ch)
		var skin := "default"
		if cfg["controller"] == "human" and (i == 0 or not online):
			skin = SaveManager.equipped_skin if i == 0 else "default"
		ch.setup(sim.fighters[i], GameDB.get_character(cfg["char_id"]), skin)
		characters.append(ch)
		loadouts.append(GameDB.loadout_for(cfg["char_id"]))
	hud.setup_fighters(Session.fighters, sim)
	hud.set_wind(0.0)
	hud.set_controls_visible(false, false)
	hud.weapon_selected.connect(_on_weapon_selected)
	hud.pause_requested.connect(open_pause)
	hud.walk_changed.connect(func(d: int) -> void: _walk_dir = d)
	hud.intro_closed.connect(_on_intro_closed)
	AudioManager.play_music("boss" if (Session.mode == Session.MODE_CAMPAIGN and Session.level >= GameDB.level_count()) else "battle")

	if online:
		Net.turn_begin_received.connect(_on_net_turn_begin)
		Net.shot_received.connect(_on_net_shot)
		Net.ability_received.connect(_on_net_ability)
		Net.move_received.connect(_on_net_move)
		Net.match_over_received.connect(_on_net_match_over)
		Net.peer_left.connect(_on_peer_left)
	_show_intro()


func _show_intro() -> void:
	if Session.autotest != "":
		_on_intro_closed()
		return
	if Session.mode == Session.MODE_CAMPAIGN:
		var info := GameDB.level_info(Session.level)
		hud.show_intro("STAGE %d - %s" % [Session.level, arena.display_name.to_upper()], info.get("goal", ""),
			arena.mechanic_text, "3 STARS: WIN WITH 70% HP   2 STARS: 35%", -1.0, _chars())
	else:
		var foe := GameDB.get_character(Session.fighters[1]["char_id"])
		var goal := "Defeat %s!" % (foe.display_name if foe else "your opponent")
		if Session.mode == Session.MODE_LOCAL:
			goal = "Player 1 vs Player 2 - pass the phone each turn."
		elif online:
			goal = "Online duel: %s vs %s" % [Session.fighters[0]["name"], Session.fighters[1]["name"]]
		hud.show_intro(arena.display_name.to_upper(), goal, arena.mechanic_text, "", 2.6 if online else -1.0, _chars())


func _chars() -> Array:
	return [Session.fighters[0]["char_id"], Session.fighters[1]["char_id"]]


func _on_intro_closed() -> void:
	if _started:
		return
	_started = true
	if online:
		if Net.is_host():
			var first := Session.match_seed % 2
			_host_begin_turn(first, 1, false, -1)
		else:
			hud.show_waiting("WAITING FOR OPPONENT...")
	else:
		tm.start(0)


# ------------------------------------------------------------------ turns

func _controller(slot: int) -> String:
	return str(Session.fighters[slot]["controller"])


func _is_local_human(slot: int) -> bool:
	return _controller(slot) == "human"


func _on_turn_started(slot: int, _n: int) -> void:
	sim.begin_turn(slot)
	if not online:
		sim.wind = _roll_wind()
	hud.set_wind(sim.wind)
	hud.show_waiting("")
	for i in characters.size():
		hud.update_fighter(i, sim.fighters[i])
	var f := sim.fighters[slot]
	var ctrl := _controller(slot)
	var finish := tm.is_finish()
	if finish:
		characters[tm.victim_slot].play("dazed", true)
	var who := ""
	var col := UITheme.GOLD
	if ctrl == "human":
		if Session.mode == Session.MODE_LOCAL:
			who = "PLAYER %d'S TURN" % (slot + 1)
		else:
			who = "YOUR TURN"
		col = UITheme.SUCCESS
	elif ctrl == "remote":
		who = "OPPONENT'S TURN"
		col = UITheme.DANGER
	else:
		who = "%s'S TURN" % str(Session.fighters[slot]["name"]).to_upper()
		col = UITheme.DANGER
	hud.set_turn_text(who, col)
	if finish:
		hud.banner("FINISH THEM!", UITheme.DANGER, 1.6, "One free shot: headshot = FATALITY")
		AudioManager.play("finish")
	else:
		hud.banner(who, col, 0.5, "", 60 if who.length() < 18 else 44)
	AudioManager.play("turn")
	_turn_time = TURN_TIME if (ctrl == "human" and (online or bool(SaveManager.get_setting("turn_timer")))) else -1.0
	if Session.autotest != "":
		_turn_time = -1.0
	var weapons_visible := ctrl == "human"
	hud.set_weapons(loadouts[slot], selected_weapon[slot], f.special_ready())
	hud.set_controls_visible(weapons_visible, weapons_visible and not finish, f.fuel)
	if ctrl == "human" and Session.mode == Session.MODE_CAMPAIGN and Session.level == 1 \
			and not bool(SaveManager.get_setting("tutorial_done")):
		hud.show_hint("DRAG BACK from anywhere on the screen, then RELEASE to fire.\nFarther = more POWER. Direction = ANGLE.\nThe game won't remember your last shot - you must!")
	if ctrl == "ai":
		hud.show_waiting("%s is aiming..." % str(Session.fighters[slot]["name"]))
		_ai_turn(slot)
	elif ctrl == "remote":
		hud.show_waiting("OPPONENT'S TURN")


func _roll_wind() -> float:
	if arena.wind_max <= 0.0:
		return 0.0
	return snappedf(rng.randf_range(-1.0, 1.0) * arena.wind_max, 0.1)


func _ai_turn(slot: int) -> void:
	var think := rng.randf_range(0.8, 1.4) if Session.autotest == "" else 0.1
	await get_tree().create_timer(think).timeout
	if _match_over or not is_inside_tree():
		return
	var level := int(Session.fighters[slot]["ai"])
	var plan: Dictionary = await AIBrain.plan(sim, slot, loadouts[slot], level, rng, get_tree())
	if _match_over or not is_inside_tree() or tm.current_slot != slot or not tm.is_aiming():
		return
	selected_weapon[slot] = int(plan["weapon"])
	hud.select_weapon(selected_weapon[slot])
	# Show the AI "aiming" for a moment so players can follow what happens.
	var ch := characters[slot]
	ch.play("aim")
	ch.aim_angle = deg_to_rad(float(plan["angle"]))
	await get_tree().create_timer(0.45 if Session.autotest == "" else 0.05).timeout
	if _match_over or not is_inside_tree() or not tm.is_aiming():
		return
	hud.show_waiting("")
	var data := {"turn": tm.turn_number, "w": int(plan["weapon"]), "a": float(plan["angle"]), "p": float(plan["power"]),
		"x": sim.fighters[slot].pos.x}
	if online:
		Net.send_shot(data)
	_execute_shot(slot, data)
	var af := int(plan["ability_frame"])
	if af > 0:
		sim.pending_ability_frame = af
		if online:
			Net.send_ability(tm.turn_number, af)


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if not _started or _match_over or get_tree().paused:
		return
	var slot := tm.current_slot
	if not _is_local_human(slot):
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if tm.is_flying():
				_try_ability()
				return
			if not tm.is_aiming() or _touch_index != -1 or hud.blocks(st.position):
				return
			_touch_index = st.index
			_aim_start = st.position
			_aim_power = 0.0
			characters[slot].play("aim")
		elif st.index == _touch_index:
			_touch_index = -1
			aim_guide.hide_aim()
			hud.hide_aim()
			if tm.is_aiming() and _aim_power >= 0.05:
				_fire_local(slot)
			else:
				characters[slot].play("idle")
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index != _touch_index or not tm.is_aiming():
			return
		_update_aim(slot, sd.position)


func _update_aim(slot: int, pos: Vector2) -> void:
	# Slingshot: pull back from where you touched; the shot goes the other way.
	var v := _aim_start - pos
	_aim_power = clampf(v.length() / MAX_DRAG, 0.0, 1.0)
	var ang := rad_to_deg(atan2(-v.y, v.x))     # 0 = right, 90 = up
	if ang < 0.0:
		ang = 0.0 if ang > -90.0 else 180.0
	_aim_angle = ang
	var f := sim.fighters[slot]
	var ch := characters[slot]
	ch.aim_angle = deg_to_rad(ang)
	if absf(cos(deg_to_rad(ang))) > 0.05:
		f.facing = 1 if ang < 90.0 else -1
	hud.show_aim(ang, _aim_power)
	hud.hide_hint()
	var weapon: WeaponData = loadouts[slot][selected_weapon[slot]]
	var frames: int = [0, 22, 48][clampi(int(SaveManager.get_setting("aim_guide")), 0, 2)]
	if Session.mode == Session.MODE_CAMPAIGN and Session.level == 1:
		frames = maxi(frames, 30)
	var pts := sim.predict_points(slot, weapon, ang, _aim_power, frames) if frames > 0 else PackedVector2Array()
	aim_guide.show_aim(f.pos + Vector2(0, -58), ang, _aim_power, pts, UITheme.GOLD)


func _fire_local(slot: int) -> void:
	var data := {"turn": tm.turn_number, "w": selected_weapon[slot], "a": _aim_angle, "p": _aim_power,
		"x": sim.fighters[slot].pos.x}
	if online:
		Net.send_shot(data)
	if not bool(SaveManager.get_setting("tutorial_done")) and Session.mode == Session.MODE_CAMPAIGN:
		SaveManager.set_setting("tutorial_done", true)
	_execute_shot(slot, data)


func _try_ability() -> void:
	if not sim.can_use_ability() or sim.pending_ability_frame >= 0:
		return
	var frame := sim.frame + (ABILITY_DELAY if online else 1)
	sim.pending_ability_frame = frame
	if online:
		Net.send_ability(tm.turn_number, frame)
	hud.show_ability("")


func _on_weapon_selected(i: int) -> void:
	var slot := tm.current_slot
	if not _is_local_human(slot) or not tm.is_aiming():
		return
	selected_weapon[slot] = i
	hud.select_weapon(i)
	var w: WeaponData = loadouts[slot][i]
	var tip := w.display_name.to_upper()
	if w.has_special():
		tip += "  -  TAP IN FLIGHT: " + w.special_name.to_upper() if sim.fighters[slot].special_ready() else "  -  special charging"
	UITheme.toast(hud.root, tip, UITheme.GOLD)


# ------------------------------------------------------------------ shooting

func _execute_shot(slot: int, data: Dictionary) -> void:
	if not tm.is_aiming():
		return
	var f := sim.fighters[slot]
	if data.has("skip"):
		_execute_skip(slot)
		return
	f.pos.x = float(data.get("x", f.pos.x))
	f.pos.y = sim.ground_y(f.pos.x)
	f.airborne = false
	var widx := clampi(int(data["w"]), 0, loadouts[slot].size() - 1)
	var weapon: WeaponData = loadouts[slot][widx]
	selected_weapon[slot] = widx
	sim.fire(slot, weapon, float(data["a"]), float(data["p"]))
	tm.on_fired()
	_turn_time = -1.0
	_walk_dir = 0
	hud.set_timer(-1.0)
	hud.set_controls_visible(false, false)
	hud.hide_hint()
	var ch := characters[slot]
	ch.aim_angle = deg_to_rad(float(data["a"]))
	ch.play("throw")
	if rng.randf() < 0.35 and ch.data.quote_attack != "":
		fx.speech(f.head() + Vector2(0, -40), ch.data.quote_attack)
	AudioManager.play_voice("voice_attack", ch.data.voice_pitch)
	if _is_local_human(slot) and weapon.has_special() and f.special_ready():
		hud.show_ability("TAP!  %s" % weapon.special_name.to_upper())
	_flight = true


func _execute_skip(slot: int) -> void:
	tm.on_fired()
	_turn_time = -1.0
	hud.set_controls_visible(false, false)
	hud.banner("TIME UP!", UITheme.DANGER, 0.8)
	tm.on_settled()
	if not online or Net.is_host():
		await get_tree().create_timer(0.9).timeout
		_resolve()


func _physics_process(delta: float) -> void:
	if not _started or _match_over:
		return
	if _hitstop > 0:
		# hit-stop: the whole action freezes for a few frames on big impacts
		_hitstop -= 1
	elif _flight:
		sim.step()
		_process_events()
		if sim.is_settled():
			_flight = false
			hud.show_ability("")
			_on_settled()
	else:
		# Walking during your own turn.
		var slot := tm.current_slot
		if tm.phase == TurnManager.Phase.AIMING and _is_local_human(slot) and _walk_dir != 0:
			if sim.walk(slot, _walk_dir, delta):
				if characters[slot].anim != "walk":
					characters[slot].play("walk")
				hud.set_controls_visible(true, true, sim.fighters[slot].fuel)
				if online:
					_move_send_t -= delta
					if _move_send_t <= 0.0:
						_move_send_t = 0.08
						Net.send_move(slot, sim.fighters[slot].pos.x, sim.fighters[slot].facing)
		elif characters.size() > 0 and characters[tm.current_slot].anim == "walk":
			characters[tm.current_slot].play("idle")
		# Fighters still falling after being moved / ground changes.
		if not sim.is_settled():
			sim.step()
			_process_events()
	if sim.terrain_dirty or sim.obstacles_dirty:
		sim.terrain_dirty = false
		sim.obstacles_dirty = false
		terrain_view.refresh()
	_sync_projectiles()


func _process(delta: float) -> void:
	if _turn_time > 0.0 and tm.is_aiming() and not get_tree().paused:
		_turn_time -= delta
		hud.set_timer(_turn_time)
		if _turn_time <= 0.0:
			_turn_time = -1.0
			var slot := tm.current_slot
			if _is_local_human(slot):
				_touch_index = -1
				aim_guide.hide_aim()
				hud.hide_aim()
				var data := {"turn": tm.turn_number, "skip": true}
				if online:
					Net.send_shot(data)
				_execute_skip(slot)
	if Session.autotest != "":
		_autotest_timer += delta
		if _autotest_timer > 240.0:
			print("AUTOTEST FAIL: match timed out")
			get_tree().quit(1)


func _sync_projectiles() -> void:
	var alive := {}
	for p in sim.projectiles:
		alive[p.id] = true
		if not _views.has(p.id):
			var v: ProjectileView
			if _view_pool.is_empty():
				v = PROJECTILE_SCENE.instantiate()
				proj_root.add_child(v)
			else:
				v = _view_pool.pop_back()
			var trail_id := SaveManager.equipped_trail if (_is_local_human(p.owner_slot) and p.owner_slot == my_slot) else "default"
			var trail_col: Color = p.weapon.trail_color if trail_id == "default" else SaveManager.TRAILS[trail_id]["color"]
			v.bind(p, trail_col, trail_id == "rainbow")
			_views[p.id] = v
	for id in _views.keys():
		if not alive.has(id):
			var v2: ProjectileView = _views[id]
			v2.release()
			_view_pool.append(v2)
			_views.erase(id)


# ------------------------------------------------------------------ events -> effects

func _process_events() -> void:
	if sim.events.is_empty():
		return
	var evs := sim.events
	sim.events = []
	for ev in evs:
		match str(ev["type"]):
			"fire":
				var w := GameDB.get_weapon(ev["weapon"])
				AudioManager.play(w.sound if w else "shot_light")
				fx.sparks(ev["pos"], Color(1, 0.9, 0.5), 8)
			"bounce":
				AudioManager.play("metal" if ev.get("metal", false) else "bounce")
				fx.sparks(ev["pos"], Color(1, 1, 1), 6)
			"explosion":
				var big: bool = ev["big"]
				var radius: float = ev["radius"]
				fx.explosion(ev["pos"], radius, arena.ground_fill, big)
				cam.shake(radius / 6.0 if not ev.get("decoy", false) else 2.0)
				AudioManager.play("explosion_big" if big else "explosion_small")
				if big and not ev.get("decoy", false):
					_hitstop = maxi(_hitstop, 3)
				AudioManager.vibrate(60 if big else 30)
			"hit":
				_on_hit_event(ev)
			"obstacle_destroyed":
				var r: Rect2 = ev["rect"]
				fx.debris(r.get_center(), Color("8d6e63"), 14)
				AudioManager.play("crumble")
				if int(ev["coins"]) > 0:
					fx.text(r.get_center(), "+%d COINS!" % int(ev["coins"]), UITheme.GOLD, 34)
					AudioManager.play("coin")
					fx.burst_color(r.get_center(), UITheme.GOLD, 16)
			"lightning":
				fx.lightning(ev["from"], ev["to"])
				AudioManager.play("lightning")
				cam.shake(6.0)
			"shockwave":
				fx.shockwave(ev["pos"])
				AudioManager.play("special")
				cam.shake(10.0)
			"vortex":
				fx.vortex(ev["pos"])
				AudioManager.play("splash")
			"sticky":
				fx.burst_color(ev["pos"], Color(1, 0.5, 0.75), 20)
				AudioManager.play("pop")
			"transmute":
				fx.burst_color(ev["pos"], Color(0.8, 0.5, 1.0), 24)
				AudioManager.play("special")
			"special":
				fx.ring(ev["pos"], 70.0, UITheme.CYAN, 6.0)
				fx.sparks(ev["pos"], UITheme.CYAN, 12)
				AudioManager.play("special")
				var sp_slot := int(ev["slot"])
				if sp_slot >= 0 and sp_slot < characters.size():
					characters[sp_slot].play("special")
				hud.flash(0.25)
				fx.text(ev["pos"] + Vector2(0, -30), str(ev["name"]).to_upper() + "!", UITheme.CYAN, 30)
			"collapse":
				AudioManager.play("crumble")
				cam.shake(8.0)
			"land":
				fx.dust(sim.fighters[int(ev["slot"])].pos)
	for i in characters.size():
		hud.update_fighter(i, sim.fighters[i])


func _on_hit_event(ev: Dictionary) -> void:
	var slot := int(ev["slot"])
	var dmg := int(ev["dmg"])
	var zone: String = ev["zone"]
	var pos: Vector2 = ev["pos"]
	var col := Color(1, 0.95, 0.9)
	if slot >= 0 and slot < characters.size() and zone != "lava":
		characters[slot].hit_reaction(zone == DamageCalc.ZONE_HEAD)
	if zone == DamageCalc.ZONE_HEAD:
		col = UITheme.GOLD
		hud.banner("HEADSHOT!", UITheme.GOLD, 0.9)
		hud.flash(0.7)
		_hitstop = maxi(_hitstop, 8)
		AudioManager.play("headshot")
		AudioManager.vibrate(90)
		fx.stars_burst(pos)
		cam.shake(10.0)
	elif zone == "lava":
		col = Color("ff7043")
		fx.text(pos + Vector2(0, -60), "BURN!", col, 30)
		AudioManager.play("lava")
	else:
		AudioManager.play("hit")
		if bool(ev.get("direct", false)):
			_hitstop = maxi(_hitstop, 4)
			fx.sparks(pos, Color(1, 0.95, 0.6), 6)
	fx.text(pos + Vector2(0, -20), "-%d" % dmg, col, 40 if zone == DamageCalc.ZONE_HEAD else 34)


# ------------------------------------------------------------------ resolution

func _on_settled() -> void:
	tm.on_settled()
	_record_shot_stats()
	if online and not Net.is_host():
		# The host decides what happens next; apply anything it already sent.
		if _pending_over != null:
			var d: Dictionary = _pending_over
			_pending_over = null
			_show_match_over(d)
		elif _pending_turn != null:
			var t: Dictionary = _pending_turn
			_pending_turn = null
			await get_tree().create_timer(0.5).timeout
			_apply_turn_begin(t)
		else:
			hud.show_waiting("WAITING FOR OPPONENT...")
		return
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree() or _match_over:
		return
	_resolve()


func _record_shot_stats() -> void:
	var shot := sim.shot
	var owner := int(shot.get("owner", -1))
	if owner != my_slot or not _is_local_human(owner):
		return
	if bool(shot["headshot"]):
		_shot_stats["headshots"] += 1
	if bool(shot["special_hit"]):
		_shot_stats["special_hits"] += 1
	_shot_stats["object_coins"] += int(shot["coins"])
	_shot_stats["objects"] += int(shot["objects"])


func _resolve() -> void:
	if _resolving or _match_over:
		return
	_resolving = true
	sim.end_turn_effects()
	_process_events()
	var hps: Array = []
	for f in sim.fighters:
		hps.append(f.hp)
	var d := tm.decide_after_shot(hps)
	_resolving = false
	match str(d["action"]):
		"next":
			if online:
				_host_begin_turn((tm.current_slot + 1) % tm.player_count, tm.turn_number + 1, false, -1)
			else:
				tm.next_turn()
		"finish":
			if online:
				_host_begin_turn(int(d["winner"]), tm.turn_number + 1, true, int(d["victim"]))
			else:
				tm.begin_finish(int(d["winner"]), int(d["victim"]))
		"over":
			var kind := ""
			if tm.is_finish():
				kind = Rewards.finish_type(sim.shot, tm.victim_slot)
			var data := {"winner": int(d["winner"]), "finish": kind}
			if online:
				Net.send_match_over(data)
			else:
				_show_match_over(data)


# ------------------------------------------------------------------ online

func _host_begin_turn(slot: int, number: int, finish: bool, victim: int) -> void:
	var data := {"slot": slot, "turn": number, "wind": _roll_wind(), "finish": finish, "victim": victim,
		"snap": sim.snapshot()}
	Net.send_turn_begin(data)


func _on_net_turn_begin(data: Dictionary) -> void:
	if _flight or _resolving:
		_pending_turn = data
		return
	_apply_turn_begin(data)


func _apply_turn_begin(data: Dictionary) -> void:
	if _match_over:
		return
	sim.apply_snapshot(data["snap"])
	sim.wind = float(data["wind"])
	terrain_view.refresh()
	var finish := bool(data["finish"])
	if finish:
		tm.finish_slot = int(data["slot"])
		tm.victim_slot = int(data["victim"])
	tm.force_turn(int(data["slot"]), int(data["turn"]), finish)


func _on_net_shot(data: Dictionary) -> void:
	var slot := tm.current_slot
	if _controller(slot) != "remote" or int(data.get("turn", -1)) != tm.turn_number:
		return
	hud.show_waiting("")
	_execute_shot(slot, data)


func _on_net_ability(turn: int, frame: int) -> void:
	if turn != tm.turn_number or not _flight:
		return
	if sim.frame < frame:
		sim.pending_ability_frame = frame
	else:
		sim.trigger_ability()


func _on_net_move(slot: int, x: float, facing: int) -> void:
	if slot < 0 or slot >= sim.fighters.size() or _controller(slot) != "remote" or _flight:
		return
	var f := sim.fighters[slot]
	f.pos.x = x
	f.pos.y = sim.ground_y(x)
	f.facing = facing
	if characters[slot].anim != "walk":
		characters[slot].play("walk")


func _on_net_match_over(data: Dictionary) -> void:
	if _flight:
		_pending_over = data
		return
	_show_match_over(data)


func _on_peer_left(message: String) -> void:
	if _match_over and not online:
		return
	_match_over = true
	_flight = false
	get_tree().paused = false
	if Session.autotest != "":
		print("AUTOTEST FAIL: peer left: ", message)
		get_tree().quit(1)
		return
	UITheme.message(hud.root, "CONNECTION LOST", message, "MAIN MENU", func() -> void:
		Net.leave()
		SceneRouter.goto(SceneRouter.MAIN_MENU))


# ------------------------------------------------------------------ match end

func _show_match_over(data: Dictionary) -> void:
	if _match_over:
		return
	_match_over = true
	_flight = false
	hud.show_waiting("")
	hud.set_controls_visible(false, false)
	hud.hide_aim()
	aim_guide.hide_aim()
	var winner := int(data["winner"])
	_finish_kind = str(data.get("finish", ""))
	tm.end_match(winner)
	for i in characters.size():
		if i == winner:
			characters[i].play("victory", true)
		else:
			characters[i].play("defeat", true)
	if _finish_kind != "" and winner >= 0:
		var loser := (winner + 1) % characters.size()
		_cartoon_finisher(loser)
		hud.banner(_finish_kind + "!", UITheme.DANGER if _finish_kind == Rewards.FINISH_FATALITY else UITheme.GOLD, 2.0)
		hud.flash(0.9)
		AudioManager.play("finish")
	elif winner >= 0:
		hud.banner("K.O.", UITheme.RED, 1.6)
		hud.flash(0.6)
		AudioManager.play("ko")
	else:
		hud.banner("DOUBLE K.O.!", UITheme.CYAN, 1.6)
	var me_won := winner == my_slot or (Session.mode == Session.MODE_LOCAL and winner >= 0)
	AudioManager.play("victory" if me_won else "defeat")
	AudioManager.play_music("victory" if me_won else "defeat", "menu")
	if winner >= 0 and characters[winner].data.quote_victory != "":
		fx.speech(sim.fighters[winner].head() + Vector2(0, -40), characters[winner].data.quote_victory)
	_build_result(winner)
	if Session.autotest == "tour":
		return
	if Session.autotest != "":
		print("AUTOTEST OK: winner=%d finish=%s turns=%d hp=%s" % [winner, _finish_kind, tm.turn_number, str([sim.fighters[0].hp, sim.fighters[1].hp])])
		await get_tree().create_timer(1.0).timeout
		Net.leave()
		get_tree().quit(0)
		return
	await get_tree().create_timer(3.2).timeout
	if is_inside_tree():
		SceneRouter.goto(RESULT_SCENE)


## Arcade "super finish" (non-graphic): chained impact bursts, a white
## impact frame, and the loser is knocked back in a KO arc into the defeat
## animation. Sprite frames only - no squash/scale tweening.
func _cartoon_finisher(loser: int) -> void:
	var ch := characters[loser]
	var f := sim.fighters[loser]
	var start := ch.position
	hud.flash(1.0)
	cam.shake(18.0)
	var chain := create_tween()
	for k in 4:
		var off := Vector2(randf_range(-30, 30), randf_range(-90, -20))
		chain.tween_interval(0.12)
		chain.tween_callback(fx.explosion.bind(start + off, 40.0, arena.ground_fill, false))
		chain.tween_callback(AudioManager.play.bind("hit", 0.8 + k * 0.1, 1.0))
	ch.set_process(false)
	ch.play("defeat", true)
	var land := start + Vector2(-f.facing * 150.0, 0)
	land.y = sim.ground_y(clampf(land.x, 20.0, SimWorld.W - 20.0))
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := start.lerp(land, t)
		p.y -= sin(t * PI) * 160.0
		ch.position = (p / 2.5).floor() * 2.5
		ch.anim_t = t * 0.39
		ch.queue_redraw(), 0.0, 1.0, 0.9)
	tw.tween_callback(func() -> void:
		fx.dust(land)
		fx.explosion(land, 30.0, arena.ground_fill, false)
		cam.shake(10.0)
		AudioManager.play("crumble")
		ch.anim_t = 1.0
		ch.queue_redraw())


func _build_result(winner: int) -> void:
	var me := my_slot
	var won := winner == me
	if Session.mode == Session.MODE_LOCAL:
		won = winner >= 0
	var my_finish := _finish_kind if (won and tm.finish_slot == me) else ""
	var summary := {"won": won, "headshots": _shot_stats["headshots"], "special_hits": _shot_stats["special_hits"],
		"finish": my_finish, "object_coins": _shot_stats["object_coins"], "level_reward": 0, "first_clear": false}
	var result := {"mode": Session.mode, "won": won, "winner": winner, "level": Session.level, "stars": 0,
		"unlocked_level": 0, "unlocked_character": "", "finish": _finish_kind, "draw": winner < 0,
		"winner_name": str(Session.fighters[winner]["name"]) if winner >= 0 else "",
		"arena": arena.display_name}
	if Session.mode == Session.MODE_CAMPAIGN and won:
		var info := GameDB.level_info(Session.level)
		var f := sim.fighters[me]
		var stars := DamageCalc.stars_for_hp(f.hp / f.max_hp)
		summary["first_clear"] = not SaveManager.is_level_completed(Session.level)
		summary["level_reward"] = int(info.get("reward", 50))
		# Save BEFORE showing the result screen (progress survives a force-close).
		var change := SaveManager.complete_level(Session.level, stars)
		result["stars"] = stars
		result["unlocked_level"] = change["unlocked_level"]
		result["unlocked_character"] = change["unlocked_character"]
	var coins := Rewards.match_coins(summary)
	if Session.mode == Session.MODE_LOCAL:
		coins = {"lines": [["Local match played", 20]], "total": 20}
	result["coin_lines"] = coins["lines"]
	result["coins"] = coins["total"]
	if Session.autotest == "":
		if won and Session.mode != Session.MODE_LOCAL:
			SaveManager.add_stat("wins", 1)
		SaveManager.add_stat("headshots", int(_shot_stats["headshots"]))
		SaveManager.add_stat("special_hits", int(_shot_stats["special_hits"]))
		SaveManager.add_stat("objects_destroyed", int(_shot_stats["objects"]))
		if my_finish == Rewards.FINISH_FATALITY:
			SaveManager.add_stat("fatalities", 1)
		elif my_finish == Rewards.FINISH_STYLE:
			SaveManager.add_stat("style_shots", 1)
		SaveManager.add_coins(int(coins["total"]))
	Session.last_result = result


# ------------------------------------------------------------------ pause / back

func go_back() -> void:
	open_pause()


func open_pause() -> void:
	if _pause != null or _match_over:
		return
	_pause = PauseMenu.new()
	_pause.allow_restart = not online
	hud.root.add_child(_pause)
	_pause.resumed.connect(_close_pause)
	_pause.restart_requested.connect(func() -> void:
		get_tree().paused = false
		SceneRouter.goto("res://scenes/gameplay/battle.tscn"))
	_pause.quit_requested.connect(func() -> void:
		get_tree().paused = false
		if online:
			Net.leave()
		SceneRouter.goto(SceneRouter.MAIN_MENU))
	if not online:
		get_tree().paused = true


func _close_pause() -> void:
	if _pause:
		_pause.queue_free()
	_pause = null
	get_tree().paused = false
