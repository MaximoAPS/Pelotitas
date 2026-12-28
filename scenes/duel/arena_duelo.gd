extends Node2D
## Escena principal de duelo: gestiona jugadores, proyectiles y modo activo

@onready var players_node = $Players
@onready var projectiles_node = $Projectiles
@onready var spawn_point_1 = $SpawnPoint1
@onready var spawn_point_2 = $SpawnPoint2
@onready var results_screen = $ResultsScreen
@onready var player_spawner: MultiplayerSpawner = $PlayerSpawner

var player_scene = preload("res://scenes/duel/player_prefab.tscn")
var _match_wired: bool = false
var _net_spawn_done: bool = false
var _peers_in_arena: Dictionary = {}
var _applied_shrink: int = 0

# Precarga de habilidades elementales para testing
var disparo_fuego = preload("res://resources/abilities/disparo_fuego.tres")
var disparo_agua = preload("res://resources/abilities/disparo_agua.tres")
var disparo_tierra = preload("res://resources/abilities/disparo_tierra.tres")
var disparo_viento = preload("res://resources/abilities/disparo_viento.tres")
var embestida = preload("res://resources/abilities/embestida.tres")
const SPECIALS := [
	preload("res://resources/abilities/especial_fuego.tres"),
	preload("res://resources/abilities/especial_agua.tres"),
	preload("res://resources/abilities/especial_tierra.tres"),
	preload("res://resources/abilities/viento_corriente.tres"),
]
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile_elemental.tscn")
const FLOOR_SHADER := preload("res://assets/shaders/arena_floor.gdshader")
const COUNTDOWN_TIME: float = 3.0

var use_pillars: bool = true
## Campo del duelo (ArenaLayout): qué obstáculos hay y cuáles se mueven o queman.
var field_id: String = ArenaLayout.DEFAULT_FIELD
var _obstacles: Array = []  # datos de ArenaLayout.obstacles(field_id)
var _obstacle_bodies: Array[StaticBody2D] = []
var _moving_field: bool = false
var _decor: ArenaDecor
var _ambient: AmbientFx
var _theme_element: int = -1
var _pillar_bodies: Node2D
var _countdown: float = 0.0
var _last_count: int = -1
var _local_player: Player = null
var _rival_player: Player = null
var _pause: PauseMenu
## Id del jugador local en los resultados, guardado al empezar: si la red se corta, ya no se puede preguntar.
var _my_id: int = 0
var _forfeited: bool = false


func _ready() -> void:
	print("[ArenaDuelo] Iniciando duelo...")
	# El duelo siempre se congela con la pausa, cuelgue de donde cuelgue (el menú de pausa sigue vivo).
	process_mode = Node.PROCESS_MODE_PAUSABLE
	use_pillars = bool(Game.match_config.get("pillars", true))
	field_id = str(Game.match_config.get("field", ArenaLayout.DEFAULT_FIELD if use_pillars else "abierto"))
	if not ArenaLayout.has(field_id):
		field_id = ArenaLayout.DEFAULT_FIELD
	use_pillars = field_id != "abierto"
	_build_floor()
	_build_pillars()
	_apply_arena_layout()
	player_spawner.spawn_path = player_spawner.get_path_to(players_node)
	player_spawner.spawn_function = _spawn_player_from_data
	player_spawner.add_spawnable_scene("res://scenes/duel/player_prefab.tscn")
	
	if not Game.active_mode:
		push_warning("[ArenaDuelo] No hay modo activo, usando DueloPorVida por defecto")
		Game.active_mode = DueloPorVida.new()
	
	Game.duel_ended.connect(_on_duel_ended)
	if Net.is_networked():
		Net.peer_connected.connect(_on_peer_joined_arena)
		Net.peer_disconnected.connect(_on_peer_left_arena)
		if Net.is_server:
			Net.peer_reported_arena_ready.connect(_on_net_arena_ready)
	_spawn_players()
	if Net.is_offline():
		Game.active_mode.on_match_start()
	_bind_local_hud()
	_my_id = _local_results_id()
	_pause = PauseMenu.new()
	_pause.name = "PauseMenu"
	_pause.forfeit_requested.connect(_on_forfeit)
	add_child(_pause)
	if Net.is_networked() and not Net.is_server:
		Net.server_disconnected.connect(_on_rival_gone)
	_start_countdown()
	Sfx.music("battle")


