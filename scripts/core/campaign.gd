extends RefCounted
class_name Campaign
## Torneo de un jugador en dos copas: 10 rivales y luego 8 más, con nombre, estilo, campo y kit propio.
## Cada pelotita lleva su propio avance (data.campaign.beaten = rivales vencidos).
## Ganarle por primera vez a un rival da XP extra (first_win_bonus).

const RIVALS := [
	{"name": "Chispa", "element": 0, "level": 1, "skill": 0.22, "style": "balanced", "field": "abierto",
		"kit": ["disparo_fuego_basico", "bola_de_fuego", ""], "rank": 1, "passive": "",
		"blurb": "Recién empieza, igual que vos. Dispara mucho y apunta poco."},
	{"name": "Gota", "element": 1, "level": 1, "skill": 0.3, "style": "sniper", "field": "abierto",
		"kit": ["disparo_agua_basico", "ola", ""], "rank": 1, "passive": "",
		"blurb": "Prefiere la distancia. Sus tiros doblan un poco hacia vos."},
	{"name": "Canto Rodado", "element": 2, "level": 2, "skill": 0.36, "style": "brawler", "field": "pilares",
		"kit": ["disparo_tierra_basico", "temblor", ""], "rank": 1, "passive": "",
		"blurb": "Pesado y directo: te busca para chocarte contra la pared."},
	{"name": "Brisa", "element": 3, "level": 3, "skill": 0.42, "style": "sniper", "field": "pilares_centro",
		"kit": ["disparo_viento_basico", "corriente", "tornado"], "rank": 2, "passive": "",
		"blurb": "Rapidísima. Si te quedás quieto, te llena de tiros."},
	{"name": "Brasa", "element": 0, "level": 3, "skill": 0.48, "style": "brawler", "field": "pilares",
		"kit": ["disparo_fuego_basico", "brasas", "bola_de_fuego"], "rank": 2, "passive": "p_ascuas",
		"blurb": "De cerca quema: abanico de chispas y explosiones."},
	{"name": "Marea Alta", "element": 1, "level": 4, "skill": 0.54, "style": "balanced", "field": "estrecho",
		"kit": ["disparo_agua_basico", "torbellino", "ola"], "rank": 2, "passive": "p_espuma",
		"blurb": "Se cubre con gotas que giran y te empuja con olas."},
	{"name": "Peñasco", "element": 2, "level": 5, "skill": 0.6, "style": "brawler", "field": "pilares_6",
		"kit": ["disparo_tierra_basico", "muro_de_tierra", "roca"], "rank": 2, "passive": "p_raices",
		"blurb": "Pone rocas que paran tus tiros y te tira una enorme."},
	{"name": "Remolino", "element": 3, "level": 5, "skill": 0.67, "style": "sniper", "field": "laberinto",
		"kit": ["disparo_viento_basico", "tornado", "remolino"], "rank": 2, "passive": "p_ojo_del_viento",
		"blurb": "Sus tornados te persiguen y su soplo frena tus tiros."},
	{"name": "Volcán", "element": 0, "level": 6, "skill": 0.75, "style": "balanced", "field": "peligroso",
		"kit": ["disparo_fuego_basico", "bola_de_fuego", "estallido"], "rank": 3, "passive": "p_piel_ardiente",
		"blurb": "Cierra el paso con minas y explosiones. Chocarlo quema."},
	{"name": "Tormenta", "element": 1, "level": 7, "skill": 0.85, "style": "balanced", "field": "pilares",
		"kit": ["disparo_agua_basico", "ola", "rebote"], "rank": 3, "passive": "p_escudo_de_agua",
		"blurb": "La campeona. No regala nada."},
	# Segundo torneo: se abre al ganar el primero. Mezclan dos elementos, todo a rango 3 y siempre con pasiva.
	{"name": "Vapor", "element": 1, "element2": 0, "level": 7, "skill": 0.86, "style": "balanced", "field": "pilares_6", "cup": 2,
		"kit": ["disparo_agua_basico", "bola_de_fuego", "torbellino"], "rank": 3, "passive": "p_marea",
		"blurb": "Agua que hierve: te moja de lejos y explota de cerca."},
	{"name": "Barro", "element": 2, "element2": 1, "level": 7, "skill": 0.87, "style": "brawler", "field": "laberinto", "cup": 2,
		"kit": ["disparo_tierra_basico", "charco", "muro_de_tierra"], "rank": 3, "passive": "p_raices",
		"blurb": "Te encierra en el laberinto y te empuja contra las rocas."},
	{"name": "Tifón", "element": 3, "element2": 1, "level": 8, "skill": 0.88, "style": "balanced", "field": "estrecho", "cup": 2,
		"kit": ["disparo_viento_basico", "torbellino", "tornado"], "rank": 3, "passive": "p_velocidad_del_viento",
		"blurb": "En el pasillo sus tornados no te dejan escapar."},
	{"name": "Géiser", "element": 0, "element2": 1, "level": 8, "skill": 0.89, "style": "brawler", "field": "movil", "cup": 2,
		"kit": ["disparo_fuego_basico", "ola", "brasas"], "rank": 3, "passive": "p_escudo_de_agua",
		"blurb": "Sale disparado entre los pilares que giran."},
	{"name": "Magma", "element": 0, "element2": 2, "level": 9, "skill": 0.9, "style": "brawler", "field": "peligroso_muro", "cup": 2,
		"kit": ["disparo_fuego_basico", "roca", "muro_de_tierra"], "rank": 3, "passive": "p_piel_ardiente",
		"blurb": "Pelea entre ríos de lava. Tocarlo a él también quema."},
	{"name": "Niebla", "element": 1, "element2": 3, "level": 9, "skill": 0.92, "style": "sniper", "field": "movil_vaiven", "cup": 2,
		"kit": ["disparo_agua_basico", "remolino", "rebote"], "rank": 3, "passive": "p_espuma",
		"blurb": "Se esconde detrás de los bloques que van y vienen."},
	{"name": "Duna", "element": 2, "element2": 3, "level": 10, "skill": 0.93, "style": "balanced", "field": "pilares_centro", "cup": 2,
		"kit": ["disparo_tierra_basico", "tornado", "temblor"], "rank": 3, "passive": "p_armadura_de_roca",
		"blurb": "Arena que gira: tornados que te siguen y un suelo que tiembla."},
	{"name": "Ceniza", "element": 3, "element2": 0, "level": 10, "skill": 0.95, "style": "sniper", "field": "movil_peligroso", "cup": 2,
		"kit": ["disparo_viento_basico", "brasas", "bola_de_fuego"], "rank": 3, "passive": "p_mecha_corta",
		"blurb": "El campeón del segundo torneo. Chispas que giran y un centro que quema."},
]

