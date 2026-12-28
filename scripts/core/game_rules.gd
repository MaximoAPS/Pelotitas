extends Node
## Unique source of locked combat/progression formulas.
## Keep numbers here so modes, players and tests cannot drift.

const PIXELS_PER_METER: float = 200.0
const PLAYER_COLLISION_RADIUS: float = 28.0
const PROJECTILE_SPAWN_OFFSET: float = 42.0
## Seconds from 0 to vmax with stick/WASD held (accel = vmax / this). Was 1.5; 0.6 since 15/12 to steer better.
## Prueba para portales: 0,2 s (3 veces la aceleración de 0,6 s). La vista previa acepta ?acel=1, 3 o 5 para comparar.
static var ACCEL_TIME_TO_MAX: float = 0.15
## Control directo (prueba para portales): la pelotita va hacia la velocidad que marca la palanca
## (dirección y cuánto inclinás), frena sola al soltar y gira sin arrastre. Los empujones recibidos
## (choques, golpes) siguen con la física de antes durante PUSH_KEEP_TIME, para que no se anulen.
static var DIRECT_CONTROL: bool = true
## Segundos para frenar de la velocidad máxima a 0 al soltar la palanca.
const BRAKE_TIME: float = 0.1
## Un cambio de velocidad mayor a esta fracción de vmax que no vino de la palanca cuenta como empujón.
const PUSH_DETECT_FRAC: float = 0.25
const PUSH_KEEP_TIME: float = 0.35
## Durante un empujón la palanca acelera como el control viejo (0,6 s hasta vmax).
const PUSH_PAD_TIME: float = 0.6
## Seconds to lose one vmax of extra speed after collision/ability (not stick).
const OVERSPEED_SLOWDOWN_TIME: float = 1.5

const WALL_DAMAGE_THRESHOLD: float = 100.0
## Was 0.02; +50% so wall hits hurt enough to matter at duel speeds.
const WALL_DAMAGE_MULTIPLIER: float = 0.03

const SHOT_LIFETIME: float = 3.0
const SHOT_DAMAGE_BASE: int = 20
const SHOT_DAMAGE_FUEGO: int = 30
const SHOT_MASA_BASE: float = 1.0
const SHOT_MASA_TIERRA: float = 1.5
const SHOT_SPEED_MULT: float = 1.5
const SHOT_SPEED_MULT_VIENTO: float = 2.25
const SHOT_STEER_FRAC_AGUA: float = 0.1
## Cambio por rango del disparo básico (rango 2 = valores de arriba).
const SHOT_RANK_FUEGO_DAMAGE: int = 5
const SHOT_RANK_TIERRA_MASA: float = 0.25
const SHOT_RANK_VIENTO_SPEED: float = 0.25
const SHOT_RANK_AGUA_STEER: float = 0.03
const RANK_POWER_STEP: float = 0.2
const RANK_COOLDOWN_STEP: float = 0.1
## Agua>Fuego>Tierra>Aire>Agua: masa × esto solo para la cuenta, después se revierte.
const ELEMENT_ADVANTAGE_MULT: float = 2.0
const HP_BASE: int = 100
const HP_PER_LEVEL: int = 10
const ELASTIC_RESTITUTION: float = 1.0
const ELASTIC_MIN_IMPULSE: float = 50.0

## Prueba para portales: sin tope de nivel (era 10).
const LEVEL_CAP_TIER_1: int = 9999
## Perder también suma un poco (curva del 15/12, ver docs/PROGRESION.md).
const XP_LOSS: int = 10
## Prueba para portales: derrotas y victorias repetidas dan el doble de XP (la primera victoria no).
const REPEAT_XP_MULT: int = 2
const BASE_WIN_XP: int = 25
const WIN_XP_PER_LEVEL_DIFF: int = 5
const WIN_XP_MAX: int = 65
const WIN_XP_MIN: int = 5

const CREATE_STAT_BASE: int = 50
const CREATE_STAT_BONUS: int = 10
const LEVELUP_STAT_POINTS: int = 10
const LEVELUP_HP: int = 10
const LEVELUP_MASA: float = 0.4
const DEFAULT_MASA: float = 1.0
## La masa cuenta como en un choque: empujones de ondas y explosiones y el daño de
## la Embestida comparan las dos masas (mass_push_factor). Se puede apagar para simular.
static var push_scales_with_mass: bool = true
## La masa de tus tiros crece con tu propia masa (el daño no, solo empuje y choques).
static var shot_mass_scales_with_owner: bool = true