func _exit_tree() -> void:
	Fx.reset_time()
	Game.controls_locked = false
	get_tree().paused = false


## Abandono en red: cuenta como derrota y el rival gana (GDD §13).
func _on_forfeit() -> void:
	if Game.current_state != Game.GameState.IN_DUEL:
		return
	_forfeited = true
	var rival_id := -1
	if _rival_player and is_instance_valid(_rival_player):
		rival_id = _rival_player.get_combat_id()
	else:
		# El rival todavía no apareció: en red el id de combate es el peer id.
		for peer_id in Net.connected_peers.keys():
			if int(peer_id) != _my_id:
				rival_id = int(peer_id)
				break
	Game.end_duel(rival_id)
	Net.disconnect_peer()


## El rival se fue de la partida en red: gana el que se queda.
func _on_rival_gone(_peer_id: int = 0) -> void:
	if Game.current_state != Game.GameState.IN_DUEL or _forfeited:
		return
	print("[ArenaDuelo] El rival se desconectó: victoria por abandono")
	Game.end_duel(_my_id)


func _start_countdown() -> void:
	_countdown = COUNTDOWN_TIME
	_last_count = -1
	Game.controls_locked = true


func _tick_countdown(delta: float) -> void:
	if _countdown <= 0.0:
		return
	_countdown -= delta
	var n := int(ceil(_countdown))
	var hud = get_node_or_null("MobileHUD")
	if n != _last_count:
		_last_count = n
		if n > 0:
			Sfx.play("beep", 0.8, 0.0)
			if hud:
				hud.show_banner(str(n), 0.8)
	if _countdown <= 0.0:
		Game.controls_locked = false
		Sfx.play("go", 0.9, 0.0)
		if hud:
			hud.show_banner(tr("¡YA!"), 0.7)


## Piso con shader (cuadrícula suave, viñeta y tinte rojo cuando la arena se achica).
func _build_floor() -> void:
	var bg := get_node_or_null("Background")
	if bg is ColorRect:
		var mat := ShaderMaterial.new()
		mat.shader = FLOOR_SHADER
		bg.material = mat
		bg.color = Color.WHITE
	var line := get_node_or_null("CenterLine")
	if line:
		line.visible = false
	for wall in $Walls.get_children():
		var vis := wall.get_node_or_null("Visual")
		if vis:
			vis.visible = false
	_decor = ArenaDecor.new()
	_decor.name = "Decor"
	_decor.z_index = 1
	add_child(_decor)
	move_child(_decor, $Walls.get_index() + 1)
	_ambient = AmbientFx.new()
	_ambient.name = "Ambient"
	_ambient.z_index = 2
	add_child(_ambient)
	_apply_theme(3)


## Fuera de línea manda el elemento del rival; en red, el del anfitrión, así los dos ven la misma arena.
func _theme_from_players(rival: Player) -> int:
	if Net.is_networked():
		for child in players_node.get_children():
			if child is Player and child.get_multiplayer_authority() == 1:
				return child.elemento
	return rival.elemento


## Paleta de la arena (piso, paredes, pilares, fondo y partículas) según el elemento del rival.
func _apply_theme(element: int) -> void:
	if element == _theme_element:
		return
	_theme_element = element
	var th := ArenaTheme.of(element)
	var bg := get_node_or_null("Background")
	if bg is ColorRect and bg.material is ShaderMaterial:
		var m: ShaderMaterial = bg.material
		m.set_shader_parameter("floor_a", th.floor_a)
		m.set_shader_parameter("floor_b", th.floor_b)
		m.set_shader_parameter("line_color", th.glow)
	if _decor:
		_decor.set_theme_element(element)
	if _ambient:
		_ambient.setup(GameRules.arena_rect_at(_applied_shrink).grow(-GameRules.WALL_THICKNESS), th.ambient, th.glow)


