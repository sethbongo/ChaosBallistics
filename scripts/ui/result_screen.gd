extends Control
## Result screen: YOU WIN / YOU LOSE, stars, coins earned, unlocks and
## RETRY / NEXT / MENU (online: rematch through the lobby).

var r: Dictionary
var _title: Label
var _t := 0.0


func _ready() -> void:
	r = Session.last_result
	var won := bool(r.get("won", false))
	var mode: String = r.get("mode", Session.MODE_QUICK)
	var root := UITheme.screen_root(self, 8, "volcano" if won else "prison")
	var title := "YOU WIN" if won else "YOU LOSE"
	var col := UITheme.GOLD if won else UITheme.RED
	if bool(r.get("draw", false)):
		title = "DRAW GAME"
		col = UITheme.CYAN
	elif mode == Session.MODE_LOCAL:
		title = "%s WINS" % str(r.get("winner_name", "PLAYER")).to_upper()
		col = UITheme.GOLD
	_title = UITheme.label(title, 32, col)
	_title.add_theme_constant_override("outline_size", 6)
	_title.add_theme_color_override("font_outline_color", UITheme.INK)
	root.add_child(_title)
	var sub := ""
	if mode == Session.MODE_CAMPAIGN:
		sub = "STAGE %d %s" % [int(r.get("level", 1)), "CLEAR" if won else "FAILED - TRY AGAIN"]
	else:
		sub = str(r.get("arena", "")).to_upper()
	if str(r.get("finish", "")) != "" and won:
		sub += "  -  " + str(r["finish"]) + "!"
	if won and int(r.get("stars", 0)) == 3:
		sub += "  -  PERFECT"
	root.add_child(UITheme.label(sub, 8, UITheme.TEXT))
	var body := UITheme.hbox(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var left := UITheme.vbox(4)
	left.custom_minimum_size = Vector2(220, 0)
	var winner_slot := maxi(0, int(r.get("winner", 0)))
	var spr := CharacterPortrait.new()
	spr.mode = "sprite"
	spr.anim = "victory" if won or mode == Session.MODE_LOCAL else "dazed"
	spr.px_scale = 3
	var show_slot := winner_slot
	if not won and mode != Session.MODE_LOCAL:
		show_slot = Net.my_slot if (Session.is_online() and Net.my_slot >= 0) else 0
	spr.char_id = str(Session.fighters[show_slot]["char_id"]) if show_slot < Session.fighters.size() else "rascal"
	spr.custom_minimum_size = Vector2(170, 150)
	left.add_child(spr)
	if mode == Session.MODE_CAMPAIGN and won:
		var stars := StarRow.new()
		stars.px_scale = 2
		stars.custom_minimum_size = Vector2(120, 36)
		stars.stars = 0
		left.add_child(stars)
		_animate_stars(stars, int(r.get("stars", 1)))
	body.add_child(left)
	var right := UITheme.panel("gold")
	right.custom_minimum_size = Vector2(300, 0)
	var cv := UITheme.vbox(4)
	right.add_child(cv)
	cv.add_child(UITheme.label("CHAOS COINS", 16, UITheme.GOLD))
	for line in r.get("coin_lines", []):
		var row := UITheme.hbox(6)
		var a := UITheme.label(str(line[0]).to_upper(), 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(a)
		row.add_child(UITheme.label("+%d" % int(line[1]), 8, UITheme.GOLD))
		cv.add_child(row)
	var tot := UITheme.hbox(6)
	tot.add_child(UITheme.icon("coin"))
	tot.add_child(UITheme.label("TOTAL +%d" % int(r.get("coins", 0)), 16, UITheme.GOLD))
	cv.add_child(tot)
	if int(r.get("unlocked_level", 0)) > 0:
		cv.add_child(UITheme.label("STAGE %d UNLOCKED!" % int(r["unlocked_level"]), 8, UITheme.GREEN))
	if str(r.get("unlocked_character", "")) != "":
		var c := GameDB.get_character(r["unlocked_character"])
		cv.add_child(UITheme.label("NEW FIGHTER: " + c.display_name.to_upper(), 8, UITheme.GREEN))
		AudioManager.play("unlock")
	body.add_child(right)
	var row2 := UITheme.hbox(6)
	root.add_child(row2)
	if mode == Session.MODE_ONLINE:
		if Net.is_active():
			if Net.is_host():
				var re := UITheme.button("REMATCH", "green", Vector2(150, 30))
				re.pressed.connect(func() -> void: Net.back_to_lobby())
				row2.add_child(re)
			else:
				row2.add_child(UITheme.label("WAITING FOR HOST REMATCH...", 8, UITheme.CYAN))
	else:
		var retry := UITheme.button("RETRY", "red", Vector2(120, 30))
		retry.pressed.connect(_retry)
		row2.add_child(retry)
		if mode == Session.MODE_CAMPAIGN:
			var lvl2 := int(r.get("level", 1))
			var nxt := UITheme.button("NEXT STAGE", "green", Vector2(140, 30))
			nxt.disabled = not won or lvl2 >= GameDB.level_count() or not SaveManager.is_level_unlocked(lvl2 + 1)
			nxt.pressed.connect(func() -> void:
				Session.setup_campaign(lvl2 + 1)
				SceneRouter.goto("res://scenes/gameplay/battle.tscn"))
			row2.add_child(nxt)
			var map := UITheme.button("MAP", "blue", Vector2(90, 30))
			map.pressed.connect(func() -> void: SceneRouter.goto("res://scenes/menus/level_select.tscn"))
			row2.add_child(map)
	var menu := UITheme.button("MENU", "steel", Vector2(90, 30))
	menu.pressed.connect(go_back)
	row2.add_child(menu)
	# the victory / defeat theme is already playing and flows into the menu music


func _process(delta: float) -> void:
	_t += delta
	_title.modulate.a = 1.0 if int(_t * 3.0) % 4 != 0 or _t > 2.0 else 0.4


func _animate_stars(sr: StarRow, n: int) -> void:
	for k in n:
		await get_tree().create_timer(0.4).timeout
		if not is_instance_valid(sr):
			return
		sr.stars = k + 1
		sr.pop = 1.4
		sr.queue_redraw()
		AudioManager.play("coin", 1.0 + k * 0.15)
		await get_tree().create_timer(0.12).timeout
		if is_instance_valid(sr):
			sr.pop = 1.0
			sr.queue_redraw()


func _retry() -> void:
	match str(r.get("mode", "")):
		Session.MODE_CAMPAIGN:
			Session.setup_campaign(int(r.get("level", 1)))
		Session.MODE_LOCAL:
			Session.setup_local()
		_:
			Session.setup_quick()
	SceneRouter.goto("res://scenes/gameplay/battle.tscn")


func go_back() -> void:
	if Session.is_online():
		Net.leave()
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
