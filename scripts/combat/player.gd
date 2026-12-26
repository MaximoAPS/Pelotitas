extends CharacterBody2D
class_name Player
## Controlador de jugador/pelotita en duelo
##
## Responsabilidades:
## - Movimiento top-down
## - Vida y daño
## - Usar habilidades del loadout
## - Sincronización de red

signal health_changed(new_health: int, max_health: int)
signal died()

@export var max_health: int = 100

@export_group("Stats")
@export var ataque: int = 50
@export var defensa: int = 50
@export var velocidad: float = 50.0
@export var masa: float = 1.0

@export_group("Movement Tuning")
@export var aceleracion: float = 0.0  # 0 = vmax / GameRules.ACCEL_TIME_TO_MAX
@export var friccion: float = 0.0
@export var rebote_jugador: float = 1.0
@export var rebote_min_impulse: float = 50.0

var speed_m_s: float = 1.0
var current_health: int = 100:
	set(value):
		if current_health == value:
			return
		var was_alive := current_health > 0
		var lost := current_health - value
		current_health = value
		if lost > 0 and was_alive and is_inside_tree():
			_damage_feedback(lost)
		health_changed.emit(current_health, max_health)
		if was_alive and current_health <= 0:
			_die()
var pelotita_id: String = ""
var player_index: int = 0
var elemento: int = 0
var loadout = null  # Loadout type - untyped to avoid circular dependency
var last_wall_collision_speed: float = 0.0
## Pausa entre quemaduras de un obstáculo que quema.
var _hot_cd: float = 0.0
var _rmb_held: bool = false
var pre_slide_velocity: Vector2 = Vector2.ZERO
var _pre_slide_frame: int = -1
var _aim_hint: Line2D
## IA del rival (null = jugador humano o dummy quieto).
var brain = null  # BotBrain (o LegacyBotBrain en las simulaciones)
var visual: BallVisual
var _mood_t: float = 0.0
## Modificadores de la pasiva equipada (ver StatPassive).
var mods: Dictionary = {}
var _regen_acc: float = 0.0

## Botón anticipado: un toque hecho hasta PRESS_BUFFER segundos antes de que termine
## la recarga no se pierde; sale solo, una vez, en cuanto la habilidad está lista.
## Es solo para el jugador local: la IA llama a loadout.use_ability() como siempre.
const PRESS_BUFFER: float = 0.1
var _pending_slot: int = -1
var _pending_aim: Vector2 = Vector2.ZERO

## Red: el dueño manda posición y velocidad 20 veces por segundo (ver
## player_prefab.tscn). El otro jugador no salta de un envío al siguiente:
## predice con la velocidad y se acerca suave a esa posición.
const NET_SMOOTH: float = 18.0      # qué tan rápido alcanza la posición predicha
const NET_SNAP_PX: float = 220.0    # más lejos que esto, salta de una
const NET_MAX_PREDICT: float = 0.15 # segundos que predice sin envíos nuevos
var net_pos: Vector2 = Vector2.ZERO:
	set(value):
		net_pos = value
		_net_age = 0.0
		_net_has = true
var net_vel: Vector2 = Vector2.ZERO
var _net_age: float = 0.0
var _net_has: bool = false


func _ready() -> void:
	add_to_group("players")
	current_health = max_health
	TouchInput.ability_fired.connect(_on_ability_fired)
	if has_node("HealthBar"):
		health_changed.connect(_on_own_health_bar)
	visual = BallVisual.new()
	visual.radius = GameRules.PLAYER_COLLISION_RADIUS
	visual.element = elemento
	add_child(visual)
	_aim_hint = Line2D.new()
	_aim_hint.width = 7.0
	_aim_hint.default_color = Color(1.0, 0.92, 0.35, 0.9)
	_aim_hint.z_index = 8
	_aim_hint.visible = false
	add_child(_aim_hint)