## Obstáculos indestructibles: dañan al chocar como las paredes y frenan los tiros.
## Los que se mueven son AnimatableBody2D (empujan a las pelotitas); los que queman llevan meta "hot".
func _build_pillars() -> void:
	_pillar_bodies = Node2D.new()
	_pillar_bodies.name = "Pillars"
	add_child(_pillar_bodies)
	_obstacles = ArenaLayout.obstacles(field_id)
	_obstacle_bodies.clear()
	_moving_field = false
	var center := GameRules.arena_center()
	for ob in _obstacles:
		var moving := ArenaLayout.is_moving(ob)
		_moving_field = _moving_field or moving
		var body: StaticBody2D = AnimatableBody2D.new() if moving else StaticBody2D.new()
		if body is AnimatableBody2D:
			(body as AnimatableBody2D).sync_to_physics = false
		body.position = ArenaLayout.position_at(ob, center, 0.0)
		if bool(ob.get("hot", false)):
			body.set_meta("hot", true)
		var col := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = float(ob.r)
		col.shape = circle
		body.add_child(col)
		_pillar_bodies.add_child(body)
		_obstacle_bodies.append(body)


## Tiempo de pelea para mover los obstáculos: el reloj del modo, igual en los dos celulares.
func _field_time() -> float:
	if Game.active_mode:
		return Game.active_mode.match_elapsed
	return 0.0


func _physics_process(_delta: float) -> void:
	if not _moving_field:
		return
	var center := GameRules.arena_center()
	var t := _field_time()
	for i in _obstacle_bodies.size():
		var ob: Dictionary = _obstacles[i]
		if ArenaLayout.is_moving(ob):
			_obstacle_bodies[i].position = ArenaLayout.position_at(ob, center, t)
	if _decor:
		_decor.set_obstacles(obstacles(), _hot_flags())


## Centros de los obstáculos ahora mismo.
func pillar_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for b in _obstacle_bodies:
		out.append(b.position)
	return out


## Obstáculos ahora mismo como Vector3(x, y, radio), para tiros, ondas e IA.
func obstacles() -> Array:
	var out := []
	for i in _obstacle_bodies.size():
		var p := _obstacle_bodies[i].position
		out.append(Vector3(p.x, p.y, float(_obstacles[i].r)))
	return out


func _hot_flags() -> Array:
	var out := []
	for ob in _obstacles:
		out.append(bool(ob.get("hot", false)))
	return out


func _apply_arena_layout(steps: int = 0, move_spawns: bool = true) -> void:
	var rect := GameRules.arena_rect_at(steps)
	var origin := rect.position
	var size := rect.size
	var center := rect.get_center()
	var thick := GameRules.WALL_THICKNESS
	var bg := get_node_or_null("Background")
	if bg is ColorRect:
		bg.position = origin
		bg.size = size
	var line := get_node_or_null("CenterLine")
	if line is ColorRect:
		line.position = Vector2(center.x - 2.0, origin.y)
		line.size = Vector2(4.0, size.y)
	if move_spawns:
		if spawn_point_1:
			spawn_point_1.position = GameRules.duel_spawn_positions()[0]
		if spawn_point_2:
			spawn_point_2.position = GameRules.duel_spawn_positions()[1]
	var bg_mat = bg.material if bg is ColorRect else null
	if bg_mat is ShaderMaterial:
		bg_mat.set_shader_parameter("size", size)
		bg_mat.set_shader_parameter("danger", float(steps) / float(GameRules.SHRINK_MAX_STEPS))
	if _decor:
		_decor.set_layout(rect, obstacles(), float(steps) / float(GameRules.SHRINK_MAX_STEPS), _hot_flags())
	if _ambient:
		_ambient.set_rect(rect.grow(-GameRules.WALL_THICKNESS))
	var cam := get_node_or_null("Camera2D")
	if cam is ArenaCamera:
		cam.frame_rect(rect)
		if steps == 0:
			cam.position = rect.get_center()
	_place_wall($Walls/WallTop, Vector2(center.x, origin.y + thick * 0.5), Vector2(size.x, thick))
	_place_wall($Walls/WallBottom, Vector2(center.x, origin.y + size.y - thick * 0.5), Vector2(size.x, thick))
	_place_wall($Walls/WallLeft, Vector2(origin.x + thick * 0.5, center.y), Vector2(thick, size.y))
	_place_wall($Walls/WallRight, Vector2(origin.x + size.x - thick * 0.5, center.y), Vector2(thick, size.y))
	# El fondo detrás de las paredes lo dibuja ArenaDecor con el color de cada tema.


