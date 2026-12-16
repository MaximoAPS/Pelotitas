extends UsableAbility
class_name DashAbility
## Embestida (botón propio, entre el 2 y el 3): salto de velocidad hacia donde apuntás.
## Si chocás al rival durante la embestida, le hacés daño extra además del rebote.

var _until: float = 0.0


func execute(caster, aim_direction: Vector2) -> void:  # caster is Player type
	if caster == null:
		return
	if Net.is_networked() and not Net.has_authority(caster):
		return
	var dir := aim_direction.normalized()
	if dir.length_squared() < 0.01:
		dir = caster.velocity.normalized() if caster.velocity.length() > 1.0 else Vector2.RIGHT
	caster.velocity = dir * caster.speed_m_s * GameRules.PIXELS_PER_METER * GameRules.DASH_SPEED_MULT
	_until = Game.clock + GameRules.DASH_WINDOW
	caster.on_dash(dir)


func is_dashing() -> bool:
	return Game.clock < _until


func on_collide_player(self_player, other_player) -> void:
	if not is_dashing():
		return
	_until = 0.0
	var base := int(round(GameRules.DASH_RAM_DAMAGE * power() * self_player.mod("ram")))
	var dmg := GameRules.compute_shot_damage(base, self_player.ataque, other_player.defensa, 1.0, 1.0)
	# La Embestida es un choque: pega según las dos masas (de casi 0 al doble).
	if GameRules.push_scales_with_mass:
		dmg = maxi(1, int(round(dmg * GameRules.mass_push_factor(self_player.masa, other_player.masa))))
	other_player.take_damage(dmg, self_player.get_combat_id(), Vector2.ZERO, "ram")
