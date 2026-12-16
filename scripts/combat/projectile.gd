extends Area2D
class_name Projectile
## Pelotita de habilidad: masa, daño D, cancelación vs tiros rivales.

@export var speed: float = 420.0
@export var lifetime: float = 5.0
@export var pierce: bool = false

var direction: Vector2 = Vector2.RIGHT
var owner_id: int = -1
var owner_ataque: int = 50
var traveled_time: float = 0.0
var shot_element: int = 0
var steer_frac: float = 0.0
var shot_damage: int = 20
var masa: float = 1.0
var masa_inicial: float = 1.0

var source_ability: UsableAbility = null
var source_player = null  # Player type - untyped to avoid circular dependency

## Variante del proyectil: tiro común, bola de fuego (explota en área) u ola (atraviesa y empuja).
enum Kind { SHOT, FIREBALL, WAVE }
var kind: int = Kind.SHOT
var size_mult: float = 1.0
var aoe_radius: float = 0.0
var aoe_damage: int = 0
## Extras de las especiales (ver apply_extra): quieto, orbitando, aspecto y empuje.
var stationary: bool = false
var orbit_radius: float = 0.0
var orbit_spin: float = 0.0
var orbit_angle: float = 0.0
var push_mult: float = 1.0
var look: String = ""
var _spin_rate: float = 6.0
## Rebote: veces que rebota en paredes y obstáculos antes de romperse.
var bounces_left: int = 0
## Corriente: sale lenta y a los burst_at segundos acelera de golpe a burst_speed.
var burst_at: float = 0.0
var burst_speed: float = 0.0
var _burst_done: bool = false
## Campo quieto que no choca con nada ni desaparece al tocarlo: "vortex" (Remolino) o "puddle" (Charco).
var field: String = ""
var field_radius: float = 0.0
var field_force: float = 0.0

## Estallido: el lanzaminas avanza y cada mine_gap px suelta una mina y gira hacia el rival.
## No choca con nada; las minas (field "mine") explotan solas al cumplirse la mecha.
var mines_left: int = 0
var mine_gap: float = 170.0
var mine_fuse: float = 1.2
var mine_dmg: int = 0
var mine_radius: float = 95.0
var _mine_dist: float = 0.0

## Estallido: cuánto gira como mucho hacia el rival en cada mina, y cuánto al azar.
const MINE_TURN := 1.1
const MINE_JITTER := 0.3

## Remolino: cuánto de su propio empuje le saca a la pelotita rival (en el centro).
const VORTEX_PULL := 0.6
## Remolino: un tiro rival que llega al ojo se deshace.
const VORTEX_EYE := 30.0
## Charco: la pelotita rival acelera y frena con esta fracción de lo normal…
const PUDDLE_ACCEL := 0.4
## …y los golpes que recibe encima la empujan esto más.
const PUDDLE_IMPACT := 1.4

var _glow: Sprite2D
var _core: Sprite2D
var _trail: Line2D
var _hit_bodies: Array = []

const GLOW_SHADER := preload("res://assets/shaders/glow.gdshader")


func _ready() -> void:
	add_to_group("projectiles")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_build_visual()
	_sync_mass_visual()
	# En red, el lanzaminas solo existe de verdad en quien lo tiró: las minas llegan a todos.
	if mines_left > 0 and Net.is_networked() and not Net.has_authority(self):
		visible = false


func _build_visual() -> void:
	var col := GameRules.shot_color(shot_element)
	var pal := GameRules.element_palette(shot_element)
	_trail = Line2D.new()
	_trail.top_level = true
	_trail.width = 16.0 * size_mult
	_trail.default_color = Color(pal[0], 0.55)
	var grad := Gradient.new()
	grad.set_color(0, Color(pal[0], 0.0))
	grad.set_color(1, Color(pal[1], 0.7))
	_trail.gradient = grad
	_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.z_index = 4
	add_child(_trail)
	_glow = Sprite2D.new()
	_glow.texture = BallVisual.white_texture()
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("core", pal[1])
	_glow.material = mat
	_glow.scale = Vector2.ONE * (60.0 / 64.0)
	_glow.z_index = 5
	add_child(_glow)
	if kind == Kind.WAVE:
		_glow.scale = Vector2(0.55, 1.4) * size_mult
		_glow.rotation = direction.angle()
	match look:
		"rock":
			_glow.scale = Vector2(1.05, 0.85) * (60.0 / 64.0)
			_spin_rate = 1.2
			_trail.visible = false
			mat.set_shader_parameter("tint", Color(0.55, 0.42, 0.3))
		"bubble":
			_glow.modulate = Color(1, 1, 1, 0.75)
			_spin_rate = 0.8
		"tornado":
			_glow.scale = Vector2(1.0, 0.6) * (60.0 / 64.0)
			_spin_rate = 16.0
		"flame":
			_spin_rate = 10.0
		"vortex":
			_glow.scale = Vector2(1.0, 1.0) * (60.0 / 64.0)
			_glow.modulate = Color(1, 1, 1, 0.8)
			_spin_rate = 9.0
		"puddle":
			_glow.modulate = Color(1, 1, 1, 0.45)
			_glow.scale = Vector2(1.0, 0.8) * (60.0 / 64.0)
			_glow.z_index = -1
			_spin_rate = 0.3
		"mine":
			_glow.scale = Vector2.ONE * (60.0 / 64.0)
			_spin_rate = 0.0
		"minelayer":
			_spin_rate = 14.0
		"current":
			_glow.scale = Vector2(1.2, 0.7) * (60.0 / 64.0)
			_glow.rotation = direction.angle()
			_spin_rate = 0.0
	if stationary:
		_trail.visible = false


