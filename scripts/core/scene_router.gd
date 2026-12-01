extends CanvasLayer
## SceneRouter (autoload): fades between scenes and routes the Android back
## button / gesture to the current screen's `go_back()` method.

const MAIN_MENU := "res://scenes/menus/main_menu.tscn"

var _fade: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.03, 0.1, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func goto(path: String) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.18)
	await tw.finished
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Cannot open scene " + path)
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.22)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var scene := get_tree().current_scene
		if scene and scene.has_method("go_back"):
			scene.go_back()
		elif scene and scene.scene_file_path != MAIN_MENU:
			goto(MAIN_MENU)