func _acceleration(max_speed: float) -> float:
	var a := aceleracion if aceleracion > 0.0 else GameRules.acceleration_for(max_speed)
	return a * (Projectile.PUDDLE_ACCEL if puddle_t > 0.0 else 1.0)


## Encima de un Charco rival los golpes empujan más.
func impact_mult() -> float:
	return Projectile.PUDDLE_IMPACT if puddle_t > 0.0 else 1.0


func _max_speed_px() -> float:
	return speed_m_s * GameRules.PIXELS_PER_METER * mod("vmax")


func mod(key: String, default_value: float = 1.0) -> float:
	return float(mods.get(key, default_value))


## Pad + friction. Parallel accel cannot be positive while faster than vmax.
func _apply_drive(input_dir: Vector2, delta: float) -> void:
	var max_speed := _max_speed_px()
	var effective_accel := _acceleration(max_speed)
	# Más rápido que vmax (después de un choque o un empujón): el stick empuja como antes,
	# así el arranque ágil no frena ni estira los golpes contra pelotitas y paredes.
	var slow_down := GameRules.overspeed_decel(max_speed) * (Projectile.PUDDLE_ACCEL if puddle_t > 0.0 else 1.0)
	if velocity.length() > max_speed:
		effective_accel = minf(effective_accel, slow_down)
	var had_input := input_dir.length() > 0.01
	var dir := input_dir.normalized() if had_input else Vector2.ZERO
	var a_net := GameRules.compose_drive_accel(velocity, dir, max_speed, effective_accel, slow_down)
	velocity += a_net * delta


func get_combat_id() -> int:
	if Net.is_networked():
		return get_multiplayer_authority()
	return player_index


func _is_dummy() -> bool:
	return has_meta("is_dummy") and get_meta("is_dummy")


func _on_own_health_bar(current: int, maximum: int) -> void:
	var bar = get_node_or_null("HealthBar")
	if bar:
		bar.max_value = maximum
		bar.value = current


func is_local_human() -> bool:
	return not _is_dummy() and (Net.is_offline() or Net.has_authority(self))


func set_element_visual(el: int) -> void:
	elemento = el
	if visual:
		visual.set_element(el)


func _process(delta: float) -> void:
	_update_visual(delta)
	if _aim_hint == null:
		return
	if not is_local_human() or not TouchInput.is_aiming_ability():
		_aim_hint.visible = false
		return
	var offset := TouchInput.get_ability_aim_offset()
	if offset.length() < 8.0:
		_aim_hint.visible = false
		return
	var dir := offset.normalized()
	_aim_hint.visible = true
	_aim_hint.points = PackedVector2Array([dir * 34.0, dir * 190.0])


func _update_visual(delta: float) -> void:
	if visual == null:
		return
	var local := is_local_human() or has_meta("show_as_local")
	visual.marker_color = Color(1, 1, 1, 0.7) if local else Color(1, 0.35, 0.35, 0.45)
	visual.marker_local = local
	visual.velocity_hint = velocity
	_mood_t = maxf(0.0, _mood_t - delta)
	if current_health <= 0:
		visual.mood = "dizzy"
	elif Game.active_mode and not Game.active_mode.match_running and Game.current_state == Game.GameState.POST_DUEL:
		visual.mood = "win"
	elif _mood_t > 0.0 or (is_local_human() and TouchInput.is_aiming_ability()):
		visual.mood = "aim"
	else:
		visual.mood = ""
	if is_local_human() and TouchInput.is_aiming_ability() and TouchInput.get_ability_aim_offset().length() > 8.0:
		visual.look_dir = TouchInput.get_ability_aim_offset().normalized()
	else:
		var foe := _nearest_foe()
		if foe:
			visual.look_dir = (foe.global_position - global_position).normalized()
		elif velocity.length() > 20.0:
			visual.look_dir = velocity.normalized()


func _nearest_foe() -> Player:
	var best: Player = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("players"):
		if node == self or not node is Player:
			continue
		var d := global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _controls_blocked() -> bool:
	return Game.controls_locked or current_health <= 0