func _place_wall(wall: Node2D, center: Vector2, extents: Vector2) -> void:
	if wall == null:
		return
	wall.position = center
	var col := wall.get_node_or_null("CollisionShape2D")
	if col and col.shape is RectangleShape2D:
		var shaped := RectangleShape2D.new()
		shaped.size = extents
		col.shape = shaped
	var vis := wall.get_node_or_null("Visual")
	if vis is ColorRect:
		vis.offset_left = -extents.x * 0.5
		vis.offset_top = -extents.y * 0.5
		vis.offset_right = extents.x * 0.5
		vis.offset_bottom = extents.y * 0.5


func _spawn_player_from_data(data: Variant) -> Node:
	var d: Dictionary = data
	var peer_id := int(d["peer_id"])
	var player_index := int(d["player_index"])
	var player: Player = player_scene.instantiate()
	player.position = d["spawn_pos"]
	player.pelotita_id = str(d.get("nickname", "Jugador%d" % peer_id))
	player.name = "Player_%d" % peer_id
	player.player_index = player_index
	player.set_multiplayer_authority(peer_id)
	var el := int(d.get("element", 0))
	_setup_loadout(player, el, d)
	player.set_meta("level", int(d.get("level", 1)))
	call_deferred("_after_networked_player_spawned", player)
	return player


## Nivel de la otra pelotita en un duelo online (antes quedaba el del último rival del torneo).
func _online_rival_level() -> int:
	for child in players_node.get_children():
		if child is Player and child.get_multiplayer_authority() != Net.local_peer_id:
			return int(child.get_meta("level", 1))
	return int(Progression.selected_pelotita().get("level", 1))


func _after_networked_player_spawned(player: Player) -> void:
	if player == null or not is_instance_valid(player):
		return
	if Game.active_mode:
		Game.active_mode.register_player(player)
	_check_all_players_ready()
	_bind_local_hud()


func _spawn_players() -> void:
	var spawn_positions = Game.active_mode.get_spawn_positions()
	if Net.is_networked():
		if Net.is_server:
			_peers_in_arena[Net.local_peer_id] = true
			for peer_id in Net.arena_ready_peers.keys():
				_peers_in_arena[peer_id] = true
			print("[ArenaDuelo] Servidor: esperando que el cliente cargue la arena")
			_try_network_spawn()
		else:
			print("[ArenaDuelo] Cliente: reportando arena lista")
			Net.rpc_arena_ready.rpc_id(1)
	else:
		_spawn_local_players(spawn_positions)


func _on_net_arena_ready(peer_id: int) -> void:
	_peers_in_arena[peer_id] = true
	_try_network_spawn()


func _try_network_spawn() -> void:
	if _net_spawn_done or not Net.is_server:
		return
	if _peers_in_arena.size() < 2:
		return
	_net_spawn_done = true
	var spawn_positions = Game.active_mode.get_spawn_positions()
	print("[ArenaDuelo] Servidor: spawneando jugador local")
	_spawn_networked_player(Net.local_peer_id, spawn_positions[0], 0)
	for peer_id in Net.connected_peers.keys():
		if peer_id != Net.local_peer_id:
			print("[ArenaDuelo] Servidor: spawneando cliente %d" % peer_id)
			_spawn_networked_player(peer_id, spawn_positions[1], 1)
			break


