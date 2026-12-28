extends Node
## Autoload para sistema de progresión y afinidad elemental
##
## Diccionarios internos siguen el shape de PelotitaData.to_dict().
## Las fórmulas viven en GameRules para no divergir del GDD.

signal level_up(pelotita_id: String, new_level: int, skill_point_element: Element)
signal skill_learned(pelotita_id: String, skill_id: String)

enum Element {
	FUEGO,
	AGUA,
	TIERRA,
	AIRE
}

## Datos de progresión de cada pelotita (key: pelotita_id)
var pelotitas_data: Dictionary = {}
var selected_id: String = ""
## Archivo del roster (los tests lo cambian para no pisar la partida real).
var roster_path := "user://pelotitas.cfg"
const ROSTER_CAP := 3
const NAME_MAX := 14


func _ready() -> void:
	print("[Progression] Autoload inicializado")
	ensure_roster()


## Crea una nueva pelotita con pesos de afinidad y stats de creación
func create_pelotita(pelotita_id: String) -> Dictionary:
	var bonus: PackedInt32Array = GameRules.distribute_points(GameRules.CREATE_STAT_BONUS, 3)
	var data = {
		"id": pelotita_id,
		"level": 1,
		"experience": 0,
		"affinity_weights": GameRules.roll_affinity_weights(),
		"skill_points": {
			Element.FUEGO: 0,
			Element.AGUA: 0,
			Element.TIERRA: 0,
			Element.AIRE: 0
		},
		"learned_skills": [],
		"ataque": GameRules.CREATE_STAT_BASE + bonus[0],
		"defensa": GameRules.CREATE_STAT_BASE + bonus[1],
		"velocidad": float(GameRules.CREATE_STAT_BASE + bonus[2]),
		"masa": GameRules.DEFAULT_MASA,
		"bonus_hp": 0,
	}
	GameRules.apply_vitality_roll(data)
	var el := GameRules.dominant_element(data.affinity_weights)
	data["learned_skills"] = [GameRules.basic_shot_id(el)]
	data["dominant_element"] = el
	_fill_defaults(data)
	pelotitas_data[pelotita_id] = data
	if selected_id.is_empty():
		selected_id = pelotita_id
	print("[Progression] Pelotita creada: %s, dominante: %s" % [pelotita_id, GameRules.element_label(el)])
	return data


func _roll_affinity_weights() -> Dictionary:
	return GameRules.roll_affinity_weights()


func grant_experience(pelotita_id: String, amount: int) -> void:
	if not pelotitas_data.has(pelotita_id):
		push_error("[Progression] Pelotita no encontrada: %s" % pelotita_id)
		return
	var data = pelotitas_data[pelotita_id]
	data.experience += amount
	while data.level < GameRules.LEVEL_CAP_TIER_1 and data.experience >= xp_required_for_level(data.level + 1):
		data.experience -= xp_required_for_level(data.level + 1)
		_level_up(pelotita_id)


## bonus: XP extra al ganar (primera victoria contra un rival de la campaña).
func award_xp_for_match(pelotita_id: String, won: bool, opponent_level: int, bonus: int = 0, mult: int = 1) -> Dictionary:
	var xp_gained: int = GameRules.XP_LOSS
	if not pelotitas_data.has(pelotita_id):
		return {"xp_gained": 0, "level_ups": [], "capped": false}
	var data = pelotitas_data[pelotita_id]
	if won:
		xp_gained = calculate_win_xp(data.level, opponent_level) + maxi(bonus, 0)
		data["wins"] = int(data.get("wins", 0)) + 1
	else:
		data["losses"] = int(data.get("losses", 0)) + 1
	xp_gained *= maxi(mult, 1)
	var before_level: int = data.level
	grant_experience(pelotita_id, xp_gained)
	var level_ups: Array[int] = []
	for lv in range(before_level + 1, data.level + 1):
		level_ups.append(lv)
	_save_roster()
	return {
		"xp_gained": xp_gained,
		"level_ups": level_ups,
		"capped": data.level >= GameRules.LEVEL_CAP_TIER_1
	}


func calculate_win_xp(your_level: int, opponent_level: int) -> int:
	return GameRules.calculate_win_xp(your_level, opponent_level)


func xp_required_for_level(level: int) -> int:
	return _calculate_exp_for_level(level)