func _physics_process(delta: float) -> void:
	puddle_t = maxf(0.0, puddle_t - delta)
	var is_dummy = _is_dummy()
	if not is_dummy and Net.is_networked() and not Net.has_authority(self):
		_follow_network(delta)
		return
	if not is_dummy:
		_handle_input(delta)
	else:
		_handle_dummy_ai(delta)
	_tick_regen(delta)
	pre_slide_velocity = velocity
	_pre_slide_frame = Engine.get_physics_frames()
	move_and_slide()
	_handle_wall_collisions(pre_slide_velocity)
	_handle_player_collisions()
	if Net.is_networked() and not is_dummy:
		net_pos = position
		net_vel = velocity


## Jugador remoto: predice dónde está con la última posición y velocidad
## recibidas y se acerca suave, así 20 envíos por segundo no se ven a saltos.
func _follow_network(delta: float) -> void:
	if not _net_has:
		return
	_net_age += delta
	var target := net_pos + net_vel * minf(_net_age, NET_MAX_PREDICT)
	if position.distance_to(target) > NET_SNAP_PX:
		position = target
	else:
		position = position.lerp(target, 1.0 - exp(-NET_SMOOTH * delta))
	velocity = net_vel


func _tick_regen(delta: float) -> void:
	var regen := mod("regen", 0.0)
	if regen <= 0.0 or current_health <= 0 or current_health >= max_health or _controls_blocked():
		return
	_regen_acc += regen * delta
	if _regen_acc >= 1.0:
		var whole := int(_regen_acc)
		_regen_acc -= whole
		heal(whole)


func _handle_input(delta: float) -> void:
	if _controls_blocked():
		_clear_pending_press()
		_apply_drive(Vector2.ZERO, delta)
		return
	# Movimiento: prioritizar touch input, fallback a teclado para testing en desktop
	var input_dir = TouchInput.get_move_direction()
	
	if input_dir == Vector2.ZERO:
		# Fallback para testing en desktop
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not TouchInput.virtual_joystick_active and not TouchInput.ability_aiming:
		var mouse_dir = (get_global_mouse_position() - global_position).normalized()
		if mouse_dir.length() > 0.1:
			input_dir = mouse_dir
	
	_apply_drive(input_dir, delta)
	_fire_pending_press()
	# Habilidades: manejadas por señales de TouchInput o teclas de debug
	# RMB or keys 1-2-3 fire toward mouse
	var fire_dir = (get_global_mouse_position() - global_position).normalized()
	var rmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if loadout:
		if Input.is_action_just_pressed("ability_1") or (rmb and not _rmb_held):
			press_ability(0, fire_dir)
		if Input.is_action_just_pressed("ability_2"):
			press_ability(1, fire_dir)
		if Input.is_action_just_pressed("ability_3"):
			press_ability(2, fire_dir)
		if Input.is_action_just_pressed("ability_dash"):
			var dash_dir: Vector2 = input_dir if input_dir.length_squared() > 0.01 else fire_dir
			press_ability(Loadout.DASH_SLOT, dash_dir.normalized())
	_rmb_held = rmb


func _handle_dummy_ai(delta: float) -> void:
	if _controls_blocked():
		_apply_drive(Vector2.ZERO, delta)
		return
	if brain:
		var plan: Dictionary = brain.think(self, delta)
		_apply_drive(plan.move, delta)
		if loadout:
			for f in plan.fire:
				loadout.use_ability(int(f[0]), f[1])
		return
	var ARENA_CENTER = GameRules.arena_center()
	const CENTER_RADIUS = 80.0  # Distance threshold to consider "at center"
	
	# Calculate direction to center
	var to_center = ARENA_CENTER - global_position
	var distance_to_center = to_center.length()
	
	var seek_dir := Vector2.ZERO
	if distance_to_center > CENTER_RADIUS:
		seek_dir = to_center.normalized()
	_apply_drive(seek_dir, delta)


