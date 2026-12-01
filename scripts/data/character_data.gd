class_name CharacterData
extends Resource
## Data for one playable fighter. The Character scene reads this to decide how
## to draw, animate and sound; the battle reads `weapon` for the signature shot.

@export var id: String = ""
@export var display_name: String = "Fighter"
@export var title: String = "THE FIGHTER"
@export var inspiration: String = ""
@export_multiline var personality: String = ""
@export var theme_color: Color = Color.WHITE

@export_group("Combat")
@export var weapon: WeaponData
@export var max_hp: int = 100

@export_group("Unlocking")
## 0 = unlocked from the start. Otherwise unlocked by clearing this campaign level...
@export var unlock_level: int = 0
## ...or by buying it with Chaos Coins (0 = cannot be bought).
@export var unlock_cost: int = 0

@export_group("Look")
## Costume parameters read by tools/pixel_art/fighters.py to draw the sprites.
@export var look: Dictionary = {}
@export_enum("bob", "float", "sway", "bounce", "stomp") var idle_style: String = "bob"
@export_enum("jump", "spin", "flex", "dance", "laugh") var victory_style: String = "jump"
@export_enum("topple", "faint", "poof") var defeat_style: String = "topple"

@export_group("Voice")
@export var voice_pitch: float = 1.0
@export var quote_attack: String = ""
@export var quote_victory: String = ""
@export var quote_defeat: String = ""


func is_default_unlocked() -> bool:
	return unlock_level == 0 and unlock_cost == 0
