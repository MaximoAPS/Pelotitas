extends Node
## Autoload de red: duelos online por WebRTC con salas de código.
##
## Cómo funciona:
## - Un servidor de señalización chico (server/ en el repo) reparte un código de
##   sala y pasa los mensajes de WebRTC entre los dos jugadores.
## - El que crea la sala es el anfitrión (peer 1) y manda la partida, igual que
##   antes con LAN. La partida viaja directo entre los jugadores.
## - Cuando los dos quedan conectados se cierra el canal con el servidor.
##
## En la versión web WebRTC viene con el navegador. En Android o PC hace falta el
## plugin oficial webrtc-native (ver docs/WEB.md); sin él, online_available()
## devuelve false y el menú lo avisa.

signal peer_connected(peer_id: int)
signal peer_disconnected(peer_id: int)
signal server_disconnected()
signal connection_failed()
signal connection_succeeded()
signal peer_reported_arena_ready(peer_id: int)
signal room_created(code: String)

## Segundos para que la conexión directa quede lista antes de darla por fallida.
const CONNECT_TIMEOUT := 20.0

var is_server: bool = false
var local_peer_id: int = 1
var connected_peers: Dictionary = {}  # peer_id -> {nickname, element, stats...}
var arena_ready_peers: Dictionary = {}
var last_error_text: String = ""
var room_code: String = ""
var signaling_url: String = GameRules.SIGNALING_URL
## Solo para pruebas sin el plugin: deja hablar con el servidor de salas igual.
var test_ignore_webrtc_check: bool = false

var _ws: WebSocketPeer = null
var _ws_open: bool = false
var _role: String = ""  # "host" | "join"
var _join_code: String = ""
var _rtc: WebRTCMultiplayerPeer = null
var _ice: Array = []
var _deadline: float = 0.0
var _server_gone_sent: bool = false


func _ready() -> void:
	print("[Net] Autoload inicializado")
	process_mode = Node.PROCESS_MODE_ALWAYS
	signaling_url = _configured_signaling_url()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)


## Godot 4.6+ always has OfflineMultiplayerPeer, so peer == null is never true.
func is_networked() -> bool:
	return multiplayer.multiplayer_peer is WebRTCMultiplayerPeer


func is_offline() -> bool:
	return not is_networked()


## WebRTC está en el navegador; en Android/PC depende del plugin webrtc-native.
func online_available() -> bool:
	if OS.has_feature("web"):
		return true
	for path in GDExtensionManager.get_loaded_extensions():
		if "webrtc" in path:
			return true
	return false


## Deja solo los dígitos del código (el teclado del menú ya lo hace, pero por las dudas).
func normalize_code(raw: String) -> String:
	var out := ""
	for ch in raw:
		if ch >= "0" and ch <= "9":
			out += ch
	return out


func is_valid_code(code: String) -> bool:
	return code.length() == GameRules.ROOM_CODE_LEN and normalize_code(code) == code


## Crea una sala; cuando el servidor da el código emite room_created(code).
func create_room() -> Error:
	return _start("host")


## Se une a la sala con ese código; emite connection_succeeded o connection_failed.
func join_room(code: String) -> Error:
	code = normalize_code(code)
	if not is_valid_code(code):
		last_error_text = tr("El código tiene %d números.") % GameRules.ROOM_CODE_LEN
		return ERR_INVALID_PARAMETER
	_join_code = code
	return _start("join")


func _start(role: String) -> Error:
	disconnect_peer()
	last_error_text = ""
	if not online_available() and not test_ignore_webrtc_check:
		last_error_text = tr("Esta versión no trae el juego online.")
		return ERR_UNAVAILABLE
	_role = role
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(signaling_url)
	if err != OK:
		_ws = null
		last_error_text = tr("No se pudo llegar al servidor de salas.")
		return err
	_ws_open = false
	_deadline = Time.get_ticks_msec() / 1000.0 + CONNECT_TIMEOUT
	print("[Net] %s: conectando a %s" % [role, signaling_url])
	return OK