## Daño acumulado por fuente (para balancear con tests/bot_match).
static var damage_stats: Dictionary = {}
## Daño recibido por esta pelotita, por fuente (para tests y balance).
var damage_taken_by: Dictionary = {}
## Choques contra pared que hicieron daño: cantidad y suma de velocidades.
var wall_hits: int = 0
## Segundos que le quedan encima de un Charco rival (lo renueva el charco cada cuadro).
var puddle_t: float = 0.0
var wall_speed_sum: float = 0.0


func take_damage(amount: int, attacker_id: int = -1, impact: Vector2 = Vector2.ZERO, source: String = "", push_masa: float = 0.0) -> void:
	var is_dummy = _is_dummy()
	if not is_dummy and Net.is_networked() and not Net.has_authority(self):
		rpc_take_damage.rpc_id(get_multiplayer_authority(), amount, attacker_id, impact, source, push_masa)
		return
	# En red un golpe del rival puede llegar justo después de terminar la pelea;
	# con el resultado ya decidido no cuenta, así los dos ven la misma vida final.
	if Game.current_state == Game.GameState.POST_DUEL:
		return
	if current_health <= 0 or amount <= 0:
		return
	var mult := mod("dmg_taken") * (mod("wall_dmg") if source == "wall" else 1.0)
	if not is_equal_approx(mult, 1.0):
		amount = maxi(1, int(round(amount * mult)))
	damage_stats[source] = int(damage_stats.get(source, 0)) + mini(amount, current_health)
	damage_taken_by[source] = int(damage_taken_by.get(source, 0)) + mini(amount, current_health)
	current_health = max(0, current_health - amount)
	print("[Player] %s recibió %d de daño, vida: %d/%d" % [pelotita_id, amount, current_health, max_health])
	if impact.length_squared() > 0.0001:
		# Un empujón que no es choque elástico (explosión, onda) compara la masa de
		# quien empuja con la tuya, como un choque: de casi 0 al doble.
		if GameRules.push_scales_with_mass and push_masa > 0.0:
			impact *= GameRules.mass_push_factor(push_masa, masa)
		velocity += impact * impact_mult()


## Respuesta visual/sonora a un golpe (local; el número flota sobre la pelotita).
func _damage_feedback(amount: int) -> void:
	var strength := clampf(amount / 25.0, 0.3, 1.6)
	if visual:
		visual.hit(strength)
	var arena := get_parent()
	var pal := GameRules.element_palette(elemento)
	Fx.number(arena, global_position, amount, Color(1, 0.95, 0.4) if not is_local_human() else Color(1, 0.35, 0.3))
	Fx.impact(arena, global_position, Vector2.RIGHT.rotated(randf() * TAU), pal[1], clampf(strength * 0.7, 0.2, 1.0))
	Fx.burst(arena, global_position, pal[0], 10 + int(strength * 6), 240.0, 5.0, 0.4)
	if amount >= 18 and current_health > 0:
		Fx.hitstop(self, 0.07)
	Fx.shake(self, 0.18 + 0.22 * strength if is_local_human() else 0.1 + 0.1 * strength)
	Sfx.play("hit", 0.6 + 0.3 * strength)
	if is_local_human():
		Sfx.buzz(25 + int(strength * 25))


@rpc("any_peer", "reliable")
func rpc_take_damage(amount: int, attacker_id: int, impact: Vector2, source: String = "", push_masa: float = 0.0) -> void:
	take_damage(amount, attacker_id, impact, source, push_masa)


func heal(amount: int) -> void:
	current_health = min(max_health, current_health + amount)


