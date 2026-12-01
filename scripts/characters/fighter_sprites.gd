class_name FighterSprites
extends RefCounted
## Access to the pixel-art fighter sprite sheets made by tools/pixel_art/fighters.py.
## Each sheet holds 34 frames of 56x56 px (8 per row) with the feet at (28, 52).

const FRAME := Vector2(56, 56)
const ORIGIN := Vector2(28, 52)
const COLS := 8
const PIXEL := 2.5        # world units per art pixel (camera shows 1 art px = 1 screen px)

## anim -> [first frame, frame count, seconds per frame, loops]
const ANIMS := {
	"idle": [0, 4, 0.2, true],
	"walk": [4, 4, 0.11, true],
	"aim": [8, 5, 1.0, false],
	"throw": [13, 3, 0.08, false],
	"hit": [16, 2, 0.12, false],
	"headshot": [18, 2, 0.14, false],
	"air": [20, 2, 0.1, true],
	"victory": [22, 4, 0.16, true],
	"defeat": [26, 4, 0.13, false],
	"dazed": [30, 2, 0.3, true],
	"special": [32, 2, 0.08, true],
}
const SKINS := {"default": 0, "gold": 1, "shadow": 2, "neon": 3}
const SHADER := preload("res://assets/shaders/fighter.gdshader")

static var _sheets: Dictionary = {}
static var _portraits: Dictionary = {}


static func sheet(id: String) -> Texture2D:
	if not _sheets.has(id):
		var path := "res://assets/characters/%s_sheet.png" % id
		_sheets[id] = load(path) if ResourceLoader.exists(path) else null
	return _sheets[id]


static func portrait(id: String) -> Texture2D:
	if not _portraits.has(id):
		var path := "res://assets/characters/%s_portrait.png" % id
		_portraits[id] = load(path) if ResourceLoader.exists(path) else null
	return _portraits[id]


static func region(index: int) -> Rect2:
	return Rect2(Vector2(index % COLS, index / COLS) * FRAME, FRAME)


## Frame index for an animation after `t` seconds.
static func frame_at(anim: String, t: float) -> int:
	var a: Array = ANIMS.get(anim, ANIMS["idle"])
	var n: int = a[1]
	var k := int(t / float(a[2]))
	if bool(a[3]):
		k = k % n
	else:
		k = mini(k, n - 1)
	return int(a[0]) + k


## Aim frame (5 poses from 0 to 90 degrees above the facing direction).
static func aim_frame(local_angle_deg: float) -> int:
	var i := clampi(int(round(clampf(local_angle_deg, 0.0, 90.0) / 22.5)), 0, 4)
	return int(ANIMS["aim"][0]) + i


static func make_material(skin: String = "default") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("mode", SKINS.get(skin, 0))
	return m
