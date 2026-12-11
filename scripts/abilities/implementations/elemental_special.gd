extends UsableAbility
class_name ElementalSpecial
## Activables de tier 2 (botones 2 y 3). El efecto sale de ui_icon:
## Fuego: fireball (explota en área), firewall (3 llamas quietas), embers (abanico corto).
## Agua: wave (atraviesa y empuja), whirl (2 gotas que te orbitan), bubble (lenta, persigue, empuja).
## Tierra: quake (onda alrededor tuyo), rockwall (3 rocas que frenan tiros), boulder (roca enorme).
## Aire: gust (3 tiros rápidos), tornado (persigue), gale (soplo que borra tiros y empuja).
## El rango multiplica daño y empuje con power().

const GALE_RADIUS := 260.0
const GALE_PUSH := 640.0
const GALE_DAMAGE := 6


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
			_line(caster, dir, 150.0, 95.0, 3, _d(12, p), 2.0, Projectile.Kind.FIREBALL,
				{"stationary": true, "life": 3.5, "size": 1.35, "aoe": 70.0, "aoe_dmg": _d(8, p), "look": "flame"})
		"embers":
			for i in 5:
				var a := (float(i) - 2.0) * 0.17
				_shoot(caster, dir.rotated(a), _d(7, p), 0.5, base_speed * 1.1, Projectile.Kind.SHOT,
					{"life": 0.5, "size": 0.7, "steer": 0.0, "look": "flame"})
		"wave":
			_shoot(caster, dir, _d(GameRules.WAVE_DAMAGE, p), GameRules.WAVE_MASA, base_speed * 1.1, Projectile.Kind.WAVE,
				{"push": p})
		"whirl":
			for i in 2:
				_shoot(caster, dir, _d(10, p), 2.0, 120.0 * 4.0, Projectile.Kind.SHOT,
					{"orbit": 120.0, "spin": 4.0, "phase": dir.angle() + PI * i, "life": 4.0, "pierce": true, "size": 1.3, "steer": 0.0})
		"bubble":
			_shoot(caster, dir, _d(20, p), 2.5, base_speed * 0.45, Projectile.Kind.SHOT,
				{"steer": 0.35, "life": 4.5, "size": 1.8, "push": 1.6 * p, "look": "bubble"})
		"quake":
			_burst_around(caster, GameRules.QUAKE_RADIUS, _d(GameRules.QUAKE_DAMAGE, p), GameRules.QUAKE_PUSH * p, "quake", false)
			var arena = caster.find_arena()
			if arena:
				arena.quake_fx(caster.global_position)
		"rockwall":
			_line(caster, dir, 160.0, 110.0, 3, _d(8, p), 4.0, Projectile.Kind.SHOT,
				{"stationary": true, "life": 5.0, "pierce": true, "size": 1.6, "look": "rock", "steer": 0.0})
		"boulder":
			_shoot(caster, dir, _d(18, p), 4.0, base_speed * 0.5, Projectile.Kind.SHOT,
				{"life": 3.0, "size": 2.2, "pierce": true, "push": 1.5 * p, "look": "rock", "steer": 0.0})
		"gust":
			var n := GameRules.GUST_SHOTS
			for i in n:
				var a := (float(i) - (n - 1) * 0.5) * GameRules.GUST_SPREAD
				_shoot(caster, dir.rotated(a), _d(GameRules.GUST_DAMAGE, p), 0.6, base_speed, Projectile.Kind.SHOT, {})
		"tornado":
			_shoot(caster, dir, _d(14, p), 1.5, base_speed * 0.6, Projectile.Kind.SHOT,
				{"steer": 0.4, "life": 3.5, "pierce": true, "size": 1.6, "push": 1.3 * p, "look": "tornado"})
		"gale":
			_clear_enemy_shots(caster, GALE_RADIUS)
			_burst_around(caster, GALE_RADIUS, _d(GALE_DAMAGE, p), GALE_PUSH * p, "gale", true)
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


## Daño y empuje a quien esté cerca (Temblor y Vendaval).
func _burst_around(caster, radius: float, dmg_base: int, push: float, source: String, gale: bool) -> void:
	var origin: Vector2 = caster.global_position
	for node in caster.get_tree().get_nodes_in_group("players"):
		if node == caster or not node is Player:
			continue
		var away: Vector2 = node.global_position - origin
		var dist := away.length()
		if dist > radius + GameRules.PLAYER_COLLISION_RADIUS:
			continue
		var dmg := GameRules.compute_shot_damage(dmg_base, caster.ataque, node.defensa, 1.0, 1.0)
		var dirv := away.normalized() if dist > 1.0 else Vector2.RIGHT
		node.take_damage(dmg, caster.get_combat_id(), dirv * push, source)
	if gale:
		var arena = caster.find_arena()
		if arena:
			var pal := GameRules.element_palette(3)
			Fx.ring(arena, origin, pal[1], radius, 0.35, 10.0)
			Fx.ring(arena, origin, Color(1, 1, 1, 0.7), radius * 0.6, 0.25, 6.0)
			Fx.burst(arena, origin, pal[0], 24, 520.0, 5.0, 0.4)
			Sfx.play("whoosh", 1.0, 0.1)


func _clear_enemy_shots(caster, radius: float) -> void:
	for node in caster.get_tree().get_nodes_in_group("projectiles"):
		if not node is Projectile or node.is_queued_for_deletion():
			continue
		var proj: Projectile = node
		if proj.source_player == caster or (proj.source_player == null and proj.owner_id == caster.get_multiplayer_authority()):
			continue
		if proj.global_position.distance_to(caster.global_position) <= radius:
			Fx.burst(proj.get_parent(), proj.global_position, Color(1, 1, 1, 0.8), 6, 200.0, 3.0, 0.25)
			proj.queue_free()