func _level_up(pelotita_id: String) -> void:
	var data = pelotitas_data[pelotita_id]
	data.level += 1
	var stats: PackedInt32Array = GameRules.distribute_points(GameRules.LEVELUP_STAT_POINTS, 3)
	data.ataque += stats[0]
	data.defensa += stats[1]
	data.velocidad += float(stats[2])
	var vitality := GameRules.apply_vitality_roll(data)
	var element = _roll_element_by_affinity(data.affinity_weights)
	data.skill_points[element] += 1
	print("[Progression] ¡Level up! %s -> Nivel %d, +1 punto de %s, +%s" % [pelotita_id, data.level, Element.keys()[element], vitality])
	level_up.emit(pelotita_id, data.level, element)


func _roll_element_by_affinity(weights: Dictionary) -> Element:
	var total_weight = 0
	for weight in weights.values():
		total_weight += weight
	if total_weight <= 0:
		return Element.FUEGO
	var roll = randi_range(1, total_weight)
	var cumulative = 0
	for element in weights:
		cumulative += weights[element]
		if roll <= cumulative:
			return element
	return Element.FUEGO


func _calculate_exp_for_level(level: int) -> int:
	return GameRules.xp_required_for_level(level)


func learn_skill(pelotita_id: String, skill_id: String, required_element: Element, cost: int) -> bool:
	if not pelotitas_data.has(pelotita_id):
		return false
	var data = pelotitas_data[pelotita_id]
	if data.skill_points[required_element] < cost:
		print("[Progression] Puntos insuficientes para aprender %s" % skill_id)
		return false
	data.skill_points[required_element] -= cost
	data.learned_skills.append(skill_id)
	skill_learned.emit(pelotita_id, skill_id)
	print("[Progression] Habilidad aprendida: %s" % skill_id)
	return true


func to_pelotita_data(pelotita_id: String) -> PelotitaData:
	if not pelotitas_data.has(pelotita_id):
		return null
	return PelotitaData.from_dict(pelotitas_data[pelotita_id])


func selected_pelotita() -> Dictionary:
	if selected_id.is_empty() or not pelotitas_data.has(selected_id):
		ensure_roster()
	return pelotitas_data.get(selected_id, {})


func selected_element() -> int:
	var data: Dictionary = selected_pelotita()
	if data.has("dominant_element"):
		return int(data.dominant_element)
	return GameRules.dominant_element(data.get("affinity_weights", {}))


func combat_payload() -> Dictionary:
	var payload := GameRules.combat_stats_from(selected_pelotita())
	payload["nickname"] = UserPrefs.nickname
	payload["element"] = selected_element()
	payload["kit"] = kit_of(selected_pelotita())
	return payload


# --- Árbol de habilidades y loadout --------------------------------------------

## Campos agregados después de la primera versión (migración de partidas viejas).
func _fill_defaults(data: Dictionary) -> void:
	var el := int(data.get("dominant_element", GameRules.dominant_element(data.get("affinity_weights", {}))))
	if not data.get("ranks") is Dictionary:
		data["ranks"] = SkillCatalog.innate(el)
		for id in data.get("learned_skills", []):
			if SkillCatalog.has(str(id)) and not data.ranks.has(str(id)):
				data.ranks[str(id)] = 1
	if not data.get("kit") is Dictionary:
		data["kit"] = {"loadout": SkillCatalog.default_kit(el).loadout, "passive": ""}
	if not data.has("name"):
		data["name"] = ["Fueguito", "Gotita", "Piedrita", "Brisita"][clampi(el, 0, 3)]
	if not data.has("wins"):
		data["wins"] = 0
	# Habilidades que cambiaron de nombre: se llevan el rango y el lugar en los botones.
	for old in SkillCatalog.RENAMED:
		var new_id: String = SkillCatalog.RENAMED[old]
		if data.ranks.has(old):
			data.ranks[new_id] = maxi(int(data.ranks.get(new_id, 0)), int(data.ranks[old]))
			data.ranks.erase(old)
		var lo = data.kit.get("loadout", [])
		if lo is Array:
			for i in lo.size():
				if str(lo[i]) == old:
					# Si ya la tenía en otro botón, ese botón queda libre.
					lo[i] = "" if new_id in lo else new_id
	if not data.has("losses"):
		data["losses"] = 0
	if not data.get("campaign") is Dictionary:
		data["campaign"] = {"beaten": 0}