## Calcula la media geométrica de velocidades y normaliza speeds de todos los jugadores
func _normalize_player_speeds(players: Array) -> void:
	if players.is_empty():
		return
	
	# Recolectar stats de velocidad
	var velocidades: Array[float] = []
	for player in players:
		if player is Player:
			velocidades.append(maxf(player.velocidad, 0.01))
	if velocidades.is_empty():
		return
	var geometric_mean = GameRules.geometric_mean(velocidades)
	
	print("[ArenaDuelo] Media geométrica de velocidades: G = %.3f" % geometric_mean)
	
	# Asignar velocidad normalizada a cada jugador
	for player in players:
		if player is Player:
			player.set_normalized_speed(geometric_mean)


## Spawn de jugador en modo local (sin red)
func _spawn_local_players(spawn_positions: Array[Vector2]) -> void:
	var players = []
	
	# Jugador 1 (controlable)
	var player1 = player_scene.instantiate()
	player1.position = spawn_positions[0] if spawn_positions.size() > 0 else spawn_point_1.position
	player1.pelotita_id = UserPrefs.nickname
	player1.name = "Player1"
	player1.player_index = 0
	players_node.add_child(player1)
	_setup_loadout(player1, Progression.selected_element(), Progression.selected_pelotita())
	players.append(player1)
	
	# Jugador 2 (dummy estacionario para testing)
	if spawn_positions.size() > 1:
		var player2 = player_scene.instantiate()
		player2.position = spawn_positions[1]
		player2.pelotita_id = "player_2_dummy"
		player2.name = "Player2Dummy"
		player2.player_index = 1
		player2.set_meta("is_dummy", true)
		var cfg: Dictionary = Game.match_config
		player2.pelotita_id = str(cfg.get("bot_name", "Rival"))
		player2.brain = BotBrain.new(float(cfg.get("bot_skill", 0.45)), str(cfg.get("bot_style", "balanced")))
		players_node.add_child(player2)
		var dummy_el := int(cfg.get("bot_element", (Progression.selected_element() + 2) % 4))
		var bot_raw: Dictionary = cfg.get("bot_stats", {}).duplicate()
		if cfg.has("bot_kit"):
			bot_raw["kit"] = cfg.bot_kit
		_setup_loadout(player2, dummy_el, bot_raw)
		players.append(player2)
	
	# Calcular media geométrica y normalizar velocidades
	_normalize_player_speeds(players)
	
	# Registrar jugadores en el modo después de normalizar velocidades
	for player in players:
		Game.active_mode.register_player(player)
	
	# Trigger: on_match_start para todas las habilidades
	for player in players:
		if player.loadout:
			player.loadout.trigger_on_match_start()


## Spawn de jugador en modo multiplayer (solo servidor; se replica con MultiplayerSpawner)
func _spawn_networked_player(peer_id: int, spawn_pos: Vector2, player_index: int) -> void:
	if not Net.is_server:
		return
	for child in players_node.get_children():
		if child is Player and child.get_multiplayer_authority() == peer_id:
			return
	var info: Dictionary = Net.connected_peers.get(peer_id, {})
	if peer_id == Net.local_peer_id:
		info = Progression.combat_payload()
	var data := GameRules.combat_stats_from(info)
	data["peer_id"] = peer_id
	data["player_index"] = player_index
	data["spawn_pos"] = spawn_pos
	data["nickname"] = str(info.get("nickname", "Jugador%d" % peer_id))
	data["element"] = int(info.get("element", Progression.selected_element() if peer_id == Net.local_peer_id else 0))
	data["kit"] = info.get("kit", {})
	player_spawner.spawn(data)


## Verifica si todos los jugadores están listos y activa el match
func _check_all_players_ready() -> void:
	if _match_wired:
		return
	var players = []
	for child in players_node.get_children():
		if child is Player:
			players.append(child)
	if players.size() < 2:
		return
	_match_wired = true
	Game.active_mode.on_match_start()
	_normalize_player_speeds(players)
	for player in players:
		if player.loadout:
			player.loadout.trigger_on_match_start()
	print("[ArenaDuelo] Todos los jugadores listos, iniciando match")


