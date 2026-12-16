extends RefCounted
class_name LegacyBotBrain
## IA anterior (hasta el 16/12), solo para comparar en las simulaciones: se mueve, esquiva tiros, dispara con anticipación y busca empujarte contra la pared.
## Usa exactamente los mismos controles que un humano (dirección de palanca + 3 slots).
## skill 0.0 = novato, 1.0 = campeón.

var skill: float = 0.5
var style: String = "balanced"  # "balanced", "sniper", "brawler"

var _think_timer: float = 0.0
var _move: Vector2 = Vector2.ZERO
var _strafe_sign: float = 1.0
var _strafe_timer: float = 0.0
var _charge_timer: float = 0.0
var _fire_cooldown: float = 0.6


func _init(p_skill: float = 0.5, p_style: String = "balanced") -> void:
	skill = clampf(p_skill, 0.0, 1.0)
	style = p_style


func reaction_time() -> float:
	return lerpf(0.32, 0.08, skill)


func preferred_distance() -> float:
	match style:
		"sniper":
			return 520.0
		"brawler":
			return 180.0
	return 360.0


## Devuelve {"move": Vector2, "fire": [[slot, dir], ...]}.
func think(me: Player, delta: float) -> Dictionary:
	var out := {"move": _move, "fire": []}
	_fire_cooldown -= delta
	_strafe_timer -= delta
	_charge_timer -= delta
	_think_timer -= delta
	var target := _nearest_enemy(me)
	if target == null:
		out.move = Vector2.ZERO
		return out
	if _think_timer > 0.0:
		return out
	_think_timer = reaction_time() * randf_range(0.7, 1.3)
	_move = _decide_move(me, target)
	out.move = _move
	if _fire_cooldown <= 0.0 and me.loadout:
		var shots := _decide_fire(me, target)
		if not shots.is_empty():
			out.fire = shots
			_fire_cooldown = lerpf(2.4, 0.85, skill) * randf_range(0.8, 1.3)
	return out


func _decide_move(me: Player, target: Player) -> Vector2:
	var to_t := target.global_position - me.global_position
	var dist := to_t.length()
	var dir_t := to_t / maxf(dist, 0.001)
	var rect := GameRules.arena_rect_at(_shrink())
	var move := Vector2.ZERO

	# Embestida: si el rival está cerca de una pared y nosotros detrás, cargar para estrellarlo.
	var aggression := 0.35 + (0.4 if style == "brawler" else 0.0) + 0.25 * skill
	if _charge_timer > 0.0:
		return dir_t
	if dist < 420.0 and _near_wall(target.global_position, rect, 170.0) and randf() < aggression * 0.5:
		_charge_timer = randf_range(0.6, 1.1)
		return dir_t

	# Distancia preferida + strafe.
	var pref := preferred_distance()
	if dist > pref * 1.2:
		move += dir_t
	elif dist < pref * 0.75:
		move -= dir_t
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.0, 2.6)
		_strafe_sign = -_strafe_sign if randf() < 0.6 else _strafe_sign
	move += dir_t.orthogonal() * _strafe_sign * 0.8

	# Esquivar tiros enemigos que vienen hacia mí (más hábil = más esquiva).
	var dodge := _dodge_vector(me)
	if dodge != Vector2.ZERO and randf() < lerpf(0.25, 0.95, skill):
		move = dodge * 1.5 + move * 0.3

	# No estrellarse: alejarse de paredes y pilares proporcional a la cercanía.
	move += _avoid_vector(me, rect)
	if move.length_squared() < 0.0001:
		return Vector2.ZERO
	return move.normalized()


func _decide_fire(me: Player, target: Player) -> Array:
	var shots := []
	var dist := me.global_position.distance_to(target.global_position)
	var ready_slots := []
	for i in me.loadout.usable_abilities.size():
		var ab = me.loadout.usable_abilities[i]
		if ab != null and ab.can_use() and dist <= ab.bot_range:
			ready_slots.append(i)
	if ready_slots.is_empty():
		return shots
	if not _line_clear(me, me.global_position, target.global_position):
		return shots
	var slot: int = ready_slots[randi() % ready_slots.size()]
	var ab = me.loadout.usable_abilities[slot]
	var aim := (target.global_position - me.global_position).normalized()
	if ab.ui_icon != "dash" and ab.ui_icon != "quake":
		var shot_speed := GameRules.shot_speed_px(me.speed_m_s * GameRules.PIXELS_PER_METER, int(ab.element))
		aim = _lead(me.global_position, target.global_position, target.velocity, shot_speed)
	var err := lerpf(0.5, 0.05, skill)
	aim = aim.rotated(randf_range(-err, err))
	shots.append([slot, aim])
	return shots


