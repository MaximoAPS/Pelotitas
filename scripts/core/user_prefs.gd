extends Node
## Autoload para preferencias locales del usuario (sin backend).
##
## Guarda en user:// el nickname y los ajustes (volúmenes, temblor de cámara,
## vibración e idioma) y los aplica al arrancar.

const SAVE_PATH = "user://user_prefs.cfg"

var nickname: String = ""
## true cuando el jugador ya eligió su nombre (pantalla de bienvenida vista).
var named: bool = false
var sfx_volume: float = 0.8
var music_volume: float = 0.5
var screen_shake: bool = true
var vibration: bool = true
var language: String = ""


func _ready() -> void:
	load_prefs()


## Carga preferencias desde disco
func load_prefs() -> void:
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err == OK:
		nickname = config.get_value("user", "nickname", "")
		named = config.get_value("user", "named", not nickname.is_empty())
		sfx_volume = config.get_value("settings", "sfx_volume", sfx_volume)
		music_volume = config.get_value("settings", "music_volume", music_volume)
		screen_shake = config.get_value("settings", "screen_shake", screen_shake)
		vibration = config.get_value("settings", "vibration", vibration)
		language = config.get_value("settings", "language", language)
	if nickname.is_empty():
		nickname = "Jugador%d" % randi_range(1000, 9999)
		save_prefs()
	apply_language()


## Idioma en uso: el elegido en Ajustes, o el del teléfono (inglés si está en inglés,
## español para todo lo demás, como pide el GDD §11).
func effective_language() -> String:
	if language == "es" or language == "en":
		return language
	# Versión para portales: español si el dispositivo está en español; si no, inglés.
	return "es" if OS.get_locale_language() == "es" else "en"


func set_language(lang: String) -> void:
	language = lang
	apply_language()
	save_prefs()


func apply_language() -> void:
	TranslationServer.set_locale(effective_language())


## Guarda preferencias a disco
func save_prefs() -> void:
	var config = ConfigFile.new()
	config.set_value("user", "nickname", nickname)
	config.set_value("user", "named", named)
	config.set_value("settings", "sfx_volume", sfx_volume)
	config.set_value("settings", "music_volume", music_volume)
	config.set_value("settings", "screen_shake", screen_shake)
	config.set_value("settings", "vibration", vibration)
	config.set_value("settings", "language", language)
	var err = config.save(SAVE_PATH)
	if err != OK:
		push_error("[UserPrefs] Error al guardar preferencias: %d" % err)


## Establece el nickname del usuario
func set_nickname(new_nickname: String) -> void:
	nickname = new_nickname.strip_edges().left(14)
	if nickname.is_empty():
		nickname = "Jugador%d" % randi_range(1000, 9999)
	named = true
	save_prefs()


## Aplica volúmenes al motor de audio (lo llama el autoload Ui al arrancar).
func apply() -> void:
	Sfx.set_volumes(sfx_volume, music_volume)
