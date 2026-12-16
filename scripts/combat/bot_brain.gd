extends RefCounted
class_name BotBrain
## IA del rival por fuerzas. Usa los mismos controles que un humano (palanca + 3 botones + Embestida).
##
## Movimiento: suma de fuerzas que cambia suave, sin decidir a saltos.
## - La pared y los obstáculos la repelen (los que queman, más).
## - El rival la atrae o la repele según sus habilidades listas: con una de corto alcance
##   lista se acerca; con todo recargando o solo tiros de lejos, toma distancia.
## - Gira alrededor tuyo y cambia de sentido de a ratos.
## - Tus tiros la repelen, con más fuerza a más nivel. Desde DEFEND_FROM choca o frena
##   los que no llega a esquivar.
## Puntería: el error baja y la anticipación sube con el nivel de juego (skill).
## skill 0.0 = novato, 1.0 = campeón. style sesga la distancia: "brawler" más cerca, "sniper" más lejos.

var skill: float = 0.5
var style: String = "balanced"

## Lo que la IA "ve" del rival se actualiza con su tiempo de reacción.
var _seen_pos: Vector2 = Vector2.ZERO
var _seen_vel: Vector2 = Vector2.ZERO
var _has_seen: bool = false
var _react_t: float = 0.0

var _move: Vector2 = Vector2.ZERO
var _goal: Vector2 = Vector2.ZERO
var _orbit_sign: float = 1.0
var _orbit_t: float = 0.0
var _desired: float = 360.0
var _fire_cd: float = 0.8
var _counter_cd: float = 0.0
var _dash_cd: float = 0.0
var _charging_t: float = 0.0
var _rng := RandomNumberGenerator.new()
## Lo último que decidió (solo para grabar y revisar partidas; no cambia el juego).
var last_action: String = ""
var saw_hard: bool = false

## Velocidad de cada habilidad relativa al tiro del elemento (para apuntar adelantado).
const SPEED_MULT := {"shot": 1.0, "fireball": 0.75, "embers": 1.1, "wave": 1.1, "bounce": 0.95,
	"boulder": 0.5, "current": 1.5, "tornado": 0.6}
## Estallido: tira minas en el camino; conviene a media distancia, donde caen cerca del rival.
const MINES_BEST := 420.0
## Las que persiguen solas: se apuntan directo.
const CHASERS := ["tornado"]
## Campos que se ponen delante tuyo, a cierta distancia: se tiran cuando el rival está ahí.
const PLACED := {"vortex": 300.0, "puddle": 230.0}
## Las que salen alrededor suyo: no necesitan línea libre.
const AROUND := ["quake", "whirl", "vortex", "puddle"]
## Desde qué nivel de juego (skill) empieza a defenderse chocando o frenando tus tiros.
## Aun así solo lo hace con tiros que no llega a esquivar moviéndose.
const DEFEND_FROM := 0.55
## Desde qué nivel usa la Embestida para esquivar un tiro que no llega a esquivar.
const DASH_DODGE_FROM := 0.75
## Tiros que sirven para chocar un tiro que viene.
const COUNTERS := ["shot", "current", "fireball", "boulder", "wave", "bounce"]


func _init(p_skill: float = 0.5, p_style: String = "balanced") -> void:
	skill = clampf(p_skill, 0.0, 1.0)
	style = p_style if p_style in ["balanced", "sniper", "brawler"] else "balanced"
	_rng.randomize()
	_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0


func reaction_time() -> float:
	return lerpf(0.34, 0.07, skill)


## Distancia que busca ahora (cambia con las habilidades listas).
## Cuánto se anticipa a paredes y obstáculos: 0 en los novatos (se chocan), 1 en los mejores.
func wall_sense() -> float:
	return clampf((skill - 0.3) / 0.6, 0.0, 1.0)


func preferred_distance() -> float:
	return _desired


## Cuánto la repelen tus tiros: crece de a poco con el nivel (casi nada en el primer rival).
func dodge_weight() -> float:
	return 2.6 * pow(skill, 1.6)


## Cuánto pesan las demás fuerzas (acercarse o alejarse, girar): crecen de a poco con el nivel.
func push_scale() -> float:
	return lerpf(0.5, 1.0, skill)


## Probabilidad de defenderse de un tiro que no llega a esquivar (0 antes de DEFEND_FROM).
func defend_chance() -> float:
	return clampf((skill - DEFEND_FROM) / 0.35, 0.0, 1.0) * 0.9


## Error de puntería en radianes: baja con el nivel.
func aim_error() -> float:
	return lerpf(0.6, 0.03, skill)


