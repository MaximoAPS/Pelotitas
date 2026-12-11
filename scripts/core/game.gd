extends Node
## Autoload global para gestión de estado del juego
##
## Responsabilidades:
## - Gestionar el flujo entre menús, lobby y duelos
## - Mantener referencia al modo de juego activo
## - Coordinar transiciones de escenas
## - Proveer acceso global a datos de sesión

signal game_state_changed(new_state: GameState)
signal duel_ended(winner_id: int)

enum GameState {
	BOOT,
	MAIN_MENU,
	LOBBY,
	IN_DUEL,
	POST_DUEL
}

var current_state: GameState = GameState.BOOT
var active_mode = null  # Mode type - untyped to avoid circular dependency at parse time
## Bloquea palanca y botones (cuenta regresiva, fin de duelo, pausa).
var controls_locked: bool = false
## Configuración del próximo duelo offline contra la IA (la llena el menú o la campaña).
## Claves: bot_skill (0..1), bot_style, bot_element, bot_name, bot_level, pillars (bool), stage_id.
var match_config: Dictionary = {}
## Reloj de juego en segundos (se frena con la pausa y respeta --fixed-fps); lo usan los cooldowns.
var clock: float = 0.0


func _physics_process(delta: float) -> void:
	clock += delta


func _ready() -> void:
	print("[Game] Autoload inicializado")
	# TODO: Cargar configuración, datos persistentes


func change_state(new_state: GameState) -> void:
	if current_state == new_state:
		return
	
	print("[Game] Cambiando estado: %s -> %s" % [GameState.keys()[current_state], GameState.keys()[new_state]])
	current_state = new_state
	game_state_changed.emit(new_state)


func start_duel(mode) -> void:  # Mode type
	active_mode = mode
	change_state(GameState.IN_DUEL)


## Host broadcasts match start so both phones enter the arena together.
@rpc("authority", "call_local", "reliable")
func rpc_load_arena() -> void:
	Net.arena_ready_peers.clear()
	var mode = ModeRegistry.create_mode("duelo_por_vida")
	if mode == null:
		mode = DueloPorVida.new()
	start_duel(mode)
	get_tree().call_deferred("change_scene_to_file", "res://scenes/duel/arena_duelo.tscn")


func end_duel(winner_id: int = -1) -> void:
	if current_state == GameState.POST_DUEL:
		return
	if active_mode:
		active_mode.on_duel_end(winner_id)
	change_state(GameState.POST_DUEL)
	duel_ended.emit(winner_id)
	print("[Game] Duelo finalizado, ganador: %d" % winner_id)