const FIRST_WIN_BONUS_BASE := 60
const FIRST_WIN_BONUS_STEP := 20
## Primer rival del segundo torneo y su bonus de primera victoria (100 + 20 por puesto).
const CUP2_START := 10
const CUP2_BONUS_BASE := 100
## Con el torneo ganado, cada victoria suma esto encima de la XP normal (25 + 15 = 40).
const REPLAY_WIN_BONUS := 15


static func count() -> int:
	return RIVALS.size()


static func rival(index: int) -> Dictionary:
	return RIVALS[clampi(index, 0, RIVALS.size() - 1)]


static func beaten(data: Dictionary) -> int:
	var c: Variant = data.get("campaign", {})
	return int(c.get("beaten", 0)) if c is Dictionary else 0


static func is_unlocked(data: Dictionary, index: int) -> bool:
	return index <= beaten(data)


## Copa del rival: 1 (primeros 10) o 2 (los 8 siguientes).
static func cup_of(index: int) -> int:
	return int(rival(index).get("cup", 1))


static func cup_start(cup: int) -> int:
	return 0 if cup <= 1 else CUP2_START


static func cup_end(cup: int) -> int:
	return CUP2_START if cup <= 1 else RIVALS.size()


static func cup_complete(data: Dictionary, cup: int) -> bool:
	return beaten(data) >= cup_end(cup)


## Primer torneo ganado (abre el segundo).
static func is_complete(data: Dictionary) -> bool:
	return cup_complete(data, 1)


static func is_all_complete(data: Dictionary) -> bool:
	return beaten(data) >= RIVALS.size()


## Último rival de cada copa: ganarle es salir campeón.
static func is_cup_final(index: int) -> bool:
	return index == cup_end(cup_of(index)) - 1


static func field_of(index: int) -> String:
	return str(rival(index).get("field", ArenaLayout.DEFAULT_FIELD))


## Próximo rival a enfrentar (o el último si ya ganó todo).
static func next_index(data: Dictionary) -> int:
	return mini(beaten(data), RIVALS.size() - 1)


