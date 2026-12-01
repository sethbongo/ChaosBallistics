class_name ProjectileState
extends RefCounted
## Simulation state of one projectile in flight. Movement rules come from its
## WeaponData; temporary modifiers come from mid-air specials.

var id: int = 0
var owner_slot: int = 0
var weapon: WeaponData
var pos: Vector2
var vel: Vector2
var radius: float = 8.0
var alive: bool = true
var age: int = 0                    # frames since launch
var bounces_left: int = 0
var bounciness: float = 0.6
var ricochets: int = 0              # bounces off steel walls
var launch_dir: float = 1.0         # +1 thrown right, -1 thrown left

# Modifiers set by specials
var damage_mult: float = 1.0
var radius_mult: float = 1.0
var knockback_mult: float = 1.0
var is_child: bool = false          # spawned by a split (cannot use special)
var is_decoy: bool = false          # illusion copy: tiny damage
var special_used: bool = false
var armed: int = WeaponData.Special.NONE   # specials that trigger on impact
var gravity_flip_until: int = -1
var homing_until: int = -1
var dash_until: int = -1
var dash_vel: Vector2 = Vector2.ZERO
var phase_until: int = -1
var chaotic: bool = false           # Ridiculous Ricochet random deflections
var lifetime: int = 60 * 12         # safety: frames before it fizzles
var bounced: bool = false           # for "style shot" detection


func is_phasing() -> bool:
	return age < phase_until