## Callback cuando un peer se une a la arena
func _on_peer_joined_arena(peer_id: int) -> void:
	if not Net.is_server:
		return
	
	# El servidor spawnea el nuevo jugador
	var spawn_positions = Game.active_mode.get_spawn_positions()
	var player_count = players_node.get_child_count()
	
	if player_count < spawn_positions.size():
		var spawn_pos = spawn_positions[player_count]
		print("[ArenaDuelo] Spawneando jugador para peer %d" % peer_id)
		_spawn_networked_player(peer_id, spawn_pos, player_count)


## Callback cuando un peer deja la arena
func _on_peer_left_arena(peer_id: int) -> void:
	# Buscar y eliminar el jugador que se desconectó
	for child in players_node.get_children():
		if child is Player and child.get_multiplayer_authority() == peer_id:
			print("[ArenaDuelo] Removiendo jugador desconectado: peer %d" % peer_id)
			child.queue_free()
			break
	_on_rival_gone(peer_id)


func _shot_for_element(element: int) -> Resource:
	match element:
		1:
			return disparo_agua
		2:
			return disparo_tierra
		3:
			return disparo_viento
		_:
			return disparo_fuego


func _setup_loadout(player: Player, element: int, raw: Dictionary = {}) -> void:
	var loadout = Loadout.new()
	var kit := SkillCatalog.sanitize_kit(raw.get("kit", null), element)
	for slot in 3:
		var id: String = kit.loadout[slot]
		if id.is_empty():
			continue
		var ab = SkillCatalog.load_ability(id)
		if ab == null:
			ab = _fallback_ability(slot, element)
		ab.rank = int(kit.ranks.get(id, 1))
		loadout.equip_usable(ab, slot)
	var dash = SkillCatalog.load_ability(SkillCatalog.DASH_ID)
	if dash == null:
		dash = embestida.duplicate()
	dash.rank = int(kit.get("dash_rank", 1))
	loadout.equip_usable(dash, SkillCatalog.DASH_SLOT)
	player.set_loadout(loadout)
	var stats := GameRules.combat_stats_from(raw)
	player.ataque = int(stats.ataque)
	player.defensa = int(stats.defensa)
	player.velocidad = float(stats.velocidad)
	player.masa = float(stats.masa)
	player.elemento = element
	player.max_health = GameRules.max_health_from_bonus(int(stats.bonus_hp))
	player.current_health = player.max_health
	player.set_element_visual(element)
	if not str(kit.passive).is_empty():
		var pas = SkillCatalog.load_ability(kit.passive)
		if pas is PassiveAbility:
			loadout.equip_passive(pas)
	print("[ArenaDuelo] Kit %s para %s ATK %s DEF %s SPD %s pasiva '%s'" % [
		kit.loadout, player.pelotita_id, player.ataque, player.defensa, player.velocidad, kit.passive,
	])
	loadout.trigger_on_equip()


func _fallback_ability(slot: int, element: int) -> Resource:
	match slot:
		0:
			return _shot_for_element(element).duplicate()
		_:
			return SPECIALS[clampi(element, 0, 3)].duplicate()


func _process(delta: float) -> void:
	_tick_countdown(delta)
	_update_hud()
	if Game.active_mode and _countdown <= 0.0:
		Game.active_mode.process(delta)
		if Game.active_mode.shrink_steps != _applied_shrink:
			_applied_shrink = Game.active_mode.shrink_steps
			_apply_arena_layout(_applied_shrink, false)
			Sfx.play("wall", 1.0, 0.0)
			Fx.shake(self, 0.5)
			var hud = get_node_or_null("MobileHUD")
			if hud:
				hud.show_banner(tr("¡La arena se achica!"), 1.2, Color(1, 0.45, 0.4))
			_clamp_players_to_arena(_applied_shrink)