func _lead(from: Vector2, at: Vector2, vel: Vector2, speed: float) -> Vector2:
	# Intercepción: |at + vel*t - from| = speed*t. Si no hay solución, apuntar directo.
	var d := at - from
	var a := vel.dot(vel) - speed * speed
	var b := 2.0 * d.dot(vel)
	var c := d.dot(d)
	var t := -1.0
	if absf(a) < 0.001:
		t = -c / b if absf(b) > 0.001 else -1.0
	else:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var s := sqrt(disc)
			var t1 := (-b - s) / (2.0 * a)
			var t2 := (-b + s) / (2.0 * a)
			t = minf(t1, t2) if minf(t1, t2) > 0.0 else maxf(t1, t2)
	var aim_at := at
	if t > 0.0 and t < 3.0:
		aim_at = at + vel * t * skill
	return (aim_at - from).normalized()


func _dodge_vector(me: Player) -> Vector2:
	var best := Vector2.ZERO
	var best_t := 0.9
	for node in me.get_tree().get_nodes_in_group("projectiles"):
		if not node is Projectile:
			continue
		var pr: Projectile = node
		if pr.source_player == me:
			continue
		var v := pr.direction * pr.speed
		var rel := me.global_position - pr.global_position
		var vv := v.length_squared()
		if vv < 1.0:
			continue
		var t := rel.dot(v) / vv
		if t < 0.0 or t > best_t:
			continue
		var closest := pr.global_position + v * t
		var miss := me.global_position - closest
		if miss.length() < GameRules.PLAYER_COLLISION_RADIUS * 3.0:
			best_t = t
			var side := miss.normalized() if miss.length() > 1.0 else v.normalized().orthogonal()
			best = side
	return best


func _avoid_vector(me: Player, rect: Rect2) -> Vector2:
	var out := Vector2.ZERO
	var p := me.global_position
	var margin := 110.0 + me.velocity.length() * 0.25
	var inner := rect.grow(-GameRules.WALL_THICKNESS)
	if p.x - inner.position.x < margin:
		out.x += 1.0 - (p.x - inner.position.x) / margin
	if inner.end.x - p.x < margin:
		out.x -= 1.0 - (inner.end.x - p.x) / margin
	if p.y - inner.position.y < margin:
		out.y += 1.0 - (p.y - inner.position.y) / margin
	if inner.end.y - p.y < margin:
		out.y -= 1.0 - (inner.end.y - p.y) / margin
	var hot := _hot(me)
	var obs := _pillars(me)
	for i in obs.size():
		var c: Vector3 = obs[i]
		var away := p - Vector2(c.x, c.y)
		var d := away.length() - c.z
		# A los que queman les tiene más miedo.
		var m := margin * (1.2 if i < hot.size() and bool(hot[i]) else 0.8)
		if d < m and away.length() > 0.1:
			out += away.normalized() * (1.0 - d / m) * 1.2
	return out * 1.6


func _line_clear(me: Node, a: Vector2, b: Vector2) -> bool:
	return not GameRules.line_blocked(a, b, _pillars(me), GameRules.PILLAR_RADIUS + 8.0)


## Obstáculos del campo como Vector3(x, y, radio).
func _pillars(me: Node) -> Array:
	var arena = me.find_arena() if me is Player else null
	if arena and arena.has_method("obstacles"):
		return arena.obstacles()
	if arena and arena.has_method("pillar_positions"):
		var out := []
		for p in arena.pillar_positions():
			out.append(Vector3(p.x, p.y, GameRules.PILLAR_RADIUS))
		return out
	return []


func _hot(me: Node) -> Array:
	var arena = me.find_arena() if me is Player else null
	if arena and arena.has_method("_hot_flags"):
		return arena._hot_flags()
	return []


func _near_wall(p: Vector2, rect: Rect2, d: float) -> bool:
	return p.x - rect.position.x < d or rect.end.x - p.x < d or p.y - rect.position.y < d or rect.end.y - p.y < d


func _shrink() -> int:
	return Game.active_mode.shrink_steps if Game.active_mode else 0


func _nearest_enemy(me: Player) -> Player:
	var best: Player = null
	var best_d := INF
	for node in me.get_tree().get_nodes_in_group("players"):
		if node == me or not node is Player or node.current_health <= 0:
			continue
		var d: float = me.global_position.distance_squared_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best
