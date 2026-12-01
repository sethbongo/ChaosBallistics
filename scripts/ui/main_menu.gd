extends Control
## Main menu (arcade style) with clear OFFLINE / ONLINE mode selection.
## Works with no internet: shows "OFFLINE MODE" instead of an error, and the
## online button explains what is needed.

var _net_badge: Label
var _online_btn: Button
var _check_t := 0.0


func _ready() -> void:
	AudioManager.play_music("menu")
	var root := UITheme.screen_root(self, 8, "vegas")
	var top := UITheme.hbox(8)
	top.add_child(UITheme.label("CHAOS BALLISTICS", 16, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_net_badge = UITheme.label("", 8, UITheme.GREEN)
	top.add_child(_net_badge)
	top.add_child(UITheme.coin_badge())
	root.add_child(top)

	var body := UITheme.hbox(10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# Left: your fighter
	var left := UITheme.vbox(4)
	left.custom_minimum_size = Vector2(170, 0)
	var stage := UITheme.panel("steel")
	var cd := GameDB.get_character(SaveManager.selected_character)
	var show := CharacterPortrait.new()
	show.mode = "sprite"
	show.anim = "idle"
	show.px_scale = 3
	show.char_id = cd.id
	show.skin = SaveManager.equipped_skin
	show.custom_minimum_size = Vector2(150, 170)
	stage.add_child(show)
	left.add_child(stage)
	left.add_child(UITheme.label(cd.display_name.to_upper(), 8, UITheme.TEXT))
	left.add_child(UITheme.label(cd.title, 8, cd.theme_color.lightened(0.3)))
	var stars := UITheme.hbox(4)
	stars.add_child(UITheme.icon("star"))
	stars.add_child(UITheme.label("%d/%d" % [SaveManager.total_stars(), GameDB.level_count() * 3], 8, UITheme.GOLD))
	left.add_child(stars)
	body.add_child(left)

	# Right: modes
	var right := UITheme.vbox(5)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	body.add_child(right)
	var play := UITheme.button("PLAY  >  STAGE %d" % _next_level(), "red", Vector2(0, 40), 16)
	play.pressed.connect(_on_play)
	right.add_child(play)
	right.add_child(UITheme.label("- OFFLINE -  NO INTERNET NEEDED", 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	var off := UITheme.hbox(4)
	for item in [["CAMPAIGN", "res://scenes/menus/level_select.tscn", ""], ["QUICK MATCH", "res://scenes/menus/quick_match.tscn", "quick"],
			["LOCAL VS", "res://scenes/menus/quick_match.tscn", "local"]]:
		var path: String = item[1]
		var mode: String = item[2]
		var b := UITheme.button(item[0], "steel", Vector2(0, 34))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			if mode != "":
				Session.char_select_context = {"mode": mode}
			SceneRouter.goto(path))
		off.add_child(b)
	right.add_child(off)
	right.add_child(UITheme.label("- ONLINE -  TWO PHONES, SAME WI-FI", 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	_online_btn = UITheme.button("ONLINE VERSUS", "blue", Vector2(0, 34))
	_online_btn.pressed.connect(_on_online)
	right.add_child(_online_btn)
	var small := GridContainer.new()
	small.columns = 3
	small.add_theme_constant_override("h_separation", 4)
	small.add_theme_constant_override("v_separation", 4)
	for item in [["FIGHTERS", "res://scenes/menus/character_select.tscn"], ["WEAPONS", "res://scenes/menus/weapons.tscn"],
			["SHOP", "res://scenes/menus/shop.tscn"], ["SETTINGS", "res://scenes/menus/settings.tscn"],
			["HOW TO PLAY", "res://scenes/menus/how_to_play.tscn"], ["CREDITS", "res://scenes/menus/credits.tscn"]]:
		var path2: String = item[1]
		var b2 := UITheme.button(item[0], "steel", Vector2(0, 28))
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.pressed.connect(func() -> void:
			if path2.ends_with("character_select.tscn"):
				Session.char_select_context = {"slot": "main", "return": "res://scenes/menus/main_menu.tscn"}
			SceneRouter.goto(path2))
		small.add_child(b2)
	small.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(small)
	_update_network()
	_claimable_notice()


func _next_level() -> int:
	return clampi(SaveManager.unlocked_levels, 1, GameDB.level_count())


func _on_play() -> void:
	Session.setup_campaign(_next_level())
	SceneRouter.goto("res://scenes/gameplay/battle.tscn")


func _on_online() -> void:
	if not Net.has_network():
		UITheme.message(self, "OFFLINE MODE", "NO NETWORK FOUND.\n\nONLINE VERSUS NEEDS BOTH PHONES ON THE SAME WI-FI OR A PHONE HOTSPOT. CAMPAIGN, QUICK MATCH AND LOCAL VS WORK OFFLINE.")
		return
	SceneRouter.goto("res://scenes/multiplayer/lobby.tscn")


func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 2.0
		_update_network()


func _update_network() -> void:
	if Net.has_network():
		_net_badge.text = "ONLINE READY"
		_net_badge.add_theme_color_override("font_color", UITheme.GREEN)
		_online_btn.text = "ONLINE VERSUS  (LAN)"
	else:
		_net_badge.text = "OFFLINE MODE"
		_net_badge.add_theme_color_override("font_color", UITheme.GOLD)
		_online_btn.text = "ONLINE VERSUS  (NEEDS WI-FI)"


func _claimable_notice() -> void:
	for ch in SaveManager.CHALLENGES:
		if SaveManager.challenge_ready(ch):
			UITheme.toast(self, "CHALLENGE COMPLETE! CLAIM COINS IN THE SHOP", UITheme.GOLD)
			return


func go_back() -> void:
	UITheme.confirm(self, "EXIT GAME?", "YOUR PROGRESS IS SAVED ON THIS DEVICE.", func() -> void: get_tree().quit(), "EXIT")