func _die() -> void:
	print("[Player] %s murió" % pelotita_id)
	var pal := GameRules.element_palette(elemento)
	var arena := get_parent()
	Fx.flash(arena, global_position, Color(1, 1, 1, 0.95), 110.0, 0.22)
	Fx.shards(arena, global_position, pal[0], 18, 560.0)
	Fx.burst(arena, global_position, pal[1], 34, 520.0, 8.0, 0.8)
	Fx.ring(arena, global_position, pal[1], 170.0, 0.55, 12.0)
	Fx.ring(arena, global_position, Color(1, 1, 1, 0.8), 90.0, 0.35, 6.0)
	Fx.screen_flash(arena, Color(pal[1], 0.45), 0.35)
	Fx.slowmo(self, 0.3, 0.7)
	Fx.shake(self, 1.0)
	Sfx.play("explode", 1.0, 0.0)
	died.emit()
	# Modo de juego maneja la muerte via signal conectado en register_player
	# TODO: Desactivar controles, reproducir animación de muerte


## Llamado por las habilidades al activarse (sonido, gesto y retroceso).
func on_ability_used(slot: int, el: int) -> void:
	_mood_t = 0.35
	Sfx.play("shoot_%d" % clampi(el, 0, 3), 0.8 if slot == 0 else 1.0)
	if visual:
		visual.squash(visual.look_dir, 0.12)


func on_dash(dir: Vector2) -> void:
	_mood_t = 0.5
	Sfx.play("whoosh")
	Fx.ring(get_parent(), global_position, Color(1, 1, 1, 0.6), 46.0, 0.25, 4.0)
	if visual:
		visual.squash(dir.orthogonal(), 0.2)


## Busca el nodo de la arena (el que sabe disparar proyectiles).
func find_arena() -> Node:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("fire_projectile"):
			return n
		n = n.get_parent()
	return null


func set_loadout(new_loadout) -> void:  # Loadout type
	loadout = new_loadout
	_clear_pending_press()
	if loadout:
		loadout.owner_player = self


func _on_ability_fired(slot: int, aim_direction: Vector2) -> void:
	if _is_dummy():
		return
	if Net.is_networked() and not Net.has_authority(self):
		return
	if _controls_blocked():
		return
	press_ability(slot, aim_direction)


## Toque del jugador local. Si a la recarga le queda PRESS_BUFFER o menos, lo guarda.
## Una dirección nula (toque sin arrastrar) apunta al rival recién cuando el tiro sale.
func press_ability(slot: int, aim_direction: Vector2) -> bool:
	if loadout == null or slot < 0 or slot >= Loadout.MAX_USABLE_ABILITIES:
		return false
	var ability = loadout.usable_abilities[slot]
	if ability == null:
		return false
	if not ability.can_use():
		# Queda un solo toque guardado: el último.
		if ability.get_cooldown_remaining() <= PRESS_BUFFER:
			_pending_slot = slot
			_pending_aim = aim_direction
		return false
	if _pending_slot == slot:
		_clear_pending_press()
	return loadout.use_ability(slot, _resolve_aim(aim_direction))


## Dispara el toque guardado en cuanto termina la recarga, y lo olvida.
func _fire_pending_press() -> void:
	if _pending_slot < 0:
		return
	var ability = loadout.usable_abilities[_pending_slot] if loadout else null
	if ability == null:
		_clear_pending_press()
		return
	if not ability.can_use():
		return
	var slot := _pending_slot
	var aim := _pending_aim
	_clear_pending_press()
	loadout.use_ability(slot, _resolve_aim(aim))


func _clear_pending_press() -> void:
	_pending_slot = -1
	_pending_aim = Vector2.ZERO


func _resolve_aim(aim_direction: Vector2) -> Vector2:
	return auto_aim() if aim_direction.length_squared() < 0.01 else aim_direction


## La pausa olvida el toque guardado: al volver no sale un tiro solo.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_clear_pending_press()


## Toque corto sin arrastrar: apunta al rival más cercano.
func auto_aim() -> Vector2:
	var foe := _nearest_foe()
	if foe:
		return (foe.global_position - global_position).normalized()
	return visual.look_dir if visual else Vector2.RIGHT


