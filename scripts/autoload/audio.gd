extends Node
## Music crossfades, pooled 3D/2D SFX and voice lines. Missing files are skipped silently,
## so the game runs before every sound has been produced.

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const VOICE_DIR := "res://assets/audio/voice/"

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_current := ""
var _voice: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _cache := {}

signal subtitle(text: String, speaker: String, duration: float)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	# A gentle limiter keeps big chain reactions from clipping.
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		AudioServer.add_bus_effect(0, lim)
	_music_a = _make_player("Music"); _music_b = _make_player("Music")
	_voice = _make_player("Voice")
	for i in 24: _pool.append(_make_player("SFX"))

func _make_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); p.bus = bus; add_child(p); return p

func _load(path: String) -> AudioStream:
	if _cache.has(path): return _cache[path]
	var s: AudioStream = null
	for ext in ["", ".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(path + ext):
			s = load(path + ext); break
	_cache[path] = s
	return s

const MUSIC_FALLBACK := {
	"journey": "title", "story": "title", "story_intro": "story", "story_finale": "title",
	"battle_pines": "battle_hearth", "battle_peak": "battle_pines", "boss": "battle_peak",
	"victory": "", "defeat": "",
}

func music(name: String, fade := 1.5) -> void:
	if name == _music_current: return
	_music_current = name
	var s := _load(MUSIC_DIR + name)
	var alias: String = MUSIC_FALLBACK.get(name, "")
	while s == null and alias != "":
		s = _load(MUSIC_DIR + alias)
		alias = MUSIC_FALLBACK.get(alias, "")
	var old := _music_a if _music_a.playing else _music_b
	var nw := _music_b if old == _music_a else _music_a
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.stop)
	if s:
		var lp := name not in ["victory", "defeat"]
		if s is AudioStreamOggVorbis: s.loop = lp
		elif s is AudioStreamMP3: s.loop = lp
		nw.stream = s; nw.volume_db = -60.0; nw.play()
		create_tween().tween_property(nw, "volume_db", 0.0, fade)

func sfx(name: String, volume_db := 0.0, pitch_var := 0.08) -> void:
	var variants: Array = []
	for i in range(1, 6):
		if _load(SFX_DIR + "%s_%d" % [name, i]): variants.append(SFX_DIR + "%s_%d" % [name, i])
	var s: AudioStream = _load(variants.pick_random()) if variants.size() > 0 else _load(SFX_DIR + name)
	if s == null: return
	for p in _pool:
		if not p.playing:
			p.stream = s; p.volume_db = volume_db
			p.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var) * Engine.time_scale ** 0.35
			p.play(); return

func sfx_at(name: String, pos: Vector3, volume_db := 0.0) -> void:
	var cam := get_viewport().get_camera_3d()
	var att := 0.0
	if cam: att = clamp(cam.global_position.distance_to(pos) / 80.0, 0.0, 1.0) * -14.0
	sfx(name, volume_db + att)

func voice(line_id: String, text := "", speaker := "") -> float:
	var s := _load(VOICE_DIR + line_id)
	var dur := 2.5 + text.length() * 0.045
	if s:
		_voice.stream = s; _voice.play()
		dur = s.get_length() + 0.3
	if text != "" and Game.settings.subtitles:
		subtitle.emit(text, speaker, dur)
	return dur
