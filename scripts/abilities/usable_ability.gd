extends Ability
class_name UsableAbility
## Habilidad activable (se usa presionando tecla)
##
## Ejemplos: disparos elementales, invocar summon, crear muro

@export var cooldown: float = 1.0
@export var mana_cost: int = 0
@export var shot_damage: int = 20
@export var shot_masa: float = 1.0
## Icono del botón: "shot", "dash", "fireball", "wave", "quake", "gust".
@export var ui_icon: String = "shot"
## Distancia máxima a la que la IA la usa (las de corto alcance solo de cerca).
@export var bot_range: float = 1400.0

var last_use_time: float = -999.0
## Rango 1–3 (lo fija el loadout al armar la partida).
var rank: int = 1
## Multiplicador de recarga por pasivas (1 = sin cambio).
var cd_mult: float = 1.0


func get_ability_type() -> String:
	return "usable"


## Intenta usar la habilidad con dirección de apuntado
func try_use(caster, aim_direction: Vector2 = Vector2.RIGHT) -> bool:  # caster is Player type
	if not can_use():
		return false
	
	last_use_time = Game.clock
	on_activate(caster, aim_direction)
	execute(caster, aim_direction)
	return true


func can_use() -> bool:
	return (Game.clock - last_use_time) >= effective_cooldown()


func get_cooldown_remaining() -> float:
	return maxf(0.0, effective_cooldown() - (Game.clock - last_use_time))


func effective_cooldown() -> float:
	return cooldown * GameRules.rank_cooldown_mult(rank) * cd_mult


func power() -> float:
	return GameRules.rank_power(rank)


## Override en habilidades concretas
## aim_direction: dirección normalizada en la que el jugador apuntó (desde press-hold-drag-release)
func execute(caster, aim_direction: Vector2) -> void:  # caster is Player type
	push_warning("[UsableAbility] execute() no implementado para %s" % ability_id)
	print("[UsableAbility] Dirección de apuntado: %v" % aim_direction)
	# TODO: Implementar en subclases usando aim_direction:
	# - Spawns de proyectiles en aim_direction
	# - Invocación de summons facing aim_direction
	# - Creación de muros perpendiculares a aim_direction
	# - Efectos de área centrados en caster + aim_direction offset


## ========================================
## Triggers adicionales para UsableAbility
## ========================================

## Trigger: Al activar/usar la habilidad (después de pasar cooldown)
func on_activate(caster, aim_direction: Vector2) -> void:  # caster is Player type
	pass


## Trigger: Cuando un proyectil de esta habilidad impacta enemigo
## Llamado desde el proyectil mismo
func on_hit_enemy(caster, target, projectile: Node2D) -> void:  # caster and target are Player types
	pass