func _clamp_players_to_arena(steps: int) -> void:
	var rect := GameRules.arena_rect_at(steps)
	var pad := GameRules.PLAYER_COLLISION_RADIUS + GameRules.WALL_THICKNESS
	var inner := rect.grow(-pad)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return
	for child in players_node.get_children():
		if not child is Player:
			continue
		var p: Player = child
		p.global_position.x = clampf(p.global_position.x, inner.position.x, inner.end.x)
		p.global_position.y = clampf(p.global_position.y, inner.position.y, inner.end.y)


## Helper: spawns un proyectil en el mundo
func spawn_projectile(projectile: Projectile) -> void:
	projectiles_node.add_child(projectile)


## Punto único para disparar: local o replicado por red.
func fire_projectile(caster: Player, ability: UsableAbility, pos: Vector2, dir: Vector2, el: int, d: int, masa: float, speed_px: float, kind: int, extra: Dictionary = {}) -> void:
	if GameRules.shot_mass_scales_with_owner and caster != null:
		masa *= caster.masa / GameRules.DEFAULT_MASA
	if Net.is_networked():
		_spawn_projectile_networked.rpc(pos, dir, caster.get_multiplayer_authority(), caster.ataque, el, d, masa, speed_px, kind, extra)
		return
	var projectile: Projectile = PROJECTILE_SCENE.instantiate()
	projectile.initialize(pos, dir, caster.get_multiplayer_authority(), caster.ataque, ability, caster, el, d, masa, speed_px, kind)
	projectile.apply_extra(extra)
	spawn_projectile(projectile)


## Onda expansiva (Temblor y Vendaval): local o replicada por red, como los tiros.
## data: radius, damage, push, cut, source, element.
func fire_ring(caster: Player, data: Dictionary) -> void:
	var d := data.duplicate()
	d["owner_id"] = caster.get_multiplayer_authority()
	d["ataque"] = caster.ataque
	d["masa"] = caster.masa
	if Net.is_networked():
		_spawn_ring_networked.rpc(caster.global_position, d)
		return
	_spawn_ring(caster.global_position, d, caster)


@rpc("any_peer", "call_local", "reliable")
func _spawn_ring_networked(origin: Vector2, data: Dictionary) -> void:
	_spawn_ring(origin, data, null)


func _spawn_ring(origin: Vector2, data: Dictionary, caster: Player) -> void:
	var el := int(data.get("element", 2))
	var pal := GameRules.element_palette(el)
	data["color"] = pal[1]
	data["source_player"] = caster
	data["pillars"] = obstacles()
	var ring := ShockRing.new()
	projectiles_node.add_child(ring)
	ring.setup(origin, data)
	Fx.burst(self, origin, pal[0], 24, 480.0, 6.0, 0.45)
	if el == 2:
		Fx.shake(self, 0.55)
		Sfx.play("explode", 0.8)


func _update_hud() -> void:
	var hud = get_node_or_null("MobileHUD")
	if hud == null or not hud.has_method("set_timer"):
		return
	var left := GameRules.MATCH_DURATION
	if Game.active_mode and Game.active_mode.has_method("time_left"):
		left = Game.active_mode.time_left()
	hud.set_timer(left)
	if _local_player and is_instance_valid(_local_player):
		hud.update_cooldowns(_local_player.loadout)


## Maneja el fin del duelo y muestra la pantalla de resultados
func _bind_local_hud() -> void:
	var hud = get_node_or_null("MobileHUD")
	if hud == null:
		return
	var local_player: Player = null
	for child in players_node.get_children():
		if child is Player and not (child.has_meta("is_dummy") and child.get_meta("is_dummy")):
			if Net.is_offline() or Net.has_authority(child):
				local_player = child
				break
	if local_player and not local_player.health_changed.is_connected(hud.update_health):
		_local_player = local_player
		local_player.health_changed.connect(hud.update_health)
		hud.update_health(local_player.current_health, local_player.max_health)
		hud.sync_ability_buttons(local_player.loadout)
		hud.set_player_info(0, local_player.pelotita_id, local_player.elemento)
	for child in players_node.get_children():
		if child is Player and child != local_player and _rival_player != child:
			_rival_player = child
			child.health_changed.connect(hud.update_rival_health)
			hud.update_rival_health(child.current_health, child.max_health)
			hud.set_player_info(1, child.pelotita_id, child.elemento)
			_apply_theme(_theme_from_players(child))