const SHRINK_INTERVAL: float = 30.0
const SHRINK_AREA_STEP: float = 0.10
const SHRINK_MAX_STEPS: int = 5
const WALL_DAMAGE_STEP: float = 0.20

const VIEWPORT_SIZE := Vector2(1920, 1080)
## Playable field vs 1920x1080 viewport (0.75 = 25% smaller, centered).
const ARENA_SCALE: float = 0.75
const WALL_THICKNESS: float = 20.0
## Servidor de salas (señalización WebRTC) para jugar online. Cambialo por la
## dirección donde lo despliegues (ver docs/WEB.md). Se puede pisar con
## --signal=URL al lanzar el juego o con ?signal=URL en la versión web.
const SIGNALING_URL: String = "wss://pelotitas.maximo-pere92.workers.dev"
## Dígitos del código de sala (tiene que coincidir con CODE_LEN en server/rooms.js).
const ROOM_CODE_LEN: int = 5

## GDD §1: duelo de 3:00; al terminar gana el de más HP (igual = empate).
const MATCH_DURATION: float = 180.0
const TIMER_UI_THRESHOLD: float = 30.0
## GDD §6.3 "Arena de Pilares": pilares redondos simétricos, offset desde el centro.
const PILLAR_OFFSETS: Array[Vector2] = [Vector2(-250, -150), Vector2(250, -150), Vector2(-250, 150), Vector2(250, 150)]
const PILLAR_RADIUS: float = 50.0
## Botón 2: Embestida (igual para todos).
const DASH_SPEED_MULT: float = 2.4
const DASH_WINDOW: float = 0.45
const DASH_RAM_DAMAGE: int = 12
## Botón 3: especial de cada elemento.
const FIREBALL_RADIUS: float = 90.0
const FIREBALL_AOE_DAMAGE: int = 18
const FIREBALL_HIT_DAMAGE: int = 15
const WAVE_LIFETIME: float = 0.85
const WAVE_DAMAGE: int = 14
const WAVE_MASA: float = 3.0
const QUAKE_RADIUS: float = 260.0
const QUAKE_DAMAGE: int = 20
const QUAKE_PUSH: float = 560.0
const GUST_SHOTS: int = 3
const GUST_SPREAD: float = 0.24
const GUST_DAMAGE: int = 9
# Muros (Muro de roca, Muro de fuego): piezas pegadas, sin huecos.
const WALL_PIECES: int = 5
const WALL_PIECE_SIZE: float = 2.25  # radio 8 px × 2,25 = 18 px
const WALL_PIECE_GAP: float = 36.0
# Onda expansiva (Temblor y Vendaval): canaliza, crece como anillo, la cortan
# los pilares y la debilitan los tiros que toca, por porción.
const WAVE_CHANNEL_TIME: float = 0.25
const RING_GROW_TIME: float = 0.3
const RING_SECTORS: int = 16
const RING_SECTOR_MASS: float = 1.0  # masa de tiro que anula una porción
const RING_SHOT_SLOW: float = 0.5
const QUAKE_SHOT_CUT: float = 0.3
const GALE_SHOT_CUT: float = 0.6


static func acceleration_for(max_speed: float) -> float:
	return max_speed / ACCEL_TIME_TO_MAX


static func overspeed_decel(max_speed: float) -> float:
	return max_speed / OVERSPEED_SLOWDOWN_TIME


## |a_friction| = 2 * a_pad * max(0, (v - vmax) / vmax), opposite current velocity.
static func speed_friction(speed: float, max_speed: float, pad_accel: float) -> float:
	if max_speed <= 0.001:
		return 0.0
	return 2.0 * pad_accel * maxf(0.0, (speed - max_speed) / max_speed)


