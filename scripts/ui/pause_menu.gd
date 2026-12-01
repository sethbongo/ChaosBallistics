class_name PauseMenu
extends Control
## Pause overlay: Resume, Restart, Sound on/off, Quit to menu.
## Offline the game really pauses (get_tree().paused); online it is only an
## overlay because the opponent keeps playing.

signal resumed
signal restart_requested
signal quit_requested

var allow_restart := true
var _sound_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := UITheme.panel("gold")
	center.add_child(p)
	var v := UITheme.vbox(6)
	p.add_child(UITheme.margin(v, 10, 6, 10, 6))
	v.add_child(UITheme.label("PAUSE", 16, UITheme.GOLD))
	var resume := UITheme.button("RESUME", "green", Vector2(200, 30))
	resume.pressed.connect(func() -> void: resumed.emit())
	v.add_child(resume)
	if allow_restart:
		var restart := UITheme.button("RESTART", "red", Vector2(200, 30))
		restart.pressed.connect(func() -> void: restart_requested.emit())
		v.add_child(restart)
	_sound_btn = UITheme.button("", "blue", Vector2(200, 30))
	_sound_btn.pressed.connect(_toggle_sound)
	v.add_child(_sound_btn)
	_refresh_sound()
	var help := UITheme.body("DRAG BACK + RELEASE TO FIRE.\nTAP IN FLIGHT FOR SPECIAL.\nREMEMBER YOUR SHOT!", 8, UITheme.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	help.custom_minimum_size = Vector2(200, 0)
	v.add_child(help)
	var quit := UITheme.button("QUIT TO MENU", "steel", Vector2(200, 30))
	quit.pressed.connect(func() -> void:
		UITheme.confirm(self, "QUIT MATCH?", "PROGRESS IN THIS MATCH WILL BE LOST.", func() -> void: quit_requested.emit(), "QUIT"))
	v.add_child(quit)


func _toggle_sound() -> void:
	SaveManager.set_setting("sound_on", not bool(SaveManager.get_setting("sound_on")))
	AudioManager.apply_settings()
	_refresh_sound()


func _refresh_sound() -> void:
	_sound_btn.text = "SOUND: ON" if bool(SaveManager.get_setting("sound_on")) else "SOUND: OFF"