func _local_results_id() -> int:
	if Net.is_networked():
		return Net.local_peer_id
	return 0


const RESULTS_DELAY := 0.9


func _on_duel_ended(winner_id: int) -> void:
	print("[ArenaDuelo] Duelo finalizado, mostrando resultados")
	var won := winner_id == _my_id
	Game.controls_locked = true
	if _pause:
		_pause.set_enabled(false)
	Sfx.music("")
	Sfx.play("win" if won else "lose", 0.9, 0.0)
	var before: Dictionary = Progression.selected_pelotita().duplicate(true)
	var opp_level := int(Game.match_config.get("bot_level", 1))
	if Net.is_networked():
		opp_level = _online_rival_level()
	var bonus := 0
	var camp := int(Game.match_config.get("campaign_index", -1))
	var mult := 1
	if camp >= 0 and not Net.is_networked():
		var beaten_before := Campaign.beaten(Progression.selected_pelotita())
		if won:
			bonus = Campaign.record_win(Progression.selected_pelotita(), camp)
		else:
			Campaign.record_loss(Progression.selected_pelotita(), camp)
		# Solo la primera victoria contra un rival da XP simple; derrotas y repeticiones, el doble.
		if not (won and Campaign.beaten(Progression.selected_pelotita()) > beaten_before):
			mult = GameRules.REPEAT_XP_MULT
	var result: Dictionary = Progression.award_xp_for_match(Progression.selected_id, won, opp_level, bonus, mult)
	result["bonus"] = bonus
	if camp >= 0 and not Net.is_networked():
		result["campaign_index"] = camp
		result["campaign_beaten"] = Campaign.beaten(Progression.selected_pelotita())
	result["before_level"] = int(before.get("level", 1))
	result["before_xp"] = int(before.get("experience", 0))
	result["points"] = _points_gained(before.get("skill_points", {}), Progression.selected_pelotita().get("skill_points", {}))
	print("[ArenaDuelo] XP: +%s" % result.get("xp_gained", 0))
	# Un respiro para ver la explosión antes del cartel (tiempo real: ignora la cámara lenta).
	await get_tree().create_timer(RESULTS_DELAY, true, false, true).timeout
	if not is_inside_tree() or not is_instance_valid(results_screen):
		return
	results_screen.show_results(winner_id, _my_id, result)


func _points_gained(before: Dictionary, after: Dictionary) -> Dictionary:
	var out := {}
	for el in after:
		var diff := int(after[el]) - int(before.get(el, 0))
		if diff > 0:
			out[int(el)] = diff
	return out


## RPC: Spawn de proyectil replicado en red
@rpc("any_peer", "call_local", "reliable")
func _spawn_projectile_networked(
	spawn_pos: Vector2,
	direction: Vector2,
	owner_id: int,
	owner_ataque: int,
	element: int,
	d: int = 20,
	masa_stat: float = 1.0,
	speed_px: float = 0.0,
	kind: int = 0,
	extra: Dictionary = {}
) -> void:
	var projectile = PROJECTILE_SCENE.instantiate()
	if projectile is Projectile:
		projectile.initialize(
			spawn_pos,
			direction,
			owner_id,
			owner_ataque,
			null,
			null,
			element,
			d,
			masa_stat,
			speed_px,
			kind
		)
		projectile.apply_extra(extra)
		projectile.set_multiplayer_authority(owner_id)
		spawn_projectile(projectile)
		print("[ArenaDuelo] Proyectil spawneado en red: owner=%d, pos=%v" % [owner_id, spawn_pos])