## Cierra la conexión actual (sala, señalización y WebRTC).
func disconnect_peer() -> void:
	_close_signaling()
	if multiplayer.multiplayer_peer is WebRTCMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_rtc = null
	_role = ""
	_deadline = 0.0
	_server_gone_sent = false
	is_server = false
	room_code = ""
	connected_peers.clear()
	arena_ready_peers.clear()


## Helper: verifica si este nodo tiene autoridad de red
func has_authority(node: Node) -> bool:
	return node.is_multiplayer_authority()


# --- Señalización -------------------------------------------------------------

func _process(_delta: float) -> void:
	if _ws != null:
		_poll_signaling()
	if _deadline > 0.0 and Time.get_ticks_msec() / 1000.0 > _deadline:
		_fail(tr("No se pudo conectar con tu rival. Probá de nuevo."))


func _poll_signaling() -> void:
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not _ws_open:
			_ws_open = true
			if _role == "host":
				_send({"t": "host"})
			else:
				_send({"t": "join", "code": _join_code})
		while _ws != null and _ws.get_available_packet_count() > 0:
			var text := _ws.get_packet().get_string_from_utf8()
			var msg = JSON.parse_string(text)
			if msg is Dictionary:
				_on_signal(msg)
	elif state == WebSocketPeer.STATE_CLOSED:
		_ws = null
		# Si todavía no había partida, perder el servidor es un fallo.
		if _deadline > 0.0:
			_fail(tr("No se pudo llegar al servidor de salas."))


func _send(msg: Dictionary) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))


func _close_signaling() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	_ws_open = false


func _on_signal(msg: Dictionary) -> void:
	match str(msg.get("t", "")):
		"room":
			_ice = _ice_from(msg)
			_rtc = WebRTCMultiplayerPeer.new()
			_rtc.create_server()
			multiplayer.multiplayer_peer = _rtc
			is_server = true
			local_peer_id = 1
			room_code = str(msg.get("code", ""))
			connected_peers[local_peer_id] = Progression.combat_payload()
			# El anfitrión espera sin límite a que alguien se una.
			_deadline = 0.0
			print("[Net] Sala %s creada" % room_code)
			room_created.emit(room_code)
		"joined":
			_ice = _ice_from(msg)
			var id := int(msg.get("id", 0))
			_rtc = WebRTCMultiplayerPeer.new()
			_rtc.create_client(id)
			multiplayer.multiplayer_peer = _rtc
			is_server = false
			local_peer_id = id
			room_code = str(msg.get("code", ""))
			_add_peer(1, false)
		"peer":
			if is_server and _rtc != null:
				_deadline = Time.get_ticks_msec() / 1000.0 + CONNECT_TIMEOUT
				_add_peer(int(msg.get("id", 0)), true)
		"offer", "answer":
			var pc := _connection(int(msg.get("from", 0)))
			if pc != null:
				pc.set_remote_description(str(msg.t), str(msg.get("sdp", "")))
		"cand":
			var pc := _connection(int(msg.get("from", 0)))
			if pc != null:
				pc.add_ice_candidate(str(msg.get("media", "")), int(msg.get("index", 0)), str(msg.get("name", "")))
		"left":
			# El invitado se fue antes de conectar: la sala sigue abierta.
			var id := int(msg.get("id", 0))
			if is_server and _rtc != null and _rtc.has_peer(id):
				_rtc.remove_peer(id)
			_deadline = 0.0
		"closed":
			if _deadline > 0.0:
				_fail(tr("Tu amigo cerró la sala."))
		"error":
			match str(msg.get("code", "")):
				"no_room":
					_fail(tr("No existe una sala con ese código."))
				"full":
					_fail(tr("Esa sala ya está completa."))
				"busy":
					_fail(tr("El servidor de salas está lleno. Probá en un rato."))
				_:
					_fail(tr("El servidor de salas rechazó el pedido."))


func _ice_from(msg: Dictionary) -> Array:
	var ice = msg.get("ice", [])
	return ice if ice is Array else []


