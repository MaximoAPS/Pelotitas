extends Node
## Prueba del canal con el servidor de salas (sin la conexión WebRTC en sí).
## Necesita el servidor corriendo:  (cd server && PORT=8799 npm start)
##   godot --headless --path . res://tests/signal_probe.tscn -- ws://127.0.0.1:8799
## 1) Net crea una sala y recibe un código de 5 números.
## 2) Un segundo cliente (un WebSocket a mano) se une con ese código: recibe su id
##    y el anfitrión se entera (y arranca la oferta de WebRTC).
## 3) Unirse con un código que no existe termina en connection_failed con aviso.

var _ws: WebSocketPeer
var _got_peer_offer := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Net.signaling_url = args[0] if args.size() > 0 else "ws://127.0.0.1:8799"
	Net.test_ignore_webrtc_check = true
	Progression.roster_path = "user://test_roster_signal.cfg"
	Progression.ensure_roster()
	get_tree().create_timer(20.0).timeout.connect(func() -> void:
		print("[SignalProbe] FALLA: tiempo agotado")
		get_tree().quit(1))
	_run()


func _run() -> void:
	var failures: Array[String] = []
	# 1) Crear sala.
	if Net.create_room() != OK:
		failures.append("create_room no arrancó: %s" % Net.last_error_text)
		return _finish(failures)
	var code: String = await Net.room_created
	print("[SignalProbe] sala creada: %s" % code)
	if not Net.is_valid_code(code):
		failures.append("código inválido: %s" % code)
	if not (Net.is_server and Net.is_networked() and Net.local_peer_id == 1):
		failures.append("el anfitrión no quedó como peer 1 en red")
	# 2) Segundo cliente a mano.
	_ws = WebSocketPeer.new()
	_ws.connect_to_url(Net.signaling_url)
	var joined := {}
	var t0 := Time.get_ticks_msec()
	var sent := false
	while Time.get_ticks_msec() - t0 < 8000:
		_ws.poll()
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			if not sent:
				_ws.send_text(JSON.stringify({"t": "join", "code": code}))
				sent = true
			while _ws.get_available_packet_count() > 0:
				var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if msg is Dictionary:
					if msg.t == "joined":
						joined = msg
					elif msg.t == "offer" and int(msg.get("from", 0)) == 1:
						_got_peer_offer = true
		if not joined.is_empty() and (_got_peer_offer or Time.get_ticks_msec() - t0 > 4000):
			break
		await get_tree().process_frame
	if joined.is_empty():
		failures.append("el invitado no recibió 'joined'")
	else:
		print("[SignalProbe] invitado unido como %d, ice: %d servidores" % [int(joined.id), (joined.ice as Array).size()])
		if int(joined.id) != 2:
			failures.append("el invitado debería ser el 2, es %s" % joined.id)
	# Sin el plugin webrtc-native la oferta no se puede crear; con él, sí.
	print("[SignalProbe] oferta WebRTC del anfitrión: %s (webrtc disponible: %s)" % [_got_peer_offer, Net.online_available()])
	if Net.online_available() and not _got_peer_offer:
		failures.append("con WebRTC disponible el anfitrión debería mandar la oferta")
	_ws.close()
	Net.disconnect_peer()
	# 3) Código que no existe.
	if Net.join_room("00000") != OK:
		failures.append("join_room no arrancó")
	else:
		await Net.connection_failed
		print("[SignalProbe] código inexistente: %s" % Net.last_error_text)
		if Net.last_error_text != tr("No existe una sala con ese código."):
			failures.append("el aviso de sala inexistente no es el esperado")
		if Net.is_networked():
			failures.append("después de fallar no debería quedar en red")
	_finish(failures)


func _finish(failures: Array[String]) -> void:
	for f in failures:
		print("[SignalProbe] FALLA: %s" % f)
	print("[SignalProbe] %s" % ("ok" if failures.is_empty() else "con fallas"))
	get_tree().quit(0 if failures.is_empty() else 1)