func _process(_delta: float) -> void:
	if _trail == null:
		return
	var pts := _trail.points
	pts.append(global_position)
	var max_pts := 7 if kind != Kind.WAVE else 3
	while pts.size() > max_pts:
		pts.remove_at(0)
	_trail.points = pts
	if _glow and kind != Kind.WAVE:
		_glow.rotation += _delta * _spin_rate
	if stationary and _glow and field == "":
		_glow.modulate.a = 0.75 + 0.25 * sin(traveled_time * 9.0)
	if field == "mine" and _glow:
		# La mina titila cada vez más rápido hasta explotar.
		var left := maxf(lifetime - traveled_time, 0.0)
		_glow.modulate.a = 0.55 + 0.45 * sin(traveled_time * lerpf(26.0, 8.0, clampf(left / lifetime, 0.0, 1.0)))
	elif field != "" and _glow:
		# El campo se apaga en el último medio segundo, para que se vea que termina.
		_glow.modulate.a = (0.8 if field == "vortex" else 0.45) * clampf((lifetime - traveled_time) / 0.5, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if orbit_radius > 0.0:
		var center = _owner_body()
		if center == null:
			queue_free()
			return
		orbit_angle += orbit_spin * delta
		var target: Vector2 = center.global_position + Vector2.from_angle(orbit_angle) * orbit_radius
		direction = Vector2.from_angle(orbit_angle + PI * 0.5 * signf(orbit_spin))
		global_position = target
	elif not stationary:
		if steer_frac > 0.0:
			_steer_toward_enemy(delta)
		if burst_at > 0.0 and not _burst_done and traveled_time >= burst_at:
			_burst_done = true
			speed = burst_speed
			Fx.ring(get_parent(), global_position, GameRules.element_palette(shot_element)[1], 34.0, 0.2, 5.0)
			Sfx.play("shoot", 0.5, 0.2)
		position += direction * speed * delta
		if mines_left > 0:
			_mine_tick(delta)
			if is_queued_for_deletion():
				return
	if field != "":
		_field_tick(delta)
	traveled_time += delta
	if traveled_time >= lifetime:
		_explode(false)
		queue_free()


## Efecto (y daño en área de la bola de fuego) al terminar el tiro.
func _explode(on_wall: bool) -> void:
	if is_queued_for_deletion():
		return
	var arena := get_parent()
	var pal := GameRules.element_palette(shot_element)
	if aoe_radius > 0.0:
		var big := aoe_radius >= 100.0
		Fx.burst(arena, global_position, pal[0], 26 if big else 12, 420.0 if big else 260.0, 7.0, 0.55)
		Fx.ring(arena, global_position, pal[1], aoe_radius, 0.4, 8.0)
		Fx.shake(self, 0.35 if big else 0.15)
		Sfx.play("explode", 1.0 if big else 0.6)
		_apply_aoe()
	elif on_wall:
		Fx.burst(arena, global_position, pal[0], 10, 220.0, 4.0, 0.35)
		Fx.ring(arena, global_position, pal[1], 26.0 * size_mult, 0.22, 4.0)
		Sfx.play("wall", 0.35, 0.2)


func _apply_aoe() -> void:
	if aoe_damage <= 0 or aoe_radius <= 0.0:
		return
	if Net.is_networked() and not Net.has_authority(self):
		return
	var pillars := _arena_pillars()
	for node in get_tree().get_nodes_in_group("players"):
		if not node is Player or _is_owner_player(node):
			continue
		var p: Player = node
		var away := p.global_position - global_position
		var dist := away.length()
		if dist > aoe_radius + GameRules.PLAYER_COLLISION_RADIUS:
			continue
		# Los pilares cortan la explosión: detrás de uno no llega.
		if GameRules.line_blocked(global_position, p.global_position, pillars, GameRules.PILLAR_RADIUS - 4.0):
			continue
		var falloff := clampf(1.0 - dist / (aoe_radius * 1.4), 0.35, 1.0)
		var dmg := int(round(GameRules.compute_shot_damage(aoe_damage, owner_ataque, p.defensa, 1.0, 1.0) * falloff))
		var push := (away.normalized() if dist > 1.0 else direction) * 380.0 * falloff
		p.take_damage(dmg, owner_id, push, "mine" if field == "mine" else "fireball_aoe", masa_inicial)


func _arena_pillars() -> Array:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("obstacles"):
			return n.obstacles()
		if n.has_method("pillar_positions"):
			return n.pillar_positions()
		n = n.get_parent()
	return []


func _on_body_entered(body: Node2D) -> void:
	if field != "" or mines_left > 0:
		return
	if body is StaticBody2D:
		if stationary or orbit_radius > 0.0:
			return
		if bounces_left > 0:
			_bounce()
			return
		_explode(true)
		queue_free()
		return
	if body in _hit_bodies:
		return
	if body is Player and body != source_player:
		if Net.is_networked() and body.get_multiplayer_authority() == owner_id:
			return
		if Net.is_networked() and not Net.has_authority(self):
			if not pierce:
				queue_free()
			return
		var shot_v := direction * speed
		var n := body.global_position - global_position
		var deltas := GameRules.elastic_deltas(body.velocity, body.masa, shot_v, masa, n)
		var impact: Vector2 = deltas.a * push_mult
		var final_damage = GameRules.compute_shot_damage(
			shot_damage, owner_ataque, body.defensa, masa, masa_inicial
		)
		if kind == Kind.FIREBALL or aoe_radius > 0.0:
			body.take_damage(final_damage, owner_id, impact, "fireball")
			_explode(false)
			queue_free()
			return
		_hit_bodies.append(body)
		body.take_damage(final_damage, owner_id, impact, ["shot", "fireball", "wave"][kind] + "_" + str(shot_element))
		Fx.burst(get_parent(), global_position, GameRules.element_palette(shot_element)[1], 8, 200.0, 4.0, 0.3)
		if source_ability and source_player:
			source_ability.on_hit_enemy(source_player, body, self)
		if not pierce:
			queue_free()


func _on_area_entered(area: Area2D) -> void:
	if not area is Projectile:
		return
	var other: Projectile = area
	if field != "" or other.field != "" or mines_left > 0 or other.mines_left > 0:
		return
	if _same_side(other):
		return
	if is_queued_for_deletion() or other.is_queued_for_deletion():
		return
	if get_instance_id() > other.get_instance_id():
		return
	var result := GameRules.resolve_shot_masses(masa, shot_element, other.masa, other.shot_element)
	masa = float(result.a)
	other.masa = float(result.b)
	_sync_mass_visual()
	other._sync_mass_visual()
	var mid := (global_position + other.global_position) * 0.5
	Fx.burst(get_parent(), mid, Color(1, 1, 1, 0.9), 10, 260.0, 4.0, 0.3)
	Fx.ring(get_parent(), mid, GameRules.element_palette(shot_element)[1], 34.0, 0.25, 4.0)
	Sfx.play("hit", 0.5, 0.25)
	if masa <= 0.01:
		queue_free()
	if other.masa <= 0.01:
		other.queue_free()


func initialize(spawn_pos: Vector2, spawn_dir: Vector2, owner_peer_id: int, ataque_stat: int = 50, ability: UsableAbility = null, player = null, element: int = 0, d: int = 20, masa_stat: float = 1.0, speed_px: float = 0.0, p_kind: int = Kind.SHOT) -> void:
	position = spawn_pos
	direction = spawn_dir.normalized()
	owner_id = owner_peer_id
	owner_ataque = ataque_stat
	source_ability = ability
	source_player = player
	shot_element = element
	shot_damage = d
	masa = masa_stat
	masa_inicial = masa_stat
	steer_frac = GameRules.shot_steer_frac(element)
	speed = speed_px if speed_px > 0.0 else GameRules.shot_speed_px(GameRules.PIXELS_PER_METER, element)
	lifetime = GameRules.SHOT_LIFETIME
	kind = p_kind
	match kind:
		Kind.FIREBALL:
			size_mult = 1.9
			aoe_radius = GameRules.FIREBALL_RADIUS
			aoe_damage = GameRules.FIREBALL_AOE_DAMAGE
		Kind.WAVE:
			size_mult = 2.6
			pierce = true
			lifetime = GameRules.WAVE_LIFETIME
	_sync_mass_visual()


## Ajustes de las especiales. Claves: size, life, pierce, steer, stationary,
## orbit (radio), spin (rad/s), phase (ángulo inicial), aoe (radio), aoe_dmg, push, look.
func apply_extra(extra: Dictionary) -> void:
	if extra.is_empty():
		return
	size_mult = float(extra.get("size", size_mult))
	lifetime = float(extra.get("life", lifetime))
	pierce = bool(extra.get("pierce", pierce))
	steer_frac = float(extra.get("steer", steer_frac))
	stationary = bool(extra.get("stationary", false))
	orbit_radius = float(extra.get("orbit", 0.0))
	orbit_spin = float(extra.get("spin", 4.0))
	orbit_angle = float(extra.get("phase", 0.0))
	aoe_radius = float(extra.get("aoe", aoe_radius))
	aoe_damage = int(extra.get("aoe_dmg", aoe_damage))
	push_mult = float(extra.get("push", 1.0))
	look = str(extra.get("look", ""))
	bounces_left = int(extra.get("bounces", 0))
	burst_at = float(extra.get("burst_at", 0.0))
	burst_speed = float(extra.get("burst_speed", speed))
	field = str(extra.get("field", ""))
	field_radius = float(extra.get("field_radius", 0.0))
	field_force = float(extra.get("field_force", 0.0))
	mines_left = int(extra.get("mines", 0))
	mine_gap = float(extra.get("mine_gap", mine_gap))
	mine_fuse = float(extra.get("mine_fuse", mine_fuse))
	mine_dmg = int(extra.get("mine_dmg", 0))
	mine_radius = float(extra.get("mine_radius", mine_radius))
	if mines_left > 0:
		pierce = true
		steer_frac = 0.0
	if field != "":
		stationary = true
		pierce = true
	_sync_mass_visual()


## Rebote en una pared o un obstáculo: refleja la dirección según la superficie más cercana.
func _bounce() -> void:
	bounces_left -= 1
	var n := _surface_normal()
	if direction.dot(n) < 0.0:
		direction = direction - 2.0 * direction.dot(n) * n
	position += n * 6.0
	var pal := GameRules.element_palette(shot_element)
	Fx.ring(get_parent(), global_position, pal[1], 22.0 * size_mult, 0.18, 4.0)
	Sfx.play("wall", 0.3, 0.25)


## Normal de la superficie que tocó: el obstáculo redondo más cercano o la pared del campo.
func _surface_normal() -> Vector2:
	var p := global_position
	var best := Vector2.ZERO
	var best_gap := INF
	for o in _arena_pillars():
		var c := Vector2(o.x, o.y)
		var r: float = o.z if o is Vector3 else GameRules.PILLAR_RADIUS
		var gap := p.distance_to(c) - r
		if gap < best_gap:
			best_gap = gap
			best = (p - c).normalized()
	var shrink: int = Game.active_mode.shrink_steps if Game.active_mode else 0
	var rect := GameRules.arena_rect_at(shrink).grow(-GameRules.WALL_THICKNESS)
	var walls := [[p.x - rect.position.x, Vector2.RIGHT], [rect.end.x - p.x, Vector2.LEFT],
		[p.y - rect.position.y, Vector2.DOWN], [rect.end.y - p.y, Vector2.UP]]
	for w in walls:
		if float(w[0]) < best_gap:
			best_gap = float(w[0])
			best = w[1]
	return best if best != Vector2.ZERO else -direction


## Campos: el Remolino atrae a la pelotita rival y a sus tiros; el Charco la deja resbalando.
func _field_tick(delta: float) -> void:
	if field == "mine":
		return
	var center := global_position
	var fade := clampf((lifetime - traveled_time) / 0.5, 0.0, 1.0)
	for node in get_tree().get_nodes_in_group("players"):
		if not node is Player or _is_owner_player(node):
			continue
		var pl: Player = node
		var to := center - pl.global_position
		var d := to.length()
		if d > field_radius + GameRules.PLAYER_COLLISION_RADIUS:
			continue
		if field == "puddle":
			pl.puddle_t = 0.15
			continue
		if d < 6.0:
			continue
		if not (Net.is_offline() or Net.has_authority(pl)) and not pl._is_dummy():
			continue
		var max_speed: float = pl._max_speed_px()
		var pull: float = pl._acceleration(max_speed) * field_force * clampf(1.0 - d / (field_radius * 1.5), 0.25, 1.0) * fade
		pl.velocity += to / d * pull * delta
	if field != "vortex":
		return
	for node in get_tree().get_nodes_in_group("projectiles"):
		if node == self or not node is Projectile:
			continue
		var pr: Projectile = node
		if pr.field != "" or pr.stationary or pr.orbit_radius > 0.0 or _same_side(pr) or pr.is_queued_for_deletion():
			continue
		var to := center - pr.global_position
		var d := to.length()
		if d > field_radius:
			continue
		if d < VORTEX_EYE:
			Fx.burst(get_parent(), pr.global_position, Color(1, 1, 1, 0.8), 8, 200.0, 4.0, 0.3)
			pr.queue_free()
			continue
		var v := pr.direction * pr.speed + to / d * pr.speed * 2.2 * fade * delta
		pr.direction = v.normalized()


## Estallido: avanza, y al recorrer mine_gap (o al llegar a una pared) suelta una mina y gira.
func _mine_tick(delta: float) -> void:
	_mine_dist += speed * delta
	var shrink: int = Game.active_mode.shrink_steps if Game.active_mode else 0
	var rect := GameRules.arena_rect_at(shrink).grow(-GameRules.WALL_THICKNESS - 30.0)
	var at_wall := not rect.has_point(global_position + direction * 24.0)
	if _mine_dist < mine_gap and not at_wall:
		return
	global_position = Vector2(clampf(global_position.x, rect.position.x, rect.end.x), clampf(global_position.y, rect.position.y, rect.end.y))
	_drop_mine()
	mines_left -= 1
	_mine_dist = 0.0
	if mines_left <= 0:
		queue_free()
		return
	# Gira hacia la pelotita rival, con un poco de azar; si no hay rival, al azar.
	var turn := randf_range(-0.8, 0.8)
	for node in get_tree().get_nodes_in_group("players"):
		if node is Player and not _is_owner_player(node):
			var want: float = (node.global_position - global_position).angle()
			turn = clampf(wrapf(want - direction.angle(), -PI, PI), -MINE_TURN, MINE_TURN)
			break
	direction = direction.rotated(turn + randf_range(-MINE_JITTER, MINE_JITTER))
	# Si el giro igual lo deja contra la pared, que vuelva hacia el centro.
	if not rect.has_point(global_position + direction * 60.0):
		direction = (rect.get_center() - global_position).normalized()


func _drop_mine() -> void:
	if Net.is_networked() and not Net.has_authority(self):
		return
	var owner := _owner_body()
	if owner == null or not owner.has_method("find_arena"):
		return
	var arena = owner.find_arena()
	if arena == null:
		return
	arena.fire_projectile(owner, source_ability, global_position, direction, shot_element, 0, 1.5, 0.0, Kind.SHOT,
		{"field": "mine", "field_radius": mine_radius, "life": mine_fuse, "aoe": mine_radius,
		"aoe_dmg": mine_dmg, "size": 1.3, "look": "mine"})
	Sfx.play("shoot", 0.4, 0.3)


func _owner_body() -> Node2D:
	if source_player != null and is_instance_valid(source_player):
		return source_player
	for node in get_tree().get_nodes_in_group("players"):
		if node is Player and node.get_multiplayer_authority() == owner_id:
			return node
	return null


func _same_side(other: Projectile) -> bool:
	if source_player != null and other.source_player != null:
		return source_player == other.source_player
	return owner_id == other.owner_id


func _sync_mass_visual() -> void:
	var factor := sqrt(maxf(masa, 0.0) / maxf(masa_inicial, 0.01))
	if stationary:
		# Las piezas de muro no se achican (abrirían huecos): se van apagando.
		scale = Vector2.ONE * size_mult
		modulate.a = lerpf(0.35, 1.0, clampf(factor, 0.0, 1.0))
		return
	scale = Vector2.ONE * maxf(factor, 0.15) * size_mult


func _steer_toward_enemy(delta: float) -> void:
	var target := _nearest_enemy()
	if target == null:
		return
	var vel := direction * speed
	vel = GameRules.steer_shot_velocity(vel, target.global_position - global_position, delta, steer_frac)
	speed = vel.length()
	if speed > 0.001:
		direction = vel / speed


func _nearest_enemy() -> Player:
	var best: Player = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("players"):
		if not node is Player:
			continue
		var p: Player = node
		if _is_owner_player(p):
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _is_owner_player(p: Player) -> bool:
	if source_player != null:
		return p == source_player
	return p.get_multiplayer_authority() == owner_id
