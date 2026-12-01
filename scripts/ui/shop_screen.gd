extends Control
## Chaos Coin shop: projectile trails, fighter palette skins, and challenges
## that pay out coins. Everything is earned in-game - no real-money purchases.

var _content: VBoxContainer
var _tab := "trail"
var _tabs: Dictionary = {}


func _ready() -> void:
	var root := UITheme.screen_root(self, 8, "vegas")
	root.add_child(UITheme.header("SHOP", go_back))
	var tabs := UITheme.hbox(4)
	for t in [["trail", "TRAILS"], ["skin", "SKINS"], ["challenges", "CHALLENGES"]]:
		var key: String = t[0]
		var b := UITheme.button(t[1], "steel", Vector2(130, 26))
		b.pressed.connect(func() -> void:
			_tab = key
			_refresh())
		tabs.add_child(b)
		_tabs[key] = b
	root.add_child(tabs)
	root.add_child(UITheme.label("EARNED WITH CHAOS COINS. NO REAL MONEY, EVER.", 8, UITheme.DIM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_content = UITheme.vbox(4)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)
	_refresh()


func _refresh() -> void:
	for k in _tabs:
		UITheme.restyle(_tabs[k], "gold" if k == _tab else "steel")
	for c in _content.get_children():
		c.queue_free()
	if _tab == "challenges":
		for ch in SaveManager.CHALLENGES:
			_content.add_child(_challenge_row(ch))
		return
	var table: Dictionary = SaveManager.TRAILS if _tab == "trail" else SaveManager.SKINS
	for id in table:
		_content.add_child(_item_row(_tab, id, table[id]))


func _item_row(kind: String, id: String, item: Dictionary) -> Control:
	var p := UITheme.panel("steel")
	var h := UITheme.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	if kind == "skin":
		var pr := CharacterPortrait.new()
		pr.mode = "sprite"
		pr.px_scale = 1
		pr.char_id = SaveManager.selected_character
		pr.skin = id
		pr.custom_minimum_size = Vector2(48, 52)
		h.add_child(pr)
	else:
		var sw := TrailSwatch.new()
		sw.color = item["color"]
		sw.rainbow = id == "rainbow"
		sw.custom_minimum_size = Vector2(48, 24)
		h.add_child(sw)
	var name_l := UITheme.label(str(item["name"]).to_upper(), 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name_l)
	var owned: bool = (SaveManager.owned_trails if kind == "trail" else SaveManager.owned_skins).has(id)
	var equipped: bool = (SaveManager.equipped_trail if kind == "trail" else SaveManager.equipped_skin) == id
	var b: Button
	if equipped:
		b = UITheme.button("EQUIPPED", "steel", Vector2(120, 28))
		b.disabled = true
	elif owned:
		b = UITheme.button("EQUIP", "green", Vector2(120, 28))
		b.pressed.connect(func() -> void:
			SaveManager.equip_cosmetic(kind, id)
			_refresh())
	else:
		b = UITheme.button("BUY %d" % int(item["cost"]), "gold", Vector2(120, 28))
		b.disabled = SaveManager.coins < int(item["cost"])
		b.pressed.connect(func() -> void:
			if SaveManager.buy_cosmetic(kind, id):
				AudioManager.play("unlock")
				SaveManager.equip_cosmetic(kind, id)
				UITheme.toast(self, "UNLOCKED " + str(item["name"]).to_upper(), UITheme.GREEN)
			_refresh())
	h.add_child(b)
	p.add_child(h)
	return p


func _challenge_row(ch: Dictionary) -> Control:
	var p := UITheme.panel("steel")
	var h := UITheme.hbox(8)
	var v := UITheme.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UITheme.label(str(ch["name"]).to_upper(), 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT))
	var prog := mini(SaveManager.get_stat(ch["stat"]), int(ch["goal"]))
	var bar := HealthBar.new()
	bar.fill_color = Color("4adc78")
	bar.custom_minimum_size = Vector2(220, 10)
	bar.set_values(float(prog), float(ch["goal"]))
	v.add_child(bar)
	v.add_child(UITheme.label("%d/%d   REWARD %d" % [prog, int(ch["goal"]), int(ch["reward"])], 8, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	h.add_child(v)
	var b: Button
	if SaveManager.claimed_challenges.has(ch["id"]):
		b = UITheme.button("CLAIMED", "steel", Vector2(110, 28))
		b.disabled = true
	elif SaveManager.challenge_ready(ch):
		b = UITheme.button("CLAIM!", "green", Vector2(110, 28))
		b.pressed.connect(func() -> void:
			var got := SaveManager.claim_challenge(ch["id"])
			if got > 0:
				AudioManager.play("coin")
				UITheme.toast(self, "+%d COINS!" % got, UITheme.GOLD)
			_refresh())
	else:
		b = UITheme.button("IN PROGRESS", "steel", Vector2(110, 28))
		b.disabled = true
	h.add_child(b)
	p.add_child(h)
	return p


func go_back() -> void:
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")


class TrailSwatch extends Control:
	var color := Color.WHITE
	var rainbow := false
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for i in 12:
			var k := float(i) / 12.0
			var c := color
			if rainbow:
				c = Color.from_hsv(fmod(_t * 0.5 + k, 1.0), 0.85, 1.0)
			c.a = 0.3 + 0.7 * k
			var s := 1.0 + floorf(k * 3.0)
			draw_rect(Rect2(floorf(k * size.x), floorf(size.y * 0.5 - s * 0.5), s, s), c)