## Cuánto anticipa tu movimiento al apuntar (0 = apunta donde estás, 1 = donde vas a estar).
func lead_factor() -> float:
	return lerpf(0.1, 1.0, skill)


func _style_mult() -> float:
	match style:
		"sniper":
			return 1.2
		"brawler":
			return 0.8
	return 1.0


## Devuelve {"move": Vector2, "fire": [[slot, dir], ...]}.
func think(me: Player, delta: float) -> Dictionary:
	var out := {"move": _move, "fire": []}
	last_action = ""
	_fire_cd -= delta
	_counter_cd -= delta
	_dash_cd -= delta
	_orbit_t -= delta
	_charging_t -= delta
	_react_t -= delta
	var target := _nearest_enemy(me)
	if target == null:
		_move = _move.lerp(Vector2.ZERO, clampf(delta * 6.0, 0.0, 1.0))
		out.move = _move
		return out
	var fresh := false
	if _react_t <= 0.0 or not _has_seen:
		_react_t = reaction_time() * _rng.randf_range(0.8, 1.2)
		_seen_pos = target.global_position
		_seen_vel = target.velocity
		_has_seen = true
		fresh = true
	# Lo que ve, adelantado por el tiempo que pasó desde que lo vio (mejor con más nivel).
	var seen := _seen_pos + _seen_vel * (reaction_time() - maxf(_react_t, 0.0)) * skill
	var threats := _threats(me)
	_desired = lerpf(_desired, _desired_distance(me), clampf(delta * 2.0, 0.0, 1.0))
	# Las fuerzas se recalculan a su ritmo de reacción: los novatos reaccionan tarde.
	if fresh:
		_goal = _forces(me, seen, threats)
	var resp := lerpf(4.0, 11.0, skill)
	_move = _move.lerp(_goal, clampf(delta * resp, 0.0, 1.0))
	if _charging_t > 0.0:
		_move = (seen - me.global_position).normalized()
	out.move = _move if _move.length() > 0.05 else Vector2.ZERO
	if _charging_t <= 0.0:
		var brake := _brake(me)
		if brake != Vector2.ZERO:
			out.move = (out.move + brake).limit_length(1.0)
	if me.loadout:
		out.fire = _decide_fire(me, seen, threats)
	return out


# --- Movimiento -------------------------------------------------------------

## Distancia que busca según lo que tiene listo: de cerca si puede pegar de cerca, si no se aleja.
func _desired_distance(me: Player) -> float:
	var best := -1.0
	if me.loadout:
		for i in 3:
			var ab = me.loadout.usable_abilities[i]
			if ab == null or not ab.can_use():
				continue
			var r: float = ab.bot_range * 0.7
			if best < 0.0 or r < best:
				best = r
	if best < 0.0:
		# Todo recargando: toma distancia mientras espera.
		best = 540.0
	return clampf(best * _style_mult(), 160.0, 600.0)


func _forces(me: Player, seen: Vector2, threats: Array) -> Vector2:
	var p := me.global_position
	var to_t := seen - p
	var dist := maxf(to_t.length(), 0.001)
	var dir_t := to_t / dist
	var rect := GameRules.arena_rect_at(_shrink())
	var f := Vector2.ZERO
	# Atracción o repulsión hacia el rival, como un resorte alrededor de la distancia buscada.
	var spring := clampf((dist - _desired) / maxf(_desired, 1.0), -1.0, 1.0)
	f += dir_t * spring * 1.3 * push_scale()
	# Giro alrededor del rival; cambia de sentido de a ratos o si el giro la lleva a la pared.
	if _orbit_t <= 0.0:
		_orbit_t = _rng.randf_range(1.2, 3.2)
		if _rng.randf() < 0.55:
			_orbit_sign = -_orbit_sign
	var tangent := dir_t.orthogonal() * _orbit_sign
	if _near_wall(p + tangent * 160.0, rect, 90.0):
		_orbit_sign = -_orbit_sign
		tangent = -tangent
	f += tangent * 0.75 * push_scale()
	# Repulsión de paredes y obstáculos.
	f += _wall_force(me, rect)
	# Repulsión de tus tiros (más fuerte con el nivel).
	var w := dodge_weight()
	for t in threats:
		var away: Vector2 = t.side
		var strength: float = (1.0 - float(t.time)) * (1.0 - float(t.miss) / float(t.radius))
		f += away * strength * w
	if f.length() > 1.0:
		f = f.normalized()
	return f