func _add_peer(id: int, make_offer: bool) -> void:
	if _rtc == null or id <= 0:
		return
	var pc := WebRTCPeerConnection.new()
	pc.initialize({"iceServers": _ice})
	pc.session_description_created.connect(_on_sdp_created.bind(id, pc))
	pc.ice_candidate_created.connect(_on_ice_candidate.bind(id))
	_rtc.add_peer(pc, id)
	if make_offer:
		pc.create_offer()


func _connection(id: int) -> WebRTCPeerConnection:
	if _rtc == null or not _rtc.has_peer(id):
		return null
	return _rtc.get_peer(id).connection


func _on_sdp_created(type: String, sdp: String, id: int, pc: WebRTCPeerConnection) -> void:
	pc.set_local_description(type, sdp)
	_send({"t": type, "to": id, "sdp": sdp})


func _on_ice_candidate(media: String, index: int, name: String, id: int) -> void:
	_send({"t": "cand", "to": id, "media": media, "index": index, "name": name})


func _fail(text: String) -> void:
	last_error_text = text
	print("[Net] Falló: %s" % text)
	disconnect_peer()
	connection_failed.emit()


# --- Eventos de la partida ----------------------------------------------------

func _on_peer_connected(id: int) -> void:
	print("[Net] Peer conectado: %d" % id)
	if is_server:
		_deadline = 0.0
		connected_peers[id] = {"nickname": "Jugador%d" % id, "element": 0, "ataque": GameRules.CREATE_STAT_BASE, "defensa": GameRules.CREATE_STAT_BASE, "velocidad": float(GameRules.CREATE_STAT_BASE), "masa": GameRules.DEFAULT_MASA, "level": 1}
		# Sala de dos: ya no hace falta el servidor de salas.
		_close_signaling()
	peer_connected.emit(id)


func _on_peer_disconnected(id: int) -> void:
	print("[Net] Peer desconectado: %d" % id)
	connected_peers.erase(id)
	peer_disconnected.emit(id)
	# En WebRTC el cliente ve irse al anfitrión como peer 1.
	if not is_server and id == 1 and _deadline <= 0.0:
		_on_server_disconnected()


func _on_server_disconnected() -> void:
	if _server_gone_sent:
		return
	_server_gone_sent = true
	print("[Net] Desconectado del anfitrión")
	connected_peers.clear()
	server_disconnected.emit()


func _on_connected_to_server() -> void:
	print("[Net] Conectado al anfitrión")
	_deadline = 0.0
	_server_gone_sent = false
	local_peer_id = multiplayer.get_unique_id()
	_close_signaling()
	_register_nickname.rpc_id(1, Progression.combat_payload())
	connection_succeeded.emit()


func _configured_signaling_url() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--signal="):
			return arg.trim_prefix("--signal=")
	if OS.has_feature("web"):
		var from_page = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('signal') || ''", true)
		if from_page is String and not from_page.is_empty():
			return from_page
	return GameRules.SIGNALING_URL


## RPC: Registra nickname + ATK/DEF/SPD del peer en el servidor
@rpc("any_peer", "reliable")
func _register_nickname(payload: Dictionary) -> void:
	if not is_server:
		return
	var sender_id = multiplayer.get_remote_sender_id()
	var info := GameRules.combat_stats_from(payload)
	info["nickname"] = str(payload.get("nickname", "Jugador%d" % sender_id))
	info["element"] = int(payload.get("element", 0))
	connected_peers[sender_id] = info
	print("[Net] Peer %d registrado como '%s' (%s) ATK %s DEF %s SPD %s" % [
		sender_id, info.nickname, GameRules.element_label(int(info.element)),
		info.ataque, info.defensa, info.velocidad,
	])


@rpc("any_peer", "reliable")
func rpc_arena_ready() -> void:
	if not is_server:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = local_peer_id
	arena_ready_peers[sender_id] = true
	peer_reported_arena_ready.emit(sender_id)
