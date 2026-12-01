class_name ObstacleState
extends RefCounted
## A solid object on the map: school desks/lockers, prison steel walls, casino
## slot machines, floating solar platforms.

var kind: String = "desk"
var rect: Rect2
var hp: float = 50.0
var max_hp: float = 50.0
var destructible: bool = true
var bouncy: bool = false     # steel: projectiles ricochet instead of exploding
var coins: int = 0           # Chaos Coins awarded when destroyed
var floating: bool = false   # platforms do not fall when the ground is blasted
var alive: bool = true


static func make(k: String, r: Rect2) -> ObstacleState:
	var o := ObstacleState.new()
	o.kind = k
	o.rect = r
	match k:
		"desk":
			o.hp = 28.0
		"locker":
			o.hp = 55.0
		"metal":
			o.hp = 9999.0
			o.destructible = false
			o.bouncy = true
		"slot":
			o.hp = 22.0
			o.coins = 15
		"platform":
			o.hp = 9999.0
			o.destructible = false
			o.floating = true
	o.max_hp = o.hp
	return o


func copy() -> ObstacleState:
	var o := ObstacleState.new()
	o.kind = kind
	o.rect = rect
	o.hp = hp
	o.max_hp = max_hp
	o.destructible = destructible
	o.bouncy = bouncy
	o.coins = coins
	o.floating = floating
	o.alive = alive
	return o
