extends UsableAbility
class_name ElementalSpecial
## Activables de tier 2 (botones 2 y 3). El efecto sale de ui_icon:
## Fuego: fireball (explota en área), firewall (5 llamas quietas pegadas), embers (abanico corto),
##   mines (Estallido: suelta 3 minas en zigzag hacia el rival que explotan con el tiempo).
## Agua: wave (atraviesa y empuja), whirl (2 gotas que te orbitan), bounce (Rebote: rebota en
##   paredes y obstáculos), puddle (Charco: el rival resbala y los golpes lo empujan más).
## Tierra: quake (onda alrededor tuyo), rockwall (5 rocas pegadas que frenan tiros), boulder (roca enorme).
## Aire: current (Corriente: sale lenta y acelera de golpe), tornado (persigue),
##   vortex (Remolino: quieto, atrae a la pelotita rival y se traga sus tiros).
## El rango multiplica daño y empuje con power(); en los campos, el tamaño y la duración.

const BOUNCES := 3
const CURRENT_SLOW := 0.25
const CURRENT_FAST := 2.4
const CURRENT_DELAY := 0.65
const VORTEX_AHEAD := 300.0
const VORTEX_RADIUS := 240.0
const VORTEX_LIFE := 3.0
const PUDDLE_AHEAD := 230.0
const PUDDLE_RADIUS := 150.0
const PUDDLE_LIFE := 5.0
const MINES := 3
const MINE_GAP := 160.0
const MINE_FUSE := 1.2
const MINE_RADIUS := 95.0
const MINE_DAMAGE := 11


func execute(caster, aim_direction: Vector2) -> void:  # caster is Player type
	if caster == null:
		return
	if Net.is_networked() and not Net.has_authority(caster):
		return
	var dir := aim_direction.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	var el := int(element)
	var p := power()
	var base_speed: float = GameRules.shot_speed_px(caster.speed_m_s * GameRules.PIXELS_PER_METER, el) * caster.mod("shot_speed")
	match ui_icon:
		"fireball":
			_shoot(caster, dir, _d(GameRules.FIREBALL_HIT_DAMAGE, p), 2.0, base_speed * 0.75, Projectile.Kind.FIREBALL,
				{"aoe_dmg": _d(GameRules.FIREBALL_AOE_DAMAGE, p)})
		"firewall":
			_line(caster, dir, 150.0, GameRules.WALL_PIECE_GAP, GameRules.WALL_PIECES, _d(9, p), 2.0, Projectile.Kind.FIREBALL,
				{"stationary": true, "life": 3.5, "size": GameRules.WALL_PIECE_SIZE, "aoe": 45.0, "aoe_dmg": _d(5, p), "look": "flame"})
		"embers":
			for i in 5:
				var a := (float(i) - 2.0) * 0.17
				_shoot(caster, dir.rotated(a), _d(7, p), 0.5, base_speed * 1.1, Projectile.Kind.SHOT,
					{"life": 0.5, "size": 0.7, "steer": 0.0, "look": "flame"})
		"mines":
			_shoot(caster, dir, 0, 0.5, base_speed, Projectile.Kind.SHOT,
				{"mines": MINES, "mine_gap": MINE_GAP, "mine_fuse": MINE_FUSE, "mine_dmg": _d(MINE_DAMAGE, p),
				"mine_radius": MINE_RADIUS * (0.9 + 0.1 * p), "life": 6.0, "size": 0.8, "look": "minelayer"})
		"wave":
			_shoot(caster, dir, _d(GameRules.WAVE_DAMAGE, p), GameRules.WAVE_MASA, base_speed * 1.1, Projectile.Kind.WAVE,
				{"push": p})
		"whirl":
			for i in 2:
				_shoot(caster, dir, _d(10, p), 2.0, 120.0 * 4.0, Projectile.Kind.SHOT,
					{"orbit": 120.0, "spin": 4.0, "phase": dir.angle() + PI * i, "life": 4.0, "pierce": true, "size": 1.3, "steer": 0.0})
		"bounce":
			_shoot(caster, dir, _d(15, p), 1.4, base_speed * 0.95, Projectile.Kind.SHOT,
				{"bounces": BOUNCES, "life": 3.5, "size": 1.3, "steer": 0.0, "look": "bubble"})
		"puddle":
			var r := PUDDLE_RADIUS * (0.85 + 0.15 * p)
			_place(caster, dir, PUDDLE_AHEAD, {"field": "puddle", "field_radius": r, "life": PUDDLE_LIFE,
				"size": r / 30.0, "look": "puddle"})
		"quake":
			_wave(caster, {"radius": GameRules.QUAKE_RADIUS, "damage": _d(GameRules.QUAKE_DAMAGE, p),
				"push": GameRules.QUAKE_PUSH * p, "cut": GameRules.QUAKE_SHOT_CUT, "source": "quake", "element": el})
		"rockwall":
			_line(caster, dir, 160.0, GameRules.WALL_PIECE_GAP, GameRules.WALL_PIECES, _d(8, p), 4.0, Projectile.Kind.SHOT,
				{"stationary": true, "life": 5.0, "pierce": true, "size": GameRules.WALL_PIECE_SIZE, "look": "rock", "steer": 0.0})
		"boulder":
			_shoot(caster, dir, _d(18, p), 4.0, base_speed * 0.5, Projectile.Kind.SHOT,
				{"life": 3.0, "size": 2.2, "pierce": true, "push": 1.5 * p, "look": "rock", "steer": 0.0})
		"current":
			_shoot(caster, dir, _d(16, p), 1.3, base_speed * CURRENT_SLOW, Projectile.Kind.SHOT,
				{"burst_at": CURRENT_DELAY, "burst_speed": base_speed * CURRENT_FAST, "life": 2.6, "steer": 0.0,
				"push": 1.2 * p, "look": "current"})
		"tornado":
			_shoot(caster, dir, _d(14, p), 1.5, base_speed * 0.6, Projectile.Kind.SHOT,
				{"steer": 0.4, "life": 3.5, "pierce": true, "size": 1.6, "push": 1.3 * p, "look": "tornado"})
		"vortex":
			_place(caster, dir, VORTEX_AHEAD, {"field": "vortex", "field_radius": VORTEX_RADIUS,
				"field_force": Projectile.VORTEX_PULL * p, "life": VORTEX_LIFE * (0.85 + 0.15 * p), "size": 2.0, "look": "vortex"})
		_:
			push_warning("[ElementalSpecial] efecto desconocido: %s" % ui_icon)
			return
	caster.on_ability_used(2, el)


