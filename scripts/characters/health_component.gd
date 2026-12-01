class_name HealthComponent
extends Node
## Reusable health tracker. The Character scene owns one; the battle feeds it
## the simulated HP each frame and it emits signals when damage happens.

signal health_changed(current: float, maximum: float)
signal damaged(amount: float)
signal died

var max_health: float = 100.0
var current: float = 100.0
var dead: bool = false


func setup(maximum: float, value: float) -> void:
	max_health = maxf(1.0, maximum)
	current = value
	dead = current <= 0.0
	health_changed.emit(current, max_health)


## Update from the simulation; emits damaged/died only when something changed.
func sync_to(value: float) -> void:
	if is_equal_approx(value, current):
		return
	var before := current
	current = clampf(value, 0.0, max_health)
	if current < before:
		damaged.emit(before - current)
	health_changed.emit(current, max_health)
	if current <= 0.0 and not dead:
		dead = true
		died.emit()
	elif current > 0.0:
		dead = false


func ratio() -> float:
	return current / max_health