## a = a_pad (fixed mag, pad dir) + a_friction.
## Split a into parallel/perp to v. If |v| > vmax and a_parallel > 0, a_parallel *= 0.
## friction_accel: base del freno por encima de vmax (< 0 = usa pad_accel). Separarlo deja
## cambiar el arranque sin que los empujones y choques se frenen distinto.
static func compose_drive_accel(current_velocity: Vector2, pad_dir: Vector2, max_speed: float, pad_accel: float, friction_accel: float = -1.0) -> Vector2:
	var a_pad := Vector2.ZERO
	if pad_dir.length_squared() > 0.0001 and pad_accel > 0.0:
		a_pad = pad_dir.normalized() * pad_accel
	var speed := current_velocity.length()
	var a_friction := Vector2.ZERO
	if speed > 0.001:
		var f_base := pad_accel if friction_accel < 0.0 else friction_accel
		a_friction = -(current_velocity / speed) * speed_friction(speed, max_speed, f_base)
	var a_total := a_pad + a_friction
	if speed <= 0.001:
		return a_total
	return clamp_accel_for_speed(a_total, current_velocity, max_speed)


## If already faster than vmax, drop the parallel component when it would speed you up.
static func clamp_accel_for_speed(a_net: Vector2, current_velocity: Vector2, max_speed: float) -> Vector2:
	var speed := current_velocity.length()
	if speed <= max_speed or speed <= 0.001:
		return a_net
	var v_hat := current_velocity / speed
	var along := a_net.dot(v_hat)
	if along > 0.0:
		return a_net - v_hat * along
	return a_net


static func combat_stats_from(data: Dictionary) -> Dictionary:
	var level := int(data.get("level", 1))
	return {
		"ataque": int(data.get("ataque", CREATE_STAT_BASE)),
		"defensa": int(data.get("defensa", CREATE_STAT_BASE)),
		"velocidad": float(data.get("velocidad", CREATE_STAT_BASE)),
		"masa": float(data.get("masa", DEFAULT_MASA)),
		"bonus_hp": int(data.get("bonus_hp", HP_PER_LEVEL * maxi(level, 1))),
		"level": level,
	}


static func speed_m_s_from_stat(velocidad: float, geometric_mean: float) -> float:
	return maxf(velocidad, 0.01) / maxf(geometric_mean, 0.01)


## Factor de un choque elástico para quien recibe: 2·m_a/(m_a+m_b). Vale 1 con masas iguales.
static func mass_push_factor(m_attacker: float, m_target: float) -> float:
	return 2.0 * maxf(m_attacker, 0.01) / (maxf(m_attacker, 0.01) + maxf(m_target, 0.01))


static func compute_combat_damage(ataque: int, defensa: int) -> int:
	return maxi(1, int(round(float(ataque) - float(defensa) * 0.5)))


## Daño al pegarle a un jugador: max(1, round(D * ATK / DEF * m / M)).
## Sin debilidad elemental: eso solo aplica cuando dos pelotitas de habilidad chocan.
static func compute_shot_damage(d: int, ataque: int, defensa: int, masa: float, masa_inicial: float) -> int:
	var def := maxi(defensa, 1)
	var M := maxf(masa_inicial, 0.01)
	return maxi(1, int(round(float(d) * float(ataque) / float(def) * masa / M)))


static func shot_mass_advantage(attacker_el: int, defender_el: int) -> float:
	if attacker_el == 1 and defender_el == 0:
		return ELEMENT_ADVANTAGE_MULT
	if attacker_el == 0 and defender_el == 2:
		return ELEMENT_ADVANTAGE_MULT
	if attacker_el == 2 and defender_el == 3:
		return ELEMENT_ADVANTAGE_MULT
	if attacker_el == 3 and defender_el == 1:
		return ELEMENT_ADVANTAGE_MULT
	return 1.0


static func effective_shot_mass(masa: float, attacker_el: int, defender_el: int) -> float:
	return masa * shot_mass_advantage(attacker_el, defender_el)


static func revert_shot_mass(effective_masa: float, attacker_el: int, defender_el: int) -> float:
	return effective_masa / shot_mass_advantage(attacker_el, defender_el)


## Resta masas (con ventaja elemental momentánea). 0 = esa pelotita desaparece.
static func resolve_shot_masses(masa_a: float, el_a: int, masa_b: float, el_b: int) -> Dictionary:
	var ea := effective_shot_mass(masa_a, el_a, el_b)
	var eb := effective_shot_mass(masa_b, el_b, el_a)
	if absf(ea - eb) <= 0.0001:
		return {"a": 0.0, "b": 0.0}
	if ea > eb:
		return {"a": revert_shot_mass(ea - eb, el_a, el_b), "b": 0.0}
	return {"a": 0.0, "b": revert_shot_mass(eb - ea, el_b, el_a)}


