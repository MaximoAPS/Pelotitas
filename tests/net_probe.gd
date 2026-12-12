extends Node
## Prueba de red con dos procesos en la misma máquina, por WebRTC y salas:
##   (cd server && PORT=8799 npm start)
##   godot --headless --path . res://tests/net_probe.tscn -- host ws://127.0.0.1:8799
##   godot --headless --path . res://tests/net_probe.tscn -- client ws://127.0.0.1:8799
## El host crea una sala y deja el código en user://net_probe_code.txt; el cliente
## lo lee y se une. Los dos entran a la arena y, pasada la cuenta regresiva, el
## cliente abandona. El host tiene que ganar por abandono y el cliente perder.
## Fuera de la web necesita el plugin webrtc-native (ver docs/WEB.md).

const CODE_FILE := "user://net_probe_code.txt"
var _role: String = "host"
var _done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	_role = args[0] if args.size() > 0 else "host"
	if args.size() > 1:
		Net.signaling_url = args[1]
	if not Net.online_available():
		print("[NetProbe] %s FALLA: falta el plugin webrtc-native" % _role)
		get_tree().quit(1)
		return
	Progression.roster_path = "user://test_roster_%s.cfg" % _role
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	# Quedamos colgados de la raíz para sobrevivir al cambio de escena a la arena.
	get_tree().current_scene = null
	Game.duel_ended.connect(_on_duel_ended)
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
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


func _on_duel_ended(winner_id: int) -> void:
	if _done:
		return
	_done = true
	var me := Net.local_peer_id
	var ok := (winner_id == me) if _role == "host" else (winner_id != me)
	print("[NetProbe] %s fin: ganador %d, yo %d -> %s" % [_role, winner_id, me, "ok" if ok else "FALLA"])
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0 if ok else 1)
