extends UsableAbility
class_name ElementalSpecial
## Botón 3 — especial del elemento:
## Fuego: Bola de Fuego (explota en área). Agua: Ola (atraviesa y empuja fuerte).
## Tierra: Temblor (onda alrededor tuyo que golpea y aleja). Aire: Ráfaga (abanico de 3 tiros rápidos).


func execute(caster, aim_direction: Vector2) -> void:  # caster is Player type
	if caster == null:
		return
	if Net.is_networked() and not Net.has_authority(caster):
		return
	var dir := aim_direction.normalized()
	var el := int(element)
	var vmax: float = caster.speed_m_s * GameRules.PIXELS_PER_METER
	match el:
		0:
			_shoot(caster, dir, GameRules.FIREBALL_HIT_DAMAGE, 2.0, GameRules.shot_speed_px(vmax, el) * 0.75, Projectile.Kind.FIREBALL)
		1:
			_shoot(caster, dir, GameRules.WAVE_DAMAGE, GameRules.WAVE_MASA, GameRules.shot_speed_px(vmax, el) * 1.1, Projectile.Kind.WAVE)
		2:
			_quake(caster)
		_:
			var n := GameRules.GUST_SHOTS
			for i in n:
				var a := (float(i) - (n - 1) * 0.5) * GameRules.GUST_SPREAD
				_shoot(caster, dir.rotated(a), GameRules.GUST_DAMAGE, 0.6, GameRules.shot_speed_px(vmax, el), Projectile.Kind.SHOT)
	caster.on_ability_used(2, el)


func _shoot(caster, dir: Vector2, d: int, masa: float, speed_px: float, kind: int) -> void:
	var arena = caster.find_arena()
	if arena == null:
		return
	var pos: Vector2 = caster.global_position + dir * GameRules.PROJECTILE_SPAWN_OFFSET * 1.4
	arena.fire_projectile(caster, self, pos, dir, int(element), d, masa, speed_px, kind)


func _quake(caster) -> void:
	var origin: Vector2 = caster.global_position
	for node in caster.get_tree().get_nodes_in_group("players"):
		if node == caster or not node is Player:
			continue
		var away: Vector2 = node.global_position - origin
		var dist := away.length()
		if dist > GameRules.QUAKE_RADIUS + GameRules.PLAYER_COLLISION_RADIUS:
			continue
		var dmg := GameRules.compute_shot_damage(GameRules.QUAKE_DAMAGE, caster.ataque, node.defensa, 1.0, 1.0)
		var push := (away.normalized() if dist > 1.0 else Vector2.RIGHT) * GameRules.QUAKE_PUSH
		node.take_damage(dmg, caster.get_combat_id(), push, "quake")
	var arena = caster.find_arena()
	if arena:
		arena.quake_fx(origin)