static func max_health_for_level(level: int) -> int:
	return HP_BASE + HP_PER_LEVEL * maxi(level, 1)


static func max_health_from_bonus(bonus_hp: int) -> int:
	return HP_BASE + maxi(bonus_hp, 0)


## +10 HP o +0.4 masa. 10 rolls (create + 9 levels) → doble HP o masa 5.
## Con 0.4 de masa queda parejo con +10 de vida (simulado el 15/12, ver docs/BALANCE_MASA.md).
static func apply_vitality_roll(data: Dictionary) -> String:
	if randi() % 2 == 0:
		data["bonus_hp"] = int(data.get("bonus_hp", 0)) + LEVELUP_HP
		return "hp"
	data["masa"] = float(data.get("masa", DEFAULT_MASA)) + LEVELUP_MASA
	return "masa"


static func shrink_steps_for_time(elapsed: float) -> int:
	if elapsed < SHRINK_INTERVAL:
		return 0
	return mini(int(elapsed / SHRINK_INTERVAL), SHRINK_MAX_STEPS)


static func arena_area_frac(steps: int) -> float:
	return 1.0 - SHRINK_AREA_STEP * float(clampi(steps, 0, SHRINK_MAX_STEPS))


static func arena_linear_scale(steps: int) -> float:
	return sqrt(arena_area_frac(steps))


static func wall_damage_scale(steps: int) -> float:
	return 1.0 + WALL_DAMAGE_STEP * float(clampi(steps, 0, SHRINK_MAX_STEPS))


## Disparo básico por elemento y rango (1–3). El rango 2 es el valor de referencia del GDD.
## Cada elemento mejora solo su rasgo: Fuego daño, Tierra masa, Viento velocidad, Agua guiado.
static func shot_damage_for(element: int, rank: int = 2) -> int:
	if element == 0:
		return SHOT_DAMAGE_FUEGO + SHOT_RANK_FUEGO_DAMAGE * (clampi(rank, 1, 3) - 2)
	return SHOT_DAMAGE_BASE


static func shot_masa_for(element: int, rank: int = 2) -> float:
	if element == 2:
		return SHOT_MASA_TIERRA + SHOT_RANK_TIERRA_MASA * float(clampi(rank, 1, 3) - 2)
	return SHOT_MASA_BASE


static func shot_speed_mult(element: int, rank: int = 2) -> float:
	if element == 3:
		return SHOT_SPEED_MULT_VIENTO + SHOT_RANK_VIENTO_SPEED * float(clampi(rank, 1, 3) - 2)
	return SHOT_SPEED_MULT


static func shot_speed_px(player_vmax_px: float, element: int, rank: int = 2) -> float:
	return maxf(player_vmax_px, 0.01) * shot_speed_mult(element, rank)


static func shot_steer_frac(element: int, rank: int = 2) -> float:
	if element == 1:
		return SHOT_STEER_FRAC_AGUA + SHOT_RANK_AGUA_STEER * float(clampi(rank, 1, 3) - 2)
	return 0.0


## Rango de una habilidad activable: multiplica su potencia y acorta su recarga.
static func rank_power(rank: int) -> float:
	return 1.0 + RANK_POWER_STEP * float(clampi(rank, 1, 3) - 1)


static func rank_cooldown_mult(rank: int) -> float:
	return 1.0 - RANK_COOLDOWN_STEP * float(clampi(rank, 1, 3) - 1)


## Acelera solo en la perpendicular a v, módulo frac*|v|, hacia to_target. Conserva |v|.
static func steer_shot_velocity(velocity: Vector2, to_target: Vector2, delta: float, frac: float) -> Vector2:
	var speed := velocity.length()
	if speed <= 0.001 or frac <= 0.0 or to_target.length_squared() <= 0.0001:
		return velocity
	var v_hat := velocity / speed
	var perp := to_target - v_hat * to_target.dot(v_hat)
	if perp.length_squared() <= 0.0001:
		return velocity
	var steered := velocity + perp.normalized() * (frac * speed) * delta
	var new_speed := steered.length()
	if new_speed <= 0.001:
		return velocity
	return steered * (speed / new_speed)


