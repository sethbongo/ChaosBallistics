class_name BattleCamera
extends Camera2D
## Pixel-perfect battle camera. The zoom is fixed at 0.4 so one art pixel
## (2.5 world units) is exactly one screen pixel of the 640x360 viewport:
## consistent pixel density on every phone. Wider/taller screens simply show
## more of the stage around the 1600x900 battlefield. Shake moves in whole pixels.

const ZOOM := 0.4
const PX := 2.5
const CENTER := Vector2(800, 450)

var _shake := 0.0


func _ready() -> void:
	zoom = Vector2(ZOOM, ZOOM)
	position = CENTER


func fit() -> void:
	zoom = Vector2(ZOOM, ZOOM)
	position = CENTER


func shake(amount: float) -> void:
	if not bool(SaveManager.get_setting("screen_shake")):
		return
	_shake = minf(_shake + amount, 30.0)


func _process(delta: float) -> void:
	if _shake > 1.0:
		var o := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
		offset = (o / PX).round() * PX
		_shake = lerpf(_shake, 0.0, 12.0 * delta)
	else:
		offset = Vector2.ZERO