func skill_rank(data: Dictionary, id: String) -> int:
	var ranks: Dictionary = data.get("ranks", {})
	return int(ranks.get(id, 0))


static func skill_max_rank(id: String) -> int:
	return 1 if SkillCatalog.type_of(id) == "passive" else SkillCatalog.MAX_RANK


## Elemento cuyos puntos se gastan en esta habilidad (la Embestida usa el dominante).
func skill_cost_element(data: Dictionary, id: String) -> int:
	var el := SkillCatalog.element_of(id)
	return int(data.get("dominant_element", 0)) if el < 0 else el


## "" si se puede subir; si no, el motivo para mostrar.
func upgrade_block_reason(data: Dictionary, id: String) -> String:
	if not SkillCatalog.has(id):
		return "No existe"
	var rank := skill_rank(data, id)
	if rank >= skill_max_rank(id):
		return "Al máximo"
	var unlock: Dictionary = SkillCatalog.info(id).get("unlock", {})
	if rank == 0 and not unlock.is_empty() and skill_rank(data, str(unlock.id)) < int(unlock.rank):
		return tr("Necesita %s nivel %d") % [SkillCatalog.display_name(str(unlock.id)), int(unlock.rank)]
	var pts: Dictionary = data.get("skill_points", {})
	if int(pts.get(skill_cost_element(data, id), 0)) < 1:
		return tr("Falta 1 punto de %s") % GameRules.element_label(skill_cost_element(data, id))
	return ""


func upgrade_skill(pelotita_id: String, id: String) -> bool:
	var data: Dictionary = pelotitas_data.get(pelotita_id, {})
	if data.is_empty() or not upgrade_block_reason(data, id).is_empty():
		return false
	var el := skill_cost_element(data, id)
	data.skill_points[el] = int(data.skill_points[el]) - 1
	data.ranks[id] = skill_rank(data, id) + 1
	if not id in data.learned_skills:
		data.learned_skills.append(id)
	skill_learned.emit(pelotita_id, id)
	_save_roster()
	return true


## slot 0: disparo, 1–2: activables, 3: pasiva. Si ya está en el otro botón, se intercambian.
func equip_skill(pelotita_id: String, id: String, slot: int) -> bool:
	var data: Dictionary = pelotitas_data.get(pelotita_id, {})
	if data.is_empty() or skill_rank(data, id) <= 0:
		return false
	var t := SkillCatalog.type_of(id)
	var kit: Dictionary = data.kit
	if slot == 3:
		if t != "passive":
			return false
		kit.passive = "" if kit.passive == id else id
	elif slot in [0, 1, 2]:
		if not t in ["shot", "usable"] or id == SkillCatalog.DASH_ID:
			return false
		var other: int = kit.loadout.find(id)
		if other >= 0 and other != slot:
			kit.loadout[other] = kit.loadout[slot]
		elif other < 0 and str(kit.loadout[slot]) != "":
			# Lo que estaba en ese botón pasa a un botón vacío, si hay.
			var empty: int = kit.loadout.find("")
			if empty >= 0:
				kit.loadout[empty] = kit.loadout[slot]
		kit.loadout[slot] = id
	else:
		return false
	_save_roster()
	return true


## Kit listo para la arena: botones, rangos actuales y pasiva.
func kit_of(data: Dictionary) -> Dictionary:
	var el := int(data.get("dominant_element", 0))
	var src: Dictionary = data.get("kit", {})
	var kit := {"loadout": src.get("loadout", []), "ranks": data.get("ranks", {}), "passive": src.get("passive", "")}
	var out := SkillCatalog.sanitize_kit(kit, el)
	# Guarda el kit sin la Embestida, que ahora tiene su propio botón.
	if src is Dictionary and src.get("loadout", []) is Array and SkillCatalog.DASH_ID in src.get("loadout", []):
		src["loadout"] = out.loadout.duplicate()
	return out


func points_total(data: Dictionary) -> int:
	var total := 0
	for v in data.get("skill_points", {}).values():
		total += int(v)
	return total


# --- Roster (hasta 3 pelotitas) -------------------------------------------------

