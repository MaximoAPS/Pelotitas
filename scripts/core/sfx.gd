extends Node
## Autoload de audio: efectos (pool de voces) y música en loop.
## Los WAV se generan con tools/make_audio.py (síntesis propia, sin samples externos).

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const VOICES := 12

var sfx_volume: float = 0.8
var music_volume: float = 0.5

var _cache: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _music: AudioStreamPlayer
var _music_name: String = ""
var _last_play: Dictionary = {}


func _ready() -> void:
	# Los clics del menú de pausa tienen que sonar con el árbol pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_music.finished.connect(func(): _music.play())


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## Reproduce un efecto. pitch_var agrega variación para que no suene repetido.
func play(sfx_name: String, volume: float = 1.0, pitch_var: float = 0.08) -> void:
	if sfx_volume <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sfx_name, -1000)) < 35:
		return
	_last_play[sfx_name] = now
	var stream := _stream(SFX_DIR + sfx_name + ".wav")
	if stream == null:
		return
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = stream
	p.volume_db = linear_to_db(clampf(volume * sfx_volume, 0.001, 1.0))
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func music(track: String) -> void:
	if track == _music_name and _music.playing:
		return
	_music_name = track
	if track.is_empty() or DisplayServer.get_name() == "headless":
		_music.stop()
		return
	var stream := _stream(MUSIC_DIR + track + ".wav")
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = linear_to_db(clampf(music_volume, 0.001, 1.0))
	_music.play()


## Congela o retoma la música (pausa del duelo).
func music_pause(on: bool) -> void:
	_music.stream_paused = on


func set_volumes(sfx: float, mus: float) -> void:
	sfx_volume = clampf(sfx, 0.0, 1.0)
	music_volume = clampf(mus, 0.0, 1.0)
	_music.volume_db = linear_to_db(maxf(music_volume, 0.001))
	if music_volume <= 0.0:
		_music.stop()
	elif not _music.playing and not _music_name.is_empty():
		var n := _music_name
		_music_name = ""
		music(n)


## Vibración corta en el teléfono (si el jugador la tiene activada).
func buzz(ms: int = 30) -> void:
	if OS.has_feature("mobile") and UserPrefs.vibration:
		Input.vibrate_handheld(ms)
