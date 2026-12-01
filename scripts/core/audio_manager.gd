extends Node
## AudioManager (autoload): music, sound effects and voices on separate audio
## buses ("Music", "SFX", "Voice"), each with its own volume setting.
##
##  * Music crossfades smoothly between tracks (menu -> battle -> victory).
##  * Looping tracks loop seamlessly (loop points are stored in the WAV files).
##  * One-shot themes (victory / defeat) play once, then the next track fades in.
##  * Music is mixed under gameplay and ducks briefly on big impacts.
##  * Effects use a small pool of players, so explosions never allocate nodes.

const SFX_DIR := "res://assets/audio/"
const POOL_SIZE := 12
const VOICE_POOL := 3
const FADE := 0.8
const MUSIC_BASE_DB := -6.0

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _music_name := ""
var _pool: Array[AudioStreamPlayer] = []
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _next_voice := 0
var _cache: Dictionary = {}
var _fade_tween: Tween
var _duck := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_active = _music_a
	for i in POOL_SIZE:
		_pool.append(_make_player("SFX"))
	for i in VOICE_POOL:
		_voices.append(_make_player("Voice"))
	apply_settings()


func _make_player(bus_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus_name
	add_child(p)
	return p


func _stream(sound_name: String) -> AudioStream:
	if _cache.has(sound_name):
		return _cache[sound_name]
	var path := SFX_DIR + sound_name + ".wav"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_cache[sound_name] = s
	return s


func sound_on() -> bool:
	return bool(SaveManager.get_setting("sound_on"))


func _vol_db(key: String) -> float:
	return linear_to_db(maxf(0.0001, float(SaveManager.get_setting(key))))


func apply_settings() -> void:
	var on := sound_on()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not on)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _vol_db("music_volume") + MUSIC_BASE_DB)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), _vol_db("sfx_volume"))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Voice"), _vol_db("voice_volume"))


## Crossfade to a music track ("menu", "battle", "boss", "victory", "defeat").
## Victory/defeat are one-shots; `then` names the track that follows them.
func play_music(track: String, then: String = "") -> void:
	if track == _music_name and _active.playing:
		return
	var s := _stream("music_" + track)
	_music_name = track
	var old := _active
	var nxt := _music_b if _active == _music_a else _music_a
	_active = nxt
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	if s == null:
		old.stop()
		return
	nxt.stream = s
	nxt.volume_db = -40.0
	nxt.play()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(nxt, "volume_db", 0.0, FADE)
	if old.playing:
		_fade_tween.tween_property(old, "volume_db", -40.0, FADE)
		_fade_tween.chain().tween_callback(old.stop)
	if then != "":
		var dur := s.get_length()
		get_tree().create_timer(maxf(0.5, dur - 0.3)).timeout.connect(func() -> void:
			if _music_name == track:
				play_music(then))


func stop_music() -> void:
	_music_name = ""
	_music_a.stop()
	_music_b.stop()


## One-shot sound effect. pitch lets fighters share a sound with their own voice.
func play(sound_name: String, pitch: float = 1.0, volume: float = 1.0) -> void:
	var s := _stream(sound_name)
	if s == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = s
	p.pitch_scale = clampf(pitch * randf_range(0.97, 1.03), 0.3, 3.0)
	p.volume_db = linear_to_db(maxf(0.001, volume))
	p.play()
	if sound_name in ["explosion_big", "headshot", "finish", "ko"]:
		duck(0.5)


## Character voice line on the Voice bus.
func play_voice(sound_name: String, pitch: float = 1.0, volume: float = 1.0) -> void:
	var s := _stream(sound_name)
	if s == null:
		return
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICE_POOL
	p.stream = s
	p.pitch_scale = clampf(pitch * randf_range(0.95, 1.05), 0.4, 2.5)
	p.volume_db = linear_to_db(maxf(0.001, volume))
	p.play()


## Briefly lowers the music so big impacts cut through.
func duck(seconds: float) -> void:
	_duck = maxf(_duck, seconds)


func _process(delta: float) -> void:
	var target := -7.0 if _duck > 0.0 else 0.0
	_duck = maxf(0.0, _duck - delta)
	var i := AudioServer.get_bus_index("Music")
	var base := _vol_db("music_volume") + MUSIC_BASE_DB
	var cur := AudioServer.get_bus_volume_db(i)
	AudioServer.set_bus_volume_db(i, lerpf(cur, base + target, clampf(delta * 8.0, 0.0, 1.0)))


func vibrate(ms: int = 40) -> void:
	if bool(SaveManager.get_setting("vibration")) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