func can_create() -> bool:
	return pelotitas_data.size() < ROSTER_CAP


func create_named(display_name: String) -> String:
	if not can_create():
		return ""
	var clean := display_name.strip_edges().substr(0, NAME_MAX)
	if clean.is_empty():
		clean = "Pelotita"
	var n := 1
	var pid := "p_%d" % Time.get_ticks_usec()
	while pelotitas_data.has(pid):
		n += 1
		pid = "p_%d_%d" % [Time.get_ticks_usec(), n]
	var data := create_pelotita(pid)
	data["name"] = clean
	selected_id = pid
	_save_roster()
	return pid


func rename_pelotita(pelotita_id: String, display_name: String) -> void:
	var clean := display_name.strip_edges().substr(0, NAME_MAX)
	if clean.is_empty() or not pelotitas_data.has(pelotita_id):
		return
	pelotitas_data[pelotita_id]["name"] = clean
	_save_roster()


## Borra una pelotita. Nunca deja el roster vacío.
func delete_pelotita(pelotita_id: String) -> bool:
	if not pelotitas_data.has(pelotita_id) or pelotitas_data.size() <= 1:
		return false
	pelotitas_data.erase(pelotita_id)
	if selected_id == pelotita_id:
		selected_id = str(pelotitas_data.keys()[0])
	_save_roster()
	return true


func display_name_of(data: Dictionary) -> String:
	return str(data.get("name", data.get("id", "Pelotita")))


func ensure_roster() -> void:
	_load_roster()
	var before := pelotitas_data.size()
	_prune_roster()
	if pelotitas_data.is_empty():
		create_pelotita("starter")
		selected_id = "starter"
		_save_roster()
	elif selected_id.is_empty() or not pelotitas_data.has(selected_id):
		selected_id = str(pelotitas_data.keys()[0])
		_save_roster()
	elif pelotitas_data.size() != before:
		_save_roster()


func _prune_roster() -> void:
	if pelotitas_data.size() <= ROSTER_CAP:
		if selected_id.is_empty() and not pelotitas_data.is_empty():
			selected_id = str(pelotitas_data.keys()[0])
		return
	if selected_id.is_empty() or not pelotitas_data.has(selected_id):
		selected_id = str(pelotitas_data.keys()[0])
	var keep := {}
	keep[selected_id] = pelotitas_data[selected_id]
	for pid in pelotitas_data.keys():
		if keep.size() >= ROSTER_CAP:
			break
		keep[pid] = pelotitas_data[pid]
	pelotitas_data = keep


func select_pelotita(pelotita_id: String) -> void:
	if not pelotitas_data.has(pelotita_id):
		return
	selected_id = pelotita_id
	_save_roster()


func reset_pelotita(pelotita_id: String) -> Dictionary:
	if pelotita_id.is_empty():
		return {}
	var old_name := str(pelotitas_data.get(pelotita_id, {}).get("name", ""))
	var data := create_pelotita(pelotita_id)
	if not old_name.is_empty():
		data["name"] = old_name
	selected_id = pelotita_id
	_save_roster()
	return data


func _save_roster() -> void:
	_prune_roster()
	var config := ConfigFile.new()
	config.set_value("roster", "selected", selected_id)
	config.set_value("roster", "json", JSON.stringify(pelotitas_data))
	config.save(roster_path)


func _load_roster() -> void:
	var config := ConfigFile.new()
	if config.load(roster_path) != OK:
		return
	selected_id = str(config.get_value("roster", "selected", ""))
	var parsed: Variant = JSON.parse_string(str(config.get_value("roster", "json", "{}")))
	if parsed is Dictionary:
		pelotitas_data = parsed
		for pid in pelotitas_data.keys():
			var data: Dictionary = pelotitas_data[pid]
			if data.has("affinity_weights") and data.affinity_weights is Dictionary:
				data.affinity_weights = _int_keys(data.affinity_weights)
			if data.has("skill_points") and data.skill_points is Dictionary:
				data.skill_points = _int_keys(data.skill_points)
			if not data.has("dominant_element"):
				data.dominant_element = GameRules.dominant_element(data.get("affinity_weights", {}))
			data.dominant_element = int(data.dominant_element)
			_fill_defaults(data)


func _int_keys(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src.keys():
		out[int(k)] = src[k]
	return out
