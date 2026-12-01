class_name WeaponData
extends Resource
## Data for one projectile type. Every weapon in the game (signature or shared)
## is a WeaponData resource, so balancing is done in the Inspector / .tres files
## instead of in code.

## How the projectile moves through the air.
enum Trajectory {
	BALLISTIC,  ## normal arc
	STRAIGHT,   ## fast, light gravity: precision / headshot weapons
	HEAVY,      ## slow, heavy gravity, big knockback
	BOUNCING,   ## bounces off terrain before exploding
	BOOMERANG,  ## constantly pulled back toward the thrower
	FLOATY,     ## light and very wind-sensitive
}

## Mid-air special ability, activated by tapping the screen during flight.
enum Special {
	NONE,
	SPLIT3,          ## splits into three projectiles
	CHAIN_LIGHTNING, ## lightning jumps to a nearby enemy
	RECALL,          ## reverses direction
	MIRROR,          ## spawns two illusion copies
	HOMING,          ## steers toward the enemy for a moment
	RAGE,            ## arms a much bigger explosion
	TRANSMUTE,       ## impact raises terrain instead of digging a crater
	GRAVITY_FLIP,    ## gravity reverses for a moment
	RICOCHET,        ## gains extra chaotic bounces
	BUBBLES,         ## releases floating bubble mines
	HEROIC_BOUNCE,   ## next bounce rebounds straight at the enemy
	STRETCH_DASH,    ## shoots forward in a straight line, then snaps back
	STICKY,          ## leaves a sugar trap that stops the enemy moving
	SHOCKWAVE,       ## horizontal sonic wave pushes enemies away
	POWER_THROW,     ## massive speed + damage boost
	TIDAL_PULL,      ## impact vortex pulls enemies inward
	PHASE,           ## turns invisible and passes through terrain
	SPLIT3_BOUNCE,   ## splits into three bouncing blades
}

@export var id: String = ""
@export var display_name: String = "Weapon"
@export_multiline var description: String = ""

@export_group("Damage")
@export var damage: float = 30.0
@export var explosion_radius: float = 50.0
@export var knockback: float = 250.0
@export var crater_scale: float = 1.0

@export_group("Flight")
@export var trajectory_type: Trajectory = Trajectory.BALLISTIC
@export var speed: float = 1000.0          ## launch speed (px/s) at 100% power
@export var gravity_modifier: float = 1.0  ## multiplies the arena gravity
@export var wind_factor: float = 1.0       ## how strongly wind pushes it
@export var bounce_count: int = 0
@export var bounciness: float = 0.6        ## speed kept after a bounce (0..1)

@export_group("Special")
@export var special_effect: Special = Special.NONE
@export var special_name: String = ""
@export_multiline var special_description: String = ""

@export_group("Look & Sound")
@export var shape: String = "bomb"
@export var size: float = 10.0
@export var color: Color = Color.WHITE
@export var trail_color: Color = Color(1, 1, 1, 0.5)
@export var spin: bool = false
@export var sound: String = "shot_light"


func has_special() -> bool:
	return special_effect != Special.NONE


func trajectory_label() -> String:
	return ["Arc", "Straight", "Heavy", "Bouncing", "Boomerang", "Floaty"][trajectory_type]