## n_from_b_to_a apunta de B hacia A. Devuelve {a, b} deltas de velocidad (impulso elástico).
static func elastic_deltas(v_a: Vector2, m_a: float, v_b: Vector2, m_b: float, n_from_b_to_a: Vector2, restitution: float = ELASTIC_RESTITUTION, min_impulse: float = ELASTIC_MIN_IMPULSE) -> Dictionary:
	var n := n_from_b_to_a
	if n.length_squared() < 0.0001:
		return {"a": Vector2.ZERO, "b": Vector2.ZERO}
	n = n.normalized()
	var masa_a := maxf(m_a, 0.01)
	var masa_b := maxf(m_b, 0.01)
	var along := (v_a - v_b).dot(n)
	if along > 0.0:
		return {"a": Vector2.ZERO, "b": Vector2.ZERO}
	var j := -(1.0 + restitution) * along / ((1.0 / masa_a) + (1.0 / masa_b))
	if absf(j) < min_impulse:
		j = signf(j) * min_impulse
	return {"a": n * (j / masa_a), "b": -n * (j / masa_b)}


static func shot_color(element: int) -> Color:
	match element:
		0:
			return Color(1.0, 0.2, 0.0, 1.0)
		1:
			return Color(0.0, 0.4, 1.0, 1.0)
		2:
			return Color(0.6, 0.4, 0.2, 1.0)
		_:
			return Color(0.7, 1.0, 0.7, 1.0)


static func shot_name(element: int) -> String:
	return TranslationServer.translate(["Disparo de Fuego", "Disparo de Agua", "Disparo de Tierra", "Disparo de Viento"][clampi(element, 0, 3)])


static func shot_blurb(element: int) -> String:
	return [
		"D 30. Masa ×2 vs Tierra.",
		"Curva suave hacia el rival. Masa ×2 vs Fuego.",
		"Masa 1.5. Masa ×2 vs Aire.",
		"2.25× vmax. Masa ×2 vs Agua.",
	][clampi(element, 0, 3)]


static func basic_shot_id(element: int) -> String:
	return ["disparo_fuego_basico", "disparo_agua_basico", "disparo_tierra_basico", "disparo_viento_basico"][clampi(element, 0, 3)]


static func basic_shot_path(element: int) -> String:
	return [
		"res://resources/abilities/disparo_fuego.tres",
		"res://resources/abilities/disparo_agua.tres",
		"res://resources/abilities/disparo_tierra.tres",
		"res://resources/abilities/disparo_viento.tres",
	][clampi(element, 0, 3)]


static func element_label(element: int) -> String:
	return TranslationServer.translate(["Fuego", "Agua", "Tierra", "Aire"][clampi(element, 0, 3)])


static func dominant_element(weights: Dictionary) -> int:
	var best_w := -1
	var tied: Array[int] = []
	for el in range(4):
		var w := int(weights.get(el, weights.get(str(el), 0)))
		if w > best_w:
			best_w = w
			tied = [el]
		elif w == best_w:
			tied.append(el)
	if tied.is_empty():
		return 0
	return tied[randi() % tied.size()]


## Solo depende de la velocidad del choque (desde 15/12 ya no multiplica por la masa propia:
## la masa ya actúa haciendo más lentos los rebotes que recibís).
static func compute_wall_damage(impact_speed: float, shrink_steps: int = 0) -> int:
	if impact_speed <= WALL_DAMAGE_THRESHOLD:
		return 0
	var raw: float = (impact_speed - WALL_DAMAGE_THRESHOLD) * WALL_DAMAGE_MULTIPLIER * wall_damage_scale(shrink_steps)
	return maxi(0, int(ceil(raw)))


## Cada nivel pide 1,25 veces el anterior (125 para el 2, 745 para el 10; 3.224 en total).
const XP_LEVEL_GROWTH: float = 1.25


static func xp_required_for_level(level: int) -> int:
	return int(round(100.0 * pow(XP_LEVEL_GROWTH, float(maxi(level, 1) - 1))))


static func calculate_win_xp(your_level: int, opponent_level: int) -> int:
	var diff := opponent_level - your_level
	if diff >= 0:
		return mini(BASE_WIN_XP + WIN_XP_PER_LEVEL_DIFF * diff, WIN_XP_MAX)
	return maxi(WIN_XP_MIN, BASE_WIN_XP + WIN_XP_PER_LEVEL_DIFF * diff)


static func geometric_mean(values: Array[float]) -> float:
	if values.is_empty():
		return 1.0
	var product := 1.0
	for v in values:
		product *= maxf(v, 0.01)
	return pow(product, 1.0 / float(values.size()))


