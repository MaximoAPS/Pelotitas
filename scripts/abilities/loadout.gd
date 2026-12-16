extends Node
class_name Loadout
## Contenedor de habilidades equipadas: 3 botones + Embestida (slot 3, botón propio) + 1 pasiva

const MAX_USABLE_ABILITIES = 4
const DASH_SLOT = 3
const MAX_PASSIVE_ABILITIES = 1

var usable_abilities  # Completely untyped variable
var passive_ability: PassiveAbility = null
var owner_player = null  # Player type - untyped to avoid circular dependency


func _init() -> void:
	# Initialize as untyped array in _init() since Loadout may not be added to scene tree
	usable_abilities = []
	usable_abilities.resize(MAX_USABLE_ABILITIES)


## Equipa una habilidad usable en un slot (0-2, o 3 para la Embestida)
func equip_usable(ability, slot: int) -> bool:
	if slot < 0 or slot >= MAX_USABLE_ABILITIES:
		push_error("[Loadout] Slot inválido: %d" % slot)
		return false
	
	usable_abilities[slot] = ability
	print("[Loadout] Equipada habilidad usable: %s en slot %d" % [ability.ability_name, slot])
	return true


## Equipa una habilidad pasiva
func equip_passive(ability: PassiveAbility) -> bool:
	if passive_ability and owner_player:
		passive_ability.remove(owner_player)
	
	passive_ability = ability
	
	if owner_player:
		passive_ability.apply(owner_player)
	refresh_cooldown_mods()
	
	print("[Loadout] Equipada habilidad pasiva: %s" % ability.ability_name)
	return true


## Pasa a cada botón el multiplicador de recarga que le toca según la pasiva.
func refresh_cooldown_mods() -> void:
	var mods: Dictionary = passive_ability.stat_modifiers if passive_ability else {}
	for ability in usable_abilities:
		if ability == null:
			continue
		if ability is DashAbility:
			ability.cd_mult = float(mods.get("cd_dash", 1.0))
		elif ability is ElementalSpecial:
			ability.cd_mult = float(mods.get("cd_special", 1.0))
		else:
			ability.cd_mult = 1.0


## Usa una habilidad del slot (0-3) con dirección de apuntado
func use_ability(slot: int, aim_direction: Vector2 = Vector2.RIGHT) -> bool:
	if slot < 0 or slot >= MAX_USABLE_ABILITIES:
		return false
	
	var ability = usable_abilities[slot]
	if not ability:
		return false
	
	if not owner_player:
		push_error("[Loadout] No hay owner_player asignado")
		return false
	
	return ability.try_use(owner_player, aim_direction)


## Limpia todos los slots
func clear_loadout() -> void:
	usable_abilities = []
	usable_abilities.resize(MAX_USABLE_ABILITIES)
	
	if passive_ability and owner_player:
		passive_ability.remove(owner_player)
	passive_ability = null


## ========================================
## Sistema de Triggers para Habilidades
## ========================================

## Trigger: Al equipar el loadout (inicio de match)
func trigger_on_equip() -> void:
	for ability in usable_abilities:
		if ability:
			ability.on_equip(owner_player)
	
	if passive_ability:
		passive_ability.on_equip(owner_player)


## Trigger: Al iniciar el match
func trigger_on_match_start() -> void:
	for ability in usable_abilities:
		if ability:
			ability.on_match_start(owner_player)
	
	if passive_ability:
		passive_ability.on_match_start(owner_player)


## Trigger: Al colisionar con otro jugador
func trigger_on_collide_player(self_player, other_player) -> void:  # Player types
	for ability in usable_abilities:
		if ability:
			ability.on_collide_player(self_player, other_player)
	
	if passive_ability:
		passive_ability.on_collide_player(self_player, other_player)


## Trigger: Al colisionar con pared
func trigger_on_collide_wall(player, impact_point: Vector2, wall_normal: Vector2) -> void:  # player is Player type
	for ability in usable_abilities:
		if ability:
			ability.on_collide_wall(player, impact_point, wall_normal)
	
	if passive_ability:
		passive_ability.on_collide_wall(player, impact_point, wall_normal)
