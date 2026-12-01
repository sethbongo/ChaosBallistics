class_name Character
extends Node2D
## Reusable fighter scene: shows a FighterState from the simulation using the
## fighter's pixel-art sprite sheet (frame-by-frame animation, no tweening),
## palette skins, hit flashes and hit-stop.

var data: CharacterData
var state: FighterState
var skin: String = "default"
var anim: String = "idle"
var anim_t: float = 0.0
var aim_angle: float = 0.8          # radians, world space (0 = right, PI/2 = up)
var flash: float = 0.0
var locked_anim: bool = false       # victory / defeat / dazed stay until match end
var frozen: float = 0.0             # hit-stop: animation pauses briefly on big hits
var _tex: Texture2D
var _mat: ShaderMaterial
var _t: float = 0.0

@onready var health: HealthComponent = $Health


func setup(fs: FighterState, cd: CharacterData, skin_id: String) -> void:
	state = fs
	data = cd
	skin = skin_id
	position = fs.pos
	_tex = FighterSprites.sheet(cd.id)
	_mat = FighterSprites.make_material(skin_id)
	material = _mat
	_t = randf() * 2.0
	anim_t = randf() * 0.8
	health.setup(fs.max_hp, fs.hp)
	health.damaged.connect(_on_damaged)


func play(a: String, lock: bool = false) -> void:
	if locked_anim and not lock:
		return
	if a == anim and not lock and FighterSprites.ANIMS.has(a) and bool(FighterSprites.ANIMS[a][3]):
		return
	anim = a
	anim_t = 0.0
	locked_anim = lock


func unlock_anim() -> void:
	locked_anim = false
	play("idle")


func hit_reaction(headshot: bool) -> void:
	flash = 1.0
	frozen = 0.1 if headshot else 0.06
	if not locked_anim:
		play("headshot" if headshot else "hit")


func _on_damaged(_amount: float) -> void:
	flash = maxf(flash, 0.8)
	if not locked_anim and anim not in ["hit", "headshot"]:
		play("hit")
	AudioManager.play_voice("voice_hurt", data.voice_pitch)


func _process(delta: float) -> void:
	if state == null:
		return
	position = state.pos
	health.sync_to(state.hp)
	if frozen > 0.0:
		frozen -= delta
	else:
		_t += delta
		anim_t += delta
	if not locked_anim:
		if state.airborne and anim != "air":
			play("air")
		elif not state.airborne and anim == "air":
			play("idle")
		elif anim in ["throw", "hit", "headshot", "special"] and anim_t > 0.5:
			play("idle")
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 6.0)
	if _mat:
		# blink-style flash (whole frames), like an arcade hit flash
		_mat.set_shader_parameter("flash", 1.0 if flash > 0.5 else (0.45 if flash > 0.15 else 0.0))
	queue_redraw()


func _draw() -> void:
	if _tex == null or state == null:
		return
	if state.stuck_turns > 0:
		_draw_syrup()
	var idx: int
	if anim == "aim":
		var local := rad_to_deg(aim_angle) if state.facing > 0 else 180.0 - rad_to_deg(aim_angle)
		idx = FighterSprites.aim_frame(local)
	else:
		idx = FighterSprites.frame_at(anim, anim_t)
	var p := FighterSprites.PIXEL
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(p * state.facing, p))
	draw_texture_rect_region(_tex, Rect2(-FighterSprites.ORIGIN, FighterSprites.FRAME), FighterSprites.region(idx))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_syrup() -> void:
	var p := FighterSprites.PIXEL
	for i in range(-7, 8):
		var hgt := 1 + int(abs(sin(i * 1.7 + _t * 3.0)) * 2.0)
		draw_rect(Rect2(i * p * 2.0, -hgt * p, p * 2.0, hgt * p), Color(1.0, 0.45, 0.7, 0.9))