static func distribute_points(total: int, buckets: int = 3) -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(buckets)
	var remaining := total
	for i in range(buckets - 1):
		var take := randi_range(0, remaining)
		result[i] = take
		remaining -= take
	result[buckets - 1] = remaining
	return result


static func roll_affinity_weights() -> Dictionary:
	var weights: Array[int] = [1, 1, 1, 1]
	var remaining := 96
	var order: Array[int] = [0, 1, 2, 3]
	order.shuffle()
	for i in range(3):
		var take := randi_range(0, remaining)
		weights[order[i]] += take
		remaining -= take
	weights[order[3]] += remaining
	return {
		0: weights[0],
		1: weights[1],
		2: weights[2],
		3: weights[3],
	}


static func arena_size() -> Vector2:
	return VIEWPORT_SIZE * ARENA_SCALE


static func arena_size_at(steps: int) -> Vector2:
	return arena_size() * arena_linear_scale(steps)


static func arena_origin() -> Vector2:
	return (VIEWPORT_SIZE - arena_size()) * 0.5


static func arena_origin_at(steps: int) -> Vector2:
	return (VIEWPORT_SIZE - arena_size_at(steps)) * 0.5


static func arena_center() -> Vector2:
	return arena_origin() + arena_size() * 0.5


static func arena_rect() -> Rect2:
	return Rect2(arena_origin(), arena_size())


static func arena_rect_at(steps: int) -> Rect2:
	return Rect2(arena_origin_at(steps), arena_size_at(steps))


static func duel_spawn_positions() -> Array[Vector2]:
	var origin := arena_origin()
	var size := arena_size()
	var inset_x := size.x * (300.0 / 1920.0)
	var center_y := origin.y + size.y * 0.5
	return [
		Vector2(origin.x + inset_x, center_y),
		Vector2(origin.x + size.x - inset_x, center_y),
	]


## true si el segmento a→b pasa por algún obstáculo. Cada obstáculo es un Vector2
## (pilar de radio r) o un Vector3(x, y, radio propio); en ese caso r corre el radio
## en la misma medida que lo corre respecto de PILLAR_RADIUS (r = PILLAR_RADIUS - 4 → radio - 4).
static func line_blocked(a: Vector2, b: Vector2, pillars: Array, r: float = PILLAR_RADIUS) -> bool:
	var ab := b - a
	var len2 := ab.length_squared()
	for c in pillars:
		var center := Vector2(c.x, c.y)
		var rad := r
		if c is Vector3:
			rad = maxf(1.0, c.z + (r - PILLAR_RADIUS))
		var t := 0.0 if len2 < 0.0001 else clampf((center - a).dot(ab) / len2, 0.0, 1.0)
		if (a + ab * t).distance_to(center) < rad:
			return true
	return false


## Porción del anillo (0..sectors-1) hacia la que apunta dir.
static func ring_sector(dir: Vector2, sectors: int = RING_SECTORS) -> int:
	var a := fposmod(dir.angle(), TAU)
	return int(floor(a / TAU * sectors)) % sectors


static func arena_pillars() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for off in PILLAR_OFFSETS:
		out.append(arena_center() + off)
	return out


## Timeout: gana el de más HP; empate = -1. hp_by_id: {combat_id: hp}.
static func timeout_winner(hp_by_id: Dictionary) -> int:
	var best_id := -1
	var best_hp := -1
	var tie := false
	for id in hp_by_id.keys():
		var hp := int(hp_by_id[id])
		if hp > best_hp:
			best_hp = hp
			best_id = int(id)
			tie = false
		elif hp == best_hp:
			tie = true
	return -1 if tie else best_id


## Paleta de arte por elemento: [base, acento]. shot_color queda para lógica/UI vieja.
static func element_palette(element: int) -> Array[Color]:
	match element:
		0:
			return [Color(0.95, 0.32, 0.12), Color(1.0, 0.85, 0.3)]
		1:
			return [Color(0.15, 0.45, 0.95), Color(0.6, 0.92, 1.0)]
		2:
			return [Color(0.55, 0.38, 0.22), Color(0.85, 0.7, 0.45)]
		_:
			return [Color(0.55, 0.9, 0.75), Color(0.95, 1.0, 0.98)]