func _wall_force(me: Player, rect: Rect2) -> Vector2:
	var out := Vector2.ZERO
	var p := me.global_position
	var margin := 120.0 + me.velocity.length() * 0.3
	var inner := rect.grow(-GameRules.WALL_THICKNESS - GameRules.PLAYER_COLLISION_RADIUS)
	var dl := p.x - inner.position.x
	var dr := inner.end.x - p.x
	var du := p.y - inner.position.y
	var dd := inner.end.y - p.y
	if dl < margin:
		out.x += pow(1.0 - maxf(dl, 0.0) / margin, 2.0)
	if dr < margin:
		out.x -= pow(1.0 - maxf(dr, 0.0) / margin, 2.0)
	if du < margin:
		out.y += pow(1.0 - maxf(du, 0.0) / margin, 2.0)
	if dd < margin:
		out.y -= pow(1.0 - maxf(dd, 0.0) / margin, 2.0)
	var hot := _hot(me)
	var obs := _pillars(me)
	for i in obs.size():
		var c: Vector3 = obs[i]
		var away := p - Vector2(c.x, c.y)
		var len := away.length()
		if len < 0.1:
			continue
		var is_hot: bool = i < hot.size() and bool(hot[i])
		var m := (90.0 + me.velocity.length() * 0.25) * (1.35 if is_hot else 1.0)
		var d := len - c.z - GameRules.PLAYER_COLLISION_RADIUS
		if d < m:
			out += away / len * pow(1.0 - maxf(d, 0.0) / m, 2.0) * (1.8 if is_hot else 1.2)
	return out * lerpf(1.0, 2.4, skill)


## Tiros rivales que la van a tocar pronto: [{proj, time, miss, radius, side}].
func _threats(me: Player) -> Array:
	var out := []
	var tree := me.get_tree()
	if tree == null:
		return out
	for node in tree.get_nodes_in_group("projectiles"):
		if not node is Projectile:
			continue
		var pr: Projectile = node
		if pr.source_player == me or pr.is_queued_for_deletion():
			continue
		if pr.orbit_radius > 0.0 or pr.stationary:
			continue
		var v := pr.direction * pr.speed
		var vv := v.length_squared()
		if vv < 1.0:
			continue
		var rel := me.global_position - pr.global_position
		var radius := GameRules.PLAYER_COLLISION_RADIUS * 2.2 + 14.0 * pr.size_mult
		var t := rel.dot(v) / vv
		if t < 0.0 or t > 1.0:
			continue
		var closest := pr.global_position + v * t
		var miss_v := me.global_position - closest
		var miss := miss_v.length()
		if miss > radius:
			continue
		var side := miss_v / miss if miss > 1.0 else v.normalized().orthogonal() * _orbit_sign
		# Difícil de esquivar: no llega a salir del camino moviéndose antes de que llegue.
		var max_speed := maxf(me.speed_m_s * GameRules.PIXELS_PER_METER * me.mod("vmax"), 1.0)
		var hard := t < (radius - miss) / max_speed + reaction_time()
		out.append({"proj": pr, "time": t, "miss": miss, "radius": radius, "side": side, "hard": hard})
	out.sort_custom(func(a, b): return a.time < b.time)
	return out


# --- Disparos ---------------------------------------------------------------

