class_name FighterState
extends RefCounted
## Simulation state of one fighter (no drawing). The Character scene displays it.

var slot: int = 0
var char_id: String = ""
var pos: Vector2 = Vector2.ZERO     # feet position in world space
var vel: Vector2 = Vector2.ZERO
var hp: float = 100.0
var max_hp: float = 100.0
var facing: int = 1                 # 1 = right, -1 = left
var airborne: bool = false
var stuck_turns: int = 0            # Sugar Trap: cannot walk next turn
var special_cooldown: int = 0       # turns until the special is ready again
var fuel: float = 100.0             # walking budget per turn


func center() -> Vector2:
	return pos + DamageCalc.CENTER_OFFSET


func head() -> Vector2:
	return pos + DamageCalc.HEAD_CENTER


func is_down() -> bool:
	return hp <= 0.0


func special_ready() -> bool:
	return special_cooldown <= 0


func copy() -> FighterState:
	var f := FighterState.new()
	f.slot = slot
	f.char_id = char_id
	f.pos = pos
	f.vel = vel
	f.hp = hp
	f.max_hp = max_hp
	f.facing = facing
	f.airborne = airborne
	f.stuck_turns = stuck_turns
	f.special_cooldown = special_cooldown
	f.fuel = fuel
	return f


func to_array() -> Array:
	return [pos.x, pos.y, hp, facing, stuck_turns, special_cooldown]


func from_array(a: Array) -> void:
	pos = Vector2(float(a[0]), float(a[1]))
	hp = float(a[2])
	facing = int(a[3])
	stuck_turns = int(a[4])
	special_cooldown = int(a[5])
	vel = Vector2.ZERO
	airborne = false