static func first_win_bonus(index: int) -> int:
	if cup_of(index) >= 2:
		return CUP2_BONUS_BASE + FIRST_WIN_BONUS_STEP * (index - CUP2_START)
	return FIRST_WIN_BONUS_BASE + FIRST_WIN_BONUS_STEP * index


## Stats del rival: 55 por stat al nivel 1, +10 puntos repartidos por nivel (como el jugador).
## Con el torneo ganado, los rivales suben al nivel de tu pelotita para que siga habiendo desafío.
static func rival_stats(index: int, player_level: int = 1, complete: bool = false) -> Dictionary:
	var r := rival(index)
	var level := int(r.level)
	if complete:
		level = maxi(level, player_level)
	var per := 55.0 + (10.0 / 3.0) * float(level - 1)
	var tilt := {"brawler": [1.05, 1.05, 0.92], "sniper": [1.06, 0.94, 1.02], "balanced": [1.0, 1.0, 1.0]}
	var t: Array = tilt.get(str(r.style), [1.0, 1.0, 1.0])
	return {
		"ataque": int(round(per * t[0])),
		"defensa": int(round(per * t[1])),
		"velocidad": per * t[2],
		# Si suben con vos (copa completa), también ganan la masa que vos ganás por nivel.
		"masa": GameRules.DEFAULT_MASA + (0.15 if r.element == 2 else 0.0) + (GameRules.LEVELUP_MASA * float(level - int(r.level)) if complete else 0.0),
		"bonus_hp": GameRules.HP_PER_LEVEL * level,
		"level": level,
	}


static func rival_kit(index: int) -> Dictionary:
	var r := rival(index)
	var ranks := {}
	for id in r.kit:
		if id != "":
			ranks[id] = int(r.rank)
	return {"loadout": r.kit.duplicate(), "ranks": ranks, "passive": r.passive, "dash_rank": int(r.rank)}


## Derrotas seguidas contra un rival a partir de las cuales la IA afloja (prueba para portales).
const EASE_FROM_LOSSES := 3
const EASE_PER_LOSS := 0.06
const EASE_FLOOR := 0.7


static func loss_streak(data: Dictionary, index: int) -> int:
	var c = data.get("campaign", {})
	if not c is Dictionary or not c.get("streak") is Dictionary:
		return 0
	return int(c.streak.get(str(index), 0))


## Multiplica la habilidad del rival (reacción, puntería, decisiones). Vida y daño no cambian.
static func ease_factor(data: Dictionary, index: int) -> float:
	var n := loss_streak(data, index)
	if n < EASE_FROM_LOSSES:
		return 1.0
	return maxf(EASE_FLOOR, 1.0 - EASE_PER_LOSS * float(n - EASE_FROM_LOSSES + 1))


static func record_loss(data: Dictionary, index: int) -> void:
	if not data.get("campaign") is Dictionary:
		data["campaign"] = {"beaten": 0}
	if not data.campaign.get("streak") is Dictionary:
		data.campaign["streak"] = {}
	data.campaign.streak[str(index)] = loss_streak(data, index) + 1


## Llena Game.match_config para pelear contra el rival `index`.
static func match_config(index: int, data: Dictionary) -> Dictionary:
	var r := rival(index)
	var stats := rival_stats(index, int(data.get("level", 1)), cup_complete(data, cup_of(index)))
	return {
		"bot_name": TranslationServer.translate(r.name),
		"bot_element": int(r.element),
		"bot_skill": float(r.skill) * ease_factor(data, index),
		"bot_style": str(r.style),
		"bot_level": int(stats.level),
		"bot_stats": stats,
		"bot_kit": rival_kit(index),
		"field": field_of(index),
		"pillars": field_of(index) != "abierto",
		"stage_id": "campaign_%d" % index,
		"campaign_index": index,
	}


## Marca la victoria. Devuelve el XP extra si fue la primera vez contra ese rival.
static func record_win(data: Dictionary, index: int) -> int:
	if not data.get("campaign") is Dictionary:
		data["campaign"] = {"beaten": 0}
	if data.campaign.get("streak") is Dictionary:
		data.campaign.streak.erase(str(index))
	if index == beaten(data) and index < RIVALS.size():
		data.campaign.beaten = index + 1
		return first_win_bonus(index)
	if cup_complete(data, cup_of(index)):
		return REPLAY_WIN_BONUS
	return 0