## Calcula y asigna la velocidad normalizada basada en media geométrica
## G = media geométrica de velocidades de todos los participantes
## speed_m_s = velocidad_stat / G
func set_normalized_speed(geometric_mean: float) -> void:
	if geometric_mean <= 0.0:
		push_error("[Player] Media geométrica inválida: %f" % geometric_mean)
		geometric_mean = 1.0
	
	speed_m_s = GameRules.speed_m_s_from_stat(velocidad, geometric_mean)
	
	var move_speed_px_s = speed_m_s * GameRules.PIXELS_PER_METER
	print("[Player] %s: velocidad_stat=%.2f, G=%.2f → speed=%.2f m/s (%.1f px/s)" % [
		pelotita_id, velocidad, geometric_mean, speed_m_s, move_speed_px_s
	])


## Maneja colisiones con paredes (StaticBody2D)
## Aplica daño basado en velocidad de impacto y rebote
func _handle_wall_collisions(previous_velocity: Vector2) -> void:
	var incoming := previous_velocity
	var did_bounce := false
	_hot_cd = maxf(0.0, _hot_cd - get_physics_process_delta_time())
	for i in range(get_slide_collision_count()):
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		
		# Solo procesar colisiones con paredes (StaticBody2D)
		if collider is StaticBody2D:
			# Obstáculo que quema: daño fijo al tocarlo, aunque sea despacio.
			if collider.has_meta("hot") and _hot_cd <= 0.0:
				_hot_cd = ArenaLayout.HOT_COOLDOWN
				take_damage(ArenaLayout.HOT_DAMAGE, -1, collision.get_normal() * 220.0, "burn")
				Fx.burst(get_parent(), collision.get_position(), Color(1.0, 0.55, 0.15), 10, 260.0, 5.0, 0.35)
			# Calcular velocidad de impacto (componente normal a la pared)
			var normal = collision.get_normal()
			var along := incoming.dot(normal)
			var approaching := along < -0.01
			var impact_speed := absf(along)
			if approaching:
				var restitution := minf(rebote_jugador, 1.0)
				incoming = incoming - (1.0 + restitution) * along * normal
				did_bounce = true
			if approaching and impact_speed > 90.0:
				_wall_feedback(collision.get_position(), normal, impact_speed)
			if approaching and impact_speed > GameRules.WALL_DAMAGE_THRESHOLD:
				var wall_damage = GameRules.compute_wall_damage(impact_speed, _wall_shrink_steps())
				if wall_damage > 0:
					wall_hits += 1
					wall_speed_sum += impact_speed
					print("[Player] %s chocó contra pared a %.1f px/s → %d daño" % [pelotita_id, impact_speed, wall_damage])
					take_damage(wall_damage, -1, Vector2.ZERO, "wall")
			if approaching and loadout:
				loadout.trigger_on_collide_wall(self, collision.get_position(), normal)
	if did_bounce:
		var conserved := previous_velocity.length()
		if incoming.length() > conserved:
			incoming = incoming.normalized() * conserved
		velocity = incoming


func _wall_feedback(point: Vector2, normal: Vector2, impact_speed: float) -> void:
	var k := clampf(impact_speed / 700.0, 0.1, 1.0)
	if visual:
		visual.squash(normal, 0.1 + 0.25 * k)
	Fx.burst(get_parent(), point, Color(0.95, 0.9, 0.8), 4 + int(10 * k), 160.0 + 220.0 * k, 4.0, 0.35)
	Fx.dust(get_parent(), point, normal, Color(0.85, 0.8, 0.72), 3 + int(5 * k))
	if k > 0.45:
		Fx.sparks(get_parent(), point, normal, Color(1, 0.9, 0.6), 4 + int(8 * k), 300.0 + 300.0 * k, 1.2)
	Sfx.play("wall", 0.3 + 0.7 * k, 0.12)
	if k > 0.4:
		Fx.shake(self, 0.25 * k)


func _wall_shrink_steps() -> int:
	if Game.active_mode:
		return Game.active_mode.shrink_steps
	return 0


