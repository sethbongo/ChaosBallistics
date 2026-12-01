extends Control
## Weapon codex: every projectile sprite with its stats and mid-air special.


func _ready() -> void:
	var root := UITheme.screen_root(self, 8, "mars")
	root.add_child(UITheme.header("WEAPONS", go_back))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := UITheme.vbox(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	list.add_child(UITheme.label("SHARED - EVERY FIGHTER CARRIES THESE", 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	for id in GameDB.SHARED_WEAPON_IDS:
		list.add_child(_row(GameDB.get_weapon(id), "ALL"))
	list.add_child(UITheme.label("SIGNATURE - TAP IN FLIGHT FOR THE SPECIAL", 8, UITheme.CYAN, HORIZONTAL_ALIGNMENT_LEFT))
	for cid in GameDB.CHARACTER_IDS:
		var c := GameDB.get_character(cid)
		list.add_child(_row(c.weapon, c.display_name.to_upper()))


func _row(w: WeaponData, owner: String) -> Control:
	var p := UITheme.panel("steel")
	var h := UITheme.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var icon := WeaponIcon.new()
	icon.weapon = w
	icon.px_scale = 2
	icon.custom_minimum_size = Vector2(48, 48)
	h.add_child(icon)
	var v := UITheme.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.add_child(UITheme.label(w.display_name.to_upper() + "  (" + owner + ")", 8, UITheme.GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(UITheme.body(w.description.to_upper(), 8, UITheme.TEXT))
	if w.has_special():
		v.add_child(UITheme.body("SP " + w.special_name.to_upper() + ": " + w.special_description.to_upper(), 8, UITheme.CYAN))
	h.add_child(v)
	var stats := UITheme.vbox(2)
	stats.custom_minimum_size = Vector2(150, 0)
	stats.add_child(_stat("DMG", w.damage / 45.0, Color("e8302a")))
	stats.add_child(_stat("BLAST", w.explosion_radius / 70.0, Color("f2b632")))
	stats.add_child(_stat("PUSH", w.knockback / 500.0, Color("4a8cf0")))
	stats.add_child(UITheme.label("%s  BOUNCE %d" % [w.trajectory_label().to_upper(), w.bounce_count], 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_LEFT))
	h.add_child(stats)
	p.add_child(h)
	return p


func _stat(stat_name: String, ratio: float, col: Color) -> Control:
	var h := UITheme.hbox(4)
	var l := UITheme.label(stat_name, 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(44, 0)
	h.add_child(l)
	var bar := HealthBar.new()
	bar.segmented = true
	bar.fill_color = col
	bar.low_color = col
	bar.custom_minimum_size = Vector2(100, 10)
	bar.set_values(clampf(ratio, 0.05, 1.0) * 100.0, 100.0)
	h.add_child(bar)
	return h


func go_back() -> void:
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