func _decide_fire(me: Player, seen: Vector2, threats: Array) -> Array:
	var p := me.global_position
	var dist := p.distance_to(seen)
	var dash = null
	if me.loadout.usable_abilities.size() > Loadout.DASH_SLOT:
		dash = me.loadout.usable_abilities[Loadout.DASH_SLOT]
	# 1) Defensa: frenar o chocar un tiro que no llega a esquivar (desde DEFEND_FROM).
	var hard_th := {}
	for th0 in threats:
		if th0.hard:
			hard_th = th0
			break
	saw_hard = not hard_th.is_empty()
	if not hard_th.is_empty() and _counter_cd <= 0.0 and _rng.randf() < defend_chance():
		var th: Dictionary = hard_th
		var pr: Projectile = th.proj
		if is_instance_valid(pr):
			var shot := _defend(me, pr, float(th.time))
			_counter_cd = lerpf(1.4, 0.45, skill)
			if not shot.is_empty():
				last_action = "defend"
				return [shot]
			# Sin con qué frenarlo: en niveles altos lo esquiva con la Embestida.
			if dash != null and dash.can_use() and skill >= DASH_DODGE_FROM:
				# Esquiva hacia el lado libre; si los dos lados terminan contra algo, no se tira.
				var reach := me.speed_m_s * GameRules.PIXELS_PER_METER * GameRules.DASH_SPEED_MULT * 0.4
				var side: Vector2 = th.side
				if not _ray_hit(me, p, side, reach).is_empty():
					side = Vector2.ZERO
				if side != Vector2.ZERO:
					_dash_cd = 1.0
					last_action = "dash_dodge"
					return [[Loadout.DASH_SLOT, side]]
	# 2) Embestida: si estás cerca de la pared y alineado, te carga para estrellarte.
	if dash != null and dash.can_use() and _dash_cd <= 0.0 and dist < dash.bot_range + 40.0:
		var rect := GameRules.arena_rect_at(_shrink())
		var aggression := 0.35 + (0.3 if style == "brawler" else 0.0) + 0.3 * skill
		if _near_wall(seen, rect, 190.0) and _line_clear(me, p, seen):
			_dash_cd = lerpf(2.5, 1.2, skill)
			if _rng.randf() < aggression:
				_charging_t = 0.25
				var dash_speed := me.speed_m_s * GameRules.PIXELS_PER_METER * GameRules.DASH_SPEED_MULT
				var aim := _lead(p, seen, _seen_vel * lead_factor(), dash_speed)
				# Si en el camino de la embestida hay un obstáculo antes del rival, los mejores no se tiran.
				var hit := _ray_hit(me, p, aim, dist + 60.0, true)
				if not hit.is_empty() and float(hit.d) < dist - 20.0 and _rng.randf() < wall_sense():
					return []
				last_action = "dash_charge"
				return [[Loadout.DASH_SLOT, aim]]
	# 3) Ataque.
	if _fire_cd > 0.0:
		return []
	var best := -1
	var best_score := -INF
	for i in 3:
		var ab = me.loadout.usable_abilities[i]
		if ab == null or not ab.can_use() or dist > ab.bot_range:
			continue
		var icon: String = ab.ui_icon
		if not icon in AROUND and not _line_clear(me, p, seen):
			continue
		# Prefiere la que mejor encaja con la distancia (las de corto alcance cuando estás cerca).
		var score: float = 1.0 - dist / maxf(ab.bot_range, 1.0) * 0.5 + _rng.randf() * 0.6
		if icon == "rockwall":
			score -= 0.4
		if icon == "mines" and absf(dist - MINES_BEST) > 230.0:
			continue
		if PLACED.has(icon):
			# Remolino y Charco: solo si el rival está cerca de donde caen.
			if absf(dist - float(PLACED[icon])) > 150.0:
				continue
			if icon == "puddle" and _near_wall(seen, GameRules.arena_rect_at(_shrink()), 220.0):
				score += 0.5
		if score > best_score:
			best_score = score
			best = i
	if best < 0:
		return []
	_fire_cd = lerpf(3.0, 0.75, skill) * _rng.randf_range(0.8, 1.25)
	last_action = "attack:" + str(me.loadout.usable_abilities[best].ui_icon)
	return [[best, _aim(me, me.loadout.usable_abilities[best], seen)]]


## Apunta según la habilidad, con error y anticipación que mejoran con el nivel.
func _aim(me: Player, ab, at: Vector2) -> Vector2:
	var p := me.global_position
	var icon: String = ab.ui_icon
	var aim := (at - p).normalized()
	if SPEED_MULT.has(icon) and not icon in CHASERS:
		aim = _lead(p, at, _seen_vel * lead_factor(), _ability_speed(me, ab))
	var err := aim_error()
	return aim.rotated(_rng.randf_range(-err, err))


func _ability_speed(me: Player, ab) -> float:
	var base := GameRules.shot_speed_px(me.speed_m_s * GameRules.PIXELS_PER_METER, int(ab.element)) * me.mod("shot_speed")
	return base * float(SPEED_MULT.get(str(ab.ui_icon), 1.0))


## Elige cómo frenar un tiro que viene: escudo alrededor, muro hacia el tiro o un tiro que lo choque.
func _defend(me: Player, pr: Projectile, t: float) -> Array:
	var p := me.global_position
	var from_dir := (pr.global_position - p).normalized()
	var counter_slot := -1
	var counter_mass := -1.0
	for i in 3:
		var ab = me.loadout.usable_abilities[i]
		if ab == null or not ab.can_use():
			continue
		var icon: String = ab.ui_icon
		if icon == "quake" and t < 0.45:
			return [i, from_dir]
		if icon == "whirl" and t < 0.6:
			return [i, from_dir]
		if icon == "vortex" and t > 0.25:
			return [i, from_dir]
		if icon == "rockwall" and t > 0.2:
			return [i, from_dir]
		if icon in COUNTERS:
			var m := float(ab.shot_masa)
			if m > counter_mass:
				counter_mass = m
				counter_slot = i
	if counter_slot < 0:
		return []
	var cab = me.loadout.usable_abilities[counter_slot]
	var aim := _lead(p, pr.global_position, pr.direction * pr.speed, _ability_speed(me, cab))
	var err := aim_error() * 0.6
	return [counter_slot, aim.rotated(_rng.randf_range(-err, err))]


