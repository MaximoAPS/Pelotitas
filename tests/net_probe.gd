extends Node
## Prueba de red con dos procesos en la misma máquina, por WebRTC y salas:
##   (cd server && PORT=8799 npm start)
##   godot --headless --path . res://tests/net_probe.tscn -- host ws://127.0.0.1:8799
##   godot --headless --path . res://tests/net_probe.tscn -- client ws://127.0.0.1:8799
## El host crea una sala y deja el código en user://net_probe_code.txt; el cliente
## lo lee y se une. Los dos entran a la arena y, pasada la cuenta regresiva, el
## cliente abandona. El host tiene que ganar por abandono y el cliente perder.
## Con un tercer argumento "full" la partida se juega entera: en cada lado la IA
## del juego maneja la pelotita local por el mismo camino que el joystick y los
## botones, hasta que una queda sin vida o se acaba el tiempo. Los dos procesos
## tienen que coincidir en el ganador y en la vida que vieron de cada uno.
## Fuera de la web necesita el plugin webrtc-native (ver docs/WEB.md).

const CODE_FILE := "user://net_probe_code.txt"
var _role: String = "host"
var _full: bool = false
var _done: bool = false
var _brain: BotBrain = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	_role = args[0] if args.size() > 0 else "host"
	if args.size() > 1:
		Net.signaling_url = args[1]
	_full = args.size() > 2 and args[2] == "full"
	process_physics_priority = -100
	if not Net.online_available():
		print("[NetProbe] %s FALLA: falta el plugin webrtc-native" % _role)
		get_tree().quit(1)
		return
	Progression.roster_path = "user://test_roster_%s.cfg" % _role
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	# Con un cuarto argumento, botones 2 y 3 llevan esas dos activas (ej. temblor,vendaval).
	if args.size() > 3:
		var data: Dictionary = Progression.pelotitas_data[Progression.selected_id]
		var el := int(data.get("dominant_element", 0))
		data.kit.loadout = [SkillCatalog.shot_id(el)] + Array(args[3].split(","))
	# Quedamos colgados de la raíz para sobrevivir al cambio de escena a la arena.
	get_tree().current_scene = null
	Game.duel_ended.connect(_on_duel_ended)
	get_tree().create_timer(GameRules.MATCH_DURATION + 40.0 if _full else 30.0).timeout.connect(func() -> void:
		print("[NetProbe] %s FALLA: tiempo agotado" % _role)
		get_tree().quit(1))
	if _role == "host":
		DirAccess.remove_absolute(CODE_FILE)
		var err := Net.create_room()
		print("[NetProbe] host create_room: %d" % err)
		Net.room_created.connect(func(code: String) -> void:
			var f := FileAccess.open(CODE_FILE, FileAccess.WRITE)
			f.store_string(code)
			f.close()
			print("[NetProbe] host sala %s" % code))
		Net.peer_connected.connect(func(id: int) -> void:
			print("[NetProbe] host ve al peer %d" % id)
			await get_tree().create_timer(1.0).timeout
			Game.rpc_load_arena.rpc())
	else:
		var code := ""
		for i in 40:
			await get_tree().create_timer(0.25).timeout
			if FileAccess.file_exists(CODE_FILE):
				code = FileAccess.get_file_as_string(CODE_FILE).strip_edges()
				if not code.is_empty():
					break
		var err := Net.join_room(code)
		print("[NetProbe] client join_room %s: %d" % [code, err])
		await Net.connection_succeeded
		if _full:
			return
		# Cuenta regresiva de 3 s y un poco de pelea; después abandona.
		await get_tree().create_timer(7.0).timeout
		var arena := get_tree().current_scene
		var players := arena.get_node_or_null("Players") if arena else null
		print("[NetProbe] client en arena: %s, jugadores: %d" % [arena.name if arena else "-", players.get_child_count() if players else 0])
		var pause: PauseMenu = arena.get_node_or_null("PauseMenu") if arena else null
		if pause == null:
			print("[NetProbe] client FALLA: no hay menú de pausa")
			get_tree().quit(1)
			return
		pause.open()
		print("[NetProbe] client pausa en red congela el árbol: %s" % get_tree().paused)
		pause._forfeit()


## En modo "full", la IA juega por el jugador local con el joystick y los botones.
func _physics_process(delta: float) -> void:
	if not _full or _done:
		return
	var me := _local_player()
	if me == null:
		return
	if _brain == null:
		_brain = BotBrain.new(0.7, "aggressive" if _role == "host" else "balanced")
	var plan: Dictionary = _brain.think(me, delta)
	TouchInput.move_direction = plan.move
	if me.loadout and not Game.controls_locked:
		for f in plan.fire:
			me.loadout.use_ability(int(f[0]), f[1])


func _local_player() -> Player:
	var arena := get_tree().current_scene
	var players := arena.get_node_or_null("Players") if arena else null
	if players == null:
		return null
	for child in players.get_children():
		if child is Player and child.get_multiplayer_authority() == Net.local_peer_id:
			return child
	return null


func _health_report() -> String:
	var arena := get_tree().current_scene
	var players := arena.get_node_or_null("Players") if arena else null
	var parts: Array[String] = []
	if players:
		for child in players.get_children():
			if child is Player:
				parts.append("%d:%d" % [child.get_multiplayer_authority(), child.current_health])
	parts.sort()
	return ",".join(parts)


func _on_duel_ended(winner_id: int) -> void:
	if _done:
		return
	_done = true
	var me := Net.local_peer_id
	if _full:
		TouchInput.move_direction = Vector2.ZERO
		var ok_full := winner_id == 1 or winner_id == 2 or winner_id == -1
		print("[NetProbe] %s fin partida completa: ganador %d, yo %d, vida %s -> %s" % [_role, winner_id, me, _health_report(), "ok" if ok_full else "FALLA"])
		await get_tree().create_timer(1.0).timeout
		get_tree().quit(0 if ok_full else 1)
		return
	var ok := (winner_id == me) if _role == "host" else (winner_id != me)
	print("[NetProbe] %s fin: ganador %d, yo %d -> %s" % [_role, winner_id, me, "ok" if ok else "FALLA"])
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0 if ok else 1)