static func _d(base: int, p: float) -> int:
	return int(round(base * p))


func _shoot(caster, dir: Vector2, d: int, masa: float, speed_px: float, kind: int, extra: Dictionary) -> void:
	var arena = caster.find_arena()
	if arena == null:
		return
	var pos: Vector2 = caster.global_position + dir * GameRules.PROJECTILE_SPAWN_OFFSET * 1.4
	if extra.has("orbit"):
		pos = caster.global_position + Vector2.from_angle(float(extra.phase)) * float(extra.orbit)
	arena.fire_projectile(caster, self, pos, dir, int(element), d, masa, speed_px, kind, extra)


## Campo quieto (Remolino, Charco) a `ahead` px delante, dentro del campo de juego.
func _place(caster, dir: Vector2, ahead: float, extra: Dictionary) -> void:
	var arena = caster.find_arena()
	if arena == null:
		return
	var shrink: int = Game.active_mode.shrink_steps if Game.active_mode else 0
	var rect := GameRules.arena_rect_at(shrink).grow(-GameRules.WALL_THICKNESS - 40.0)
	var pos: Vector2 = caster.global_position + dir * ahead
	pos = Vector2(clampf(pos.x, rect.position.x, rect.end.x), clampf(pos.y, rect.position.y, rect.end.y))
	arena.fire_projectile(caster, self, pos, dir, int(element), 0, 0.1, 0.0, Projectile.Kind.SHOT, extra)


## Fila de objetos quietos perpendicular a la mirada, a `ahead` px delante.
func _line(caster, dir: Vector2, ahead: float, gap: float, count: int, d: int, masa: float, kind: int, extra: Dictionary) -> void:
	var arena = caster.find_arena()
	if arena == null:
		return
	var side := dir.orthogonal()
	var center: Vector2 = caster.global_position + dir * ahead
	for i in count:
		var pos := center + side * (float(i) - (count - 1) * 0.5) * gap
		arena.fire_projectile(caster, self, pos, dir, int(element), d, masa, 0.0, kind, extra)


## Onda expansiva (Temblor y Vendaval): canaliza un instante y sale como anillo.
## Mientras canaliza te podés mover y usar los otros botones.
func _wave(caster, data: Dictionary) -> void:
	var arena = caster.find_arena()
	if arena == null:
		return
	var pal := GameRules.element_palette(int(data.element))
	Fx.ring(arena, caster.global_position, Color(pal[1], 0.6), 40.0, GameRules.WAVE_CHANNEL_TIME, 6.0)
	await caster.get_tree().create_timer(GameRules.WAVE_CHANNEL_TIME, false, true).timeout
	if not is_instance_valid(caster) or caster.current_health <= 0 or not is_instance_valid(arena):
		return
	arena.fire_ring(caster, data)