## Maneja colisiones elásticas con otros jugadores (CharacterBody2D)
## Usa física de esferas rígidas sin deformación
func _handle_player_collisions() -> void:
	for i in range(get_slide_collision_count()):
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		
		# Solo procesar colisiones con otros jugadores
		if collider is Player and collider != self:
			_apply_elastic_collision(collider, collision)
			
			# Trigger de colisión para las habilidades de ambos (cada una se protege de repetir).
			if loadout:
				loadout.trigger_on_collide_player(self, collider)
			if collider.loadout and (Net.is_offline() or Net.has_authority(collider)):
				collider.loadout.trigger_on_collide_player(collider, self)


## Aplica respuesta de colisión elástica entre dos pelotitas
## Usa conservación de momento y energía con restitución aumentada
@rpc("any_peer", "reliable")
func rpc_apply_impulse(delta_v: Vector2) -> void:
	if Net.is_networked() and not Net.has_authority(self):
		return
	velocity += delta_v


func _apply_elastic_collision(other: Player, collision: KinematicCollision2D) -> void:
	if Net.is_networked() and not Net.has_authority(self):
		return
	if Net.is_offline() and get_instance_id() > other.get_instance_id():
		return
	var separation = (global_position - other.global_position)
	var distance = separation.length()
	if distance < 0.001:
		separation = Vector2.RIGHT
		distance = 1.0
	var normal = separation / distance
	var other_pre: Vector2 = other.pre_slide_velocity
	if other._pre_slide_frame != Engine.get_physics_frames():
		other_pre = other.velocity
	var deltas := GameRules.elastic_deltas(pre_slide_velocity, masa, other_pre, other.masa, normal, rebote_jugador, rebote_min_impulse)
	velocity += deltas.a * impact_mult()
	_bump_feedback(other, normal, (pre_slide_velocity - other_pre).length())
	var other_delta: Vector2 = deltas.b * other.impact_mult()
	if Net.is_offline() or Net.has_authority(other):
		other.velocity += other_delta
	else:
		other.rpc_apply_impulse.rpc_id(other.get_multiplayer_authority(), other_delta)
	var min_separation = GameRules.PLAYER_COLLISION_RADIUS * 2.0
	if distance < min_separation:
		var overlap = min_separation - distance
		var separation_offset = normal * overlap * 0.5
		global_position += separation_offset
		if Net.is_offline() or Net.has_authority(other):
			other.global_position -= separation_offset


## Choque entre pelotitas: "boing", chispas y ambas se aplastan.
func _bump_feedback(other: Player, normal: Vector2, rel_speed: float) -> void:
	var k := clampf(rel_speed / 800.0, 0.15, 1.0)
	var mid := (global_position + other.global_position) * 0.5
	Fx.ring(get_parent(), mid, Color(1, 1, 1, 0.8), 40.0 + 40.0 * k, 0.3, 6.0)
	Fx.flash(get_parent(), mid, Color(1, 1, 1, 0.9), 26.0 + 34.0 * k, 0.12)
	Fx.sparks(get_parent(), mid, normal.orthogonal(), Color(1, 0.95, 0.7), 4 + int(8 * k), 320.0 + 360.0 * k, 0.5)
	Fx.sparks(get_parent(), mid, -normal.orthogonal(), Color(1, 0.95, 0.7), 4 + int(8 * k), 320.0 + 360.0 * k, 0.5)
	Fx.burst(get_parent(), mid, Color(1, 0.95, 0.7), 6 + int(10 * k), 300.0 * k + 120.0, 5.0, 0.35)
	if k > 0.55:
		Fx.hitstop(self, 0.05)
	Sfx.play("bonk", 0.5 + 0.5 * k, 0.15)
	Fx.shake(self, 0.15 + 0.35 * k)
	if visual:
		visual.squash(normal, 0.12 + 0.25 * k)
	if other.visual:
		other.visual.squash(-normal, 0.12 + 0.25 * k)
	if is_local_human() or other.is_local_human():
		Sfx.buzz(20 + int(30 * k))
