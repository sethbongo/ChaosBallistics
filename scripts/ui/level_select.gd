extends Control
## World-tour stage select. Stage n+1 stays locked (padlock, cannot be opened)
## until stage n is cleared. Cleared stages show their best stars.

var _brief: Control


func _ready() -> void:
	var root := UITheme.screen_root(self, 8, "desert")
	root.add_child(UITheme.header("WORLD TOUR", go_back))
	root.add_child(UITheme.label("CLEAR A STAGE TO UNLOCK THE NEXT. KEEP YOUR HP HIGH FOR STARS!", 8, UITheme.DIM))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var c := CenterContainer.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(grid)
	root.add_child(c)
	for lvl in range(1, GameDB.level_count() + 1):
		grid.add_child(_card(lvl))


static func thumbnail(arena_id: String, w: int = 104, h: int = 52) -> Texture2D:
	var bg: Texture2D = UITheme.tex("res://assets/terrain/%s_bg.png" % arena_id)
	if bg == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = bg
	at.region = Rect2(520 - w / 2, 262 - h, w, h)
	return at


func _card(level: int) -> Control:
	var info := GameDB.level_info(level)
	var arena := GameDB.get_arena(info["arena"])
	var unlocked := SaveManager.is_level_unlocked(level)
	var done := SaveManager.is_level_completed(level)
	var b := Button.new()
	b.custom_minimum_size = Vector2(112, 104)
	b.focus_mode = Control.FOCUS_NONE
	UITheme.restyle(b, "gold" if (unlocked and not done) else "steel")
	b.disabled = not unlocked
	var v := UITheme.vbox(2)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(UITheme.margin(v, 4, 4, 4, 4))
	(v.get_parent() as Control).set_anchors_preset(Control.PRESET_FULL_RECT)
	(v.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb := TextureRect.new()
	thumb.texture = thumbnail(arena.id)
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	thumb.custom_minimum_size = Vector2(104, 52)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		thumb.modulate = Color(0.25, 0.22, 0.3)
		var lock := UITheme.icon("lock", 2)
		lock.set_anchors_preset(Control.PRESET_FULL_RECT)
		thumb.add_child(lock)
	v.add_child(thumb)
	v.add_child(UITheme.label("STAGE %d" % level, 8, UITheme.GOLD if unlocked else UITheme.DIM))
	var nm := UITheme.label(arena.display_name.to_upper(), 8, UITheme.TEXT if unlocked else UITheme.MUTED)
	nm.clip_text = true
	v.add_child(nm)
	if done:
		var sr := StarRow.new()
		sr.stars = SaveManager.get_stars(level)
		sr.custom_minimum_size = Vector2(60, 16)
		v.add_child(sr)
	else:
		v.add_child(UITheme.label("NEW!" if unlocked else "LOCKED", 8, UITheme.RED if unlocked else UITheme.MUTED))
	if unlocked:
		b.pressed.connect(_open_brief.bind(level))
	return b


func _open_brief(level: int) -> void:
	if _brief:
		_brief.queue_free()
	var info := GameDB.level_info(level)
	var arena := GameDB.get_arena(info["arena"])
	var enemy := GameDB.get_character(info["enemy"])
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_brief = dim
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var v := UITheme.vbox(5)
	center.add_child(v)
	v.add_child(UITheme.label("STAGE %d - %s" % [level, arena.display_name.to_upper()], 16, UITheme.GOLD))
	var row := UITheme.hbox(8)
	v.add_child(row)
	var you := UITheme.vbox(3)
	var yp := CharacterPortrait.new()
	yp.char_id = SaveManager.selected_character
	yp.px_scale = 2
	yp.custom_minimum_size = Vector2(128, 128)
	var yf := UITheme.panel("steel")
	yf.add_child(yp)
	you.add_child(yf)
	var change := UITheme.button("CHANGE", "blue", Vector2(110, 26))
	change.pressed.connect(func() -> void:
		Session.char_select_context = {"slot": "main", "return": "res://scenes/menus/level_select.tscn"}
		SceneRouter.goto("res://scenes/menus/character_select.tscn"))
	you.add_child(change)
	row.add_child(you)
	var mid := UITheme.vbox(5)
	mid.custom_minimum_size = Vector2(200, 0)
	var vs := UITheme.label("VS", 32, UITheme.RED)
	vs.add_theme_constant_override("outline_size", 6)
	vs.add_theme_color_override("font_outline_color", UITheme.INK)
	mid.add_child(vs)
	var goal := UITheme.body(str(info["goal"]).to_upper(), 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	goal.custom_minimum_size = Vector2(200, 0)
	mid.add_child(goal)
	var mech := UITheme.body(arena.mechanic_text.to_upper(), 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	mech.custom_minimum_size = Vector2(200, 0)
	mid.add_child(mech)
	mid.add_child(UITheme.label("CPU %s  HP %d" % [GameDB.AI_NAMES[int(info["ai"])], int(info["enemy_hp"])], 8, UITheme.DIM))
	mid.add_child(UITheme.label("REWARD %d COINS" % int(info["reward"]), 8, UITheme.GOLD))
	if enemy.unlock_level == level and not SaveManager.is_character_unlocked(enemy.id):
		mid.add_child(UITheme.label("WIN TO UNLOCK " + enemy.display_name.to_upper(), 8, UITheme.GREEN))
	row.add_child(mid)
	var foe := UITheme.vbox(3)
	var ep := CharacterPortrait.new()
	ep.char_id = enemy.id
	ep.flipped = true
	ep.px_scale = 2
	ep.custom_minimum_size = Vector2(128, 128)
	var ef := UITheme.panel("red")
	ef.add_child(ep)
	foe.add_child(ef)
	foe.add_child(UITheme.label(enemy.display_name.to_upper(), 8, UITheme.RED))
	row.add_child(foe)
	var btns := UITheme.hbox(8)
	var cancel := UITheme.button("BACK", "steel", Vector2(110, 30))
	cancel.pressed.connect(func() -> void:
		dim.queue_free()
		_brief = null)
	var start := UITheme.button("FIGHT!", "red", Vector2(160, 30), 16)
	start.pressed.connect(func() -> void:
		Session.setup_campaign(level)
		SceneRouter.goto("res://scenes/gameplay/battle.tscn"))
	btns.add_child(cancel)
	btns.add_child(start)
	v.add_child(btns)


func go_back() -> void:
	if _brief:
		_brief.queue_free()
		_brief = null
		return
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