## Intercepción: |at + vel*t - from| = speed*t. Si no hay solución, apunta directo.
func _lead(from: Vector2, at: Vector2, vel: Vector2, speed: float) -> Vector2:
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
		aim_at = at + vel * t
	var dir := aim_at - from
	return dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT


# --- Arena ------------------------------------------------------------------

## Freno: si va rápido hacia una pared u obstáculo y llega antes de poder frenar, empuja para afuera.
## Los novatos no lo ven venir; los mejores frenan con tiempo.
func _brake(me: Player) -> Vector2:
	var sense := wall_sense()
	var v := me.velocity
	var spd := v.length()
	if sense <= 0.0 or spd < GameRules.WALL_DAMAGE_THRESHOLD * 0.8:
		return Vector2.ZERO
	var look := lerpf(0.15, 0.75, sense)
	var hit := _ray_hit(me, me.global_position, v / spd, spd * look)
	if hit.is_empty():
		return Vector2.ZERO
	var n: Vector2 = hit.normal
	# Solo importa la parte de la velocidad que va hacia la superficie.
	if v.dot(-n) < GameRules.WALL_DAMAGE_THRESHOLD * 0.6:
		return Vector2.ZERO
	var urgency := 1.0 - float(hit.d) / maxf(spd * look, 1.0)
	return n * clampf(urgency * 2.5 * sense, 0.0, 2.0)


## Primer choque de un rayo con la pared o un obstáculo: {d, normal}, o vacío si no choca.
## only_obstacles ignora el borde (para la embestida, que busca la pared a propósito).
func _ray_hit(me: Player, from: Vector2, dir: Vector2, length: float, only_obstacles: bool = false) -> Dictionary:
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var best := {}
	var best_d := length
	var rr := GameRules.PLAYER_COLLISION_RADIUS
	if not only_obstacles:
		var inner := GameRules.arena_rect_at(_shrink()).grow(-GameRules.WALL_THICKNESS - rr)
		if dir.x > 0.001:
			var d := (inner.end.x - from.x) / dir.x
			if d < best_d:
				best_d = d
				best = {"d": maxf(d, 0.0), "normal": Vector2.LEFT}
		elif dir.x < -0.001:
			var d := (inner.position.x - from.x) / dir.x
			if d < best_d:
				best_d = d
				best = {"d": maxf(d, 0.0), "normal": Vector2.RIGHT}
		if dir.y > 0.001:
			var d := (inner.end.y - from.y) / dir.y
			if d < best_d:
				best_d = d
				best = {"d": maxf(d, 0.0), "normal": Vector2.UP}
		elif dir.y < -0.001:
			var d := (inner.position.y - from.y) / dir.y
			if d < best_d:
				best_d = d
				best = {"d": maxf(d, 0.0), "normal": Vector2.DOWN}
	for c in _pillars(me):
		var center := Vector2(c.x, c.y)
		var r: float = c.z + rr
		var oc := from - center
		var b := oc.dot(dir)
		var cc := oc.length_squared() - r * r
		var disc := b * b - cc
		if disc < 0.0:
			continue
		if -b + sqrt(disc) < 0.0:
			continue
		var d := maxf(-b - sqrt(disc), 0.0)
		if d < best_d:
			best_d = d
			var hp := from + dir * d
			best = {"d": d, "normal": (hp - center).normalized() if hp.distance_squared_to(center) > 0.01 else -dir}
	return best


func _line_clear(me: Node, a: Vector2, b: Vector2) -> bool:
	return not GameRules.line_blocked(a, b, _pillars(me), GameRules.PILLAR_RADIUS + 8.0)


## Obstáculos del campo como Vector3(x, y, radio).
func _pillars(me: Node) -> Array:
	var arena = me.find_arena() if me is Player else null
	if arena and arena.has_method("obstacles"):
		return arena.obstacles()
	if arena and arena.has_method("pillar_positions"):
		var out := []
		for q in arena.pillar_positions():
			out.append(Vector3(q.x, q.y, GameRules.PILLAR_RADIUS))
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
