extends UsableAbility
class_name ElementalShot
## Botón 1 — disparo elemental básico. Números por elemento: GameRules.shot_*.

@export var projectile_speed: float = 400.0
@export var projectile_lifetime: float = 3.0
@export var projectile_color: Color = Color.WHITE


func execute(caster, aim_direction: Vector2) -> void:  # caster is Player type
	if not caster:
		return
	if Net.is_networked() and not Net.has_authority(caster):
		return
	var arena = caster.find_arena()
	if not arena:
		push_error("[ElementalShot] No se encontró ArenaDuelo en la escena")
		return
	var el := int(element)
	var spawn_pos = caster.global_position + aim_direction.normalized() * GameRules.PROJECTILE_SPAWN_OFFSET
	var speed_px: float = GameRules.shot_speed_px(caster.speed_m_s * GameRules.PIXELS_PER_METER, el, rank) * caster.mod("shot_speed")
	var extra := {"steer": GameRules.shot_steer_frac(el, rank)}
	arena.fire_projectile(caster, self, spawn_pos, aim_direction, el, GameRules.shot_damage_for(el, rank), GameRules.shot_masa_for(el, rank), speed_px, Projectile.Kind.SHOT, extra)
	caster.on_ability_used(0, el)
