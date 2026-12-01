class_name ArenaData
extends Resource
## Data for one battlefield. Each arena changes the physics or the map so it
## plays differently (gravity, wind, drag, lava, currents, ricochet walls...).

@export var id: String = ""
@export var display_name: String = "Arena"
@export_multiline var description: String = ""
## Short text shown on level start explaining the special mechanic.
@export var mechanic_text: String = ""

@export_group("Physics")
@export var gravity: float = 600.0       ## px/s^2 (Earth-like = 600)
@export var wind_max: float = 4.0        ## wind strength range shown as 0..10
@export var drag: float = 0.0            ## velocity loss per second (water)
@export var lava_level: float = -1.0     ## world y of lava/plasma, -1 = none
@export var collapse: bool = false       ## steep blasted cliffs crumble
@export var heat_zones: bool = false     ## rising heat columns push shots up
@export var currents: bool = false       ## water streams push shots sideways

@export_group("Map")
@export_enum("hills", "dunes", "volcano", "flat", "craters", "cliffs", "islands", "seabed", "ruins", "city") var terrain_style: String = "hills"
## Obstacle set placed on the map: none, school, prison, vegas, sun.
@export_enum("none", "school", "prison", "vegas", "sun") var obstacle_set: String = "none"

@export_group("Colors")
@export var sky_top: Color = Color(0.3, 0.5, 0.9)
@export var sky_bottom: Color = Color(0.7, 0.85, 1.0)
@export var ground_top: Color = Color(0.4, 0.75, 0.3)
@export var ground_fill: Color = Color(0.45, 0.3, 0.18)
@export var ground_dark: Color = Color(0.3, 0.2, 0.12)
@export var accent: Color = Color(1, 1, 1)
@export var music: String = "battle"
