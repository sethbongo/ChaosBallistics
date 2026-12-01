extends Control
## Settings: sound, separate MUSIC / EFFECTS / VOICE volumes, vibration,
## screen shake, aim guide, turn timer, large text, player name, reset.
## Saved instantly to the device.

var _rows: VBoxContainer


func _ready() -> void:
	var root := UITheme.screen_root(self, 8, "moon")
	root.add_child(UITheme.header("SETTINGS", go_back))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_rows = UITheme.vbox(4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_build()


func _build() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_toggle("SOUND", "sound_on", ["OFF", "ON"])
	_volume("MUSIC VOLUME", "music_volume")
	_volume("EFFECTS VOLUME", "sfx_volume")
	_volume("VOICE VOLUME", "voice_volume")
	_toggle("VIBRATION", "vibration", ["OFF", "ON"])
	_toggle("SCREEN SHAKE", "screen_shake", ["OFF", "ON"])
	_cycle("AIM GUIDE (TRAJECTORY DOTS)", "aim_guide", ["OFF", "SHORT", "LONG"])
	_toggle("TURN TIMER (OFFLINE)", "turn_timer", ["OFF", "30 S"])
	_toggle("LARGE TEXT", "large_text", ["OFF", "ON"])
	var name_row := _row("PLAYER NAME")
	var le := LineEdit.new()
	le.text = str(SaveManager.get_setting("player_name"))
	le.max_length = 12
	le.custom_minimum_size = Vector2(150, 26)
	le.text_changed.connect(func(t: String) -> void:
		SaveManager.set_setting("player_name", t.strip_edges() if t.strip_edges() != "" else "Player"))
	name_row.add_child(le)
	var reset_row := _row("RESET ALL PROGRESS")
	var rb := UITheme.button("RESET", "red", Vector2(110, 26))
	rb.pressed.connect(func() -> void:
		UITheme.confirm(self, "RESET?", "DELETES STAGES, STARS, COINS, FIGHTERS AND COSMETICS ON THIS DEVICE.", func() -> void:
			SaveManager.reset_progress()
			AudioManager.apply_settings()
			UITheme.toast(self, "PROGRESS RESET", UITheme.RED)
			_build(), "RESET"))
	reset_row.add_child(rb)
	_rows.add_child(UITheme.body("PROGRESS IS SAVED IN THE APP'S PRIVATE STORAGE (USER://SAVE.CFG) AND WORKS FULLY OFFLINE.", 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER))


func _row(title: String) -> HBoxContainer:
	var p := UITheme.panel("steel")
	var h := UITheme.hbox(6)
	var l := UITheme.label(title, 8, UITheme.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	p.add_child(h)
	_rows.add_child(p)
	return h


func _toggle(title: String, key: String, labels: Array) -> void:
	var h := _row(title)
	var on := bool(SaveManager.get_setting(key))
	var b := UITheme.button(labels[1] if on else labels[0], "green" if on else "steel", Vector2(110, 26))
	b.pressed.connect(func() -> void:
		var v := not bool(SaveManager.get_setting(key))
		SaveManager.set_setting(key, v)
		b.text = labels[1] if v else labels[0]
		UITheme.restyle(b, "green" if v else "steel")
		AudioManager.apply_settings()
		if key == "vibration" and v:
			AudioManager.vibrate(60))
	h.add_child(b)


func _cycle(title: String, key: String, labels: Array) -> void:
	var h := _row(title)
	var b := UITheme.button(labels[int(SaveManager.get_setting(key))], "blue", Vector2(110, 26))
	b.pressed.connect(func() -> void:
		var v := (int(SaveManager.get_setting(key)) + 1) % labels.size()
		SaveManager.set_setting(key, v)
		b.text = labels[v])
	h.add_child(b)


func _volume(title: String, key: String) -> void:
	var h := _row(title)
	var meter := HealthBar.new()
	meter.segmented = true
	meter.fill_color = Color("f2b632")
	meter.custom_minimum_size = Vector2(84, 12)
	var set_val := func(d: int) -> void:
		var v := clampf(snappedf(float(SaveManager.get_setting(key)) + d * 0.1, 0.1), 0.0, 1.0)
		SaveManager.set_setting(key, v)
		meter.set_values(v * 10.0, 10.0)
		AudioManager.apply_settings()
		if d != 0:
			if key == "voice_volume":
				AudioManager.play_voice("voice_attack")
			else:
				AudioManager.play("ui_click")
	var minus := UITheme.button("-", "steel", Vector2(30, 26), 16)
	minus.pressed.connect(func() -> void: set_val.call(-1))
	var plus := UITheme.button("+", "steel", Vector2(30, 26), 16)
	plus.pressed.connect(func() -> void: set_val.call(1))
	h.add_child(minus)
	h.add_child(meter)
	h.add_child(plus)
	set_val.call(0)


func go_back() -> void:
	SceneRouter.goto("res://scenes/menus/main_menu.tscn")
