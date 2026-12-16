extends PassiveAbility
class_name StatPassive
## Pasiva de números: copia stat_modifiers en player.mods y ajusta los stats base.
## Claves: atk, def, masa (multiplican el stat), vmax, dmg_taken, wall_dmg, ram,
## shot_speed, cd_special, cd_dash (multiplicadores leídos en combate),
## regen (vida por segundo) y thorns (daño a quien te choca).

const THORNS_GAP := 0.5

var _applied := {}
var _thorns_next := 0.0


func apply(player) -> void:
	if player == null:
		return
	player.mods = stat_modifiers.duplicate()
	_applied = {
		"atk": float(stat_modifiers.get("atk", 1.0)),
		"def": float(stat_modifiers.get("def", 1.0)),
		"masa": float(stat_modifiers.get("masa", 1.0)),
	}
	player.ataque = int(round(player.ataque * _applied.atk))
	player.defensa = int(round(player.defensa * _applied.def))
	player.masa = player.masa * _applied.masa


func remove(player) -> void:
	if player == null or _applied.is_empty():
		return
	player.ataque = int(round(player.ataque / _applied.atk))
	player.defensa = int(round(player.defensa / _applied.def))
	player.masa = player.masa / _applied.masa
	player.mods = {}
	_applied = {}


func on_collide_player(self_player, other_player) -> void:
	var thorns := float(stat_modifiers.get("thorns", 0.0))
	if thorns <= 0.0 or Game.clock < _thorns_next:
		return
	_thorns_next = Game.clock + THORNS_GAP
	other_player.take_damage(int(thorns), self_player.get_combat_id(), Vector2.ZERO, "thorns")
