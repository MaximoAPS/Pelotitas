extends RefCounted
class_name Campaign
## Torneo de un jugador: 10 rivales con nombre, estilo y kit propio.
## Cada pelotita lleva su propio avance (data.campaign.beaten = rivales vencidos).
## Ganarle por primera vez a un rival da XP extra (first_win_bonus).

const RIVALS := [
	{"name": "Chispa", "element": 0, "level": 1, "skill": 0.22, "style": "balanced", "pillars": false,
		"kit": ["disparo_fuego_basico", "embestida", "bola_de_fuego"], "rank": 1, "passive": "",
		"blurb": "Recién empieza, igual que vos. Dispara mucho y apunta poco."},
	{"name": "Gota", "element": 1, "level": 1, "skill": 0.3, "style": "sniper", "pillars": false,
		"kit": ["disparo_agua_basico", "embestida", "ola"], "rank": 1, "passive": "",
		"blurb": "Prefiere la distancia. Sus tiros doblan un poco hacia vos."},
	{"name": "Canto Rodado", "element": 2, "level": 2, "skill": 0.36, "style": "brawler", "pillars": true,
		"kit": ["disparo_tierra_basico", "embestida", "temblor"], "rank": 1, "passive": "",
		"blurb": "Pesado y directo: te busca para chocarte contra la pared."},
	{"name": "Brisa", "element": 3, "level": 3, "skill": 0.42, "style": "sniper", "pillars": true,
		"kit": ["disparo_viento_basico", "embestida", "rafaga"], "rank": 2, "passive": "",
		"blurb": "Rapidísima. Si te quedás quieto, te llena de tiros."},
	{"name": "Brasa", "element": 0, "level": 3, "skill": 0.48, "style": "brawler", "pillars": true,
		"kit": ["disparo_fuego_basico", "brasas", "bola_de_fuego"], "rank": 2, "passive": "p_ascuas",
		"blurb": "De cerca quema: abanico de chispas y explosiones."},
	{"name": "Marea Alta", "element": 1, "level": 4, "skill": 0.54, "style": "balanced", "pillars": true,
		"kit": ["disparo_agua_basico", "torbellino", "ola"], "rank": 2, "passive": "p_espuma",
		"blurb": "Se cubre con gotas que giran y te empuja con olas."},
	{"name": "Peñasco", "element": 2, "level": 5, "skill": 0.6, "style": "brawler", "pillars": true,
		"kit": ["disparo_tierra_basico", "muro_de_tierra", "roca"], "rank": 2, "passive": "p_raices",
		"blurb": "Pone rocas que paran tus tiros y te tira una enorme."},
	{"name": "Remolino", "element": 3, "level": 5, "skill": 0.67, "style": "sniper", "pillars": true,
		"kit": ["disparo_viento_basico", "tornado", "vendaval"], "rank": 2, "passive": "p_ojo_del_viento",
		"blurb": "Sus tornados te persiguen y su soplo borra tus tiros."},
	{"name": "Volcán", "element": 0, "level": 6, "skill": 0.75, "style": "balanced", "pillars": true,
		"kit": ["disparo_fuego_basico", "muro_de_fuego", "bola_de_fuego"], "rank": 3, "passive": "p_piel_ardiente",
		"blurb": "Cierra el paso con llamas. Chocarlo quema."},
	{"name": "Tormenta", "element": 1, "level": 7, "skill": 0.85, "style": "balanced", "pillars": true,
		"kit": ["disparo_agua_basico", "embestida", "burbuja"], "rank": 3, "passive": "p_escudo_de_agua",
		"blurb": "La campeona. No regala nada."},
]

const FIRST_WIN_BONUS_BASE := 60
const FIRST_WIN_BONUS_STEP := 20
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


static func is_complete(data: Dictionary) -> bool:
	return beaten(data) >= RIVALS.size()


## Próximo rival a enfrentar (o el último si ya ganó todo).
static func next_index(data: Dictionary) -> int:
	return mini(beaten(data), RIVALS.size() - 1)


static func first_win_bonus(index: int) -> int:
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
		"masa": GameRules.DEFAULT_MASA + (0.15 if r.element == 2 else 0.0),
		"bonus_hp": GameRules.HP_PER_LEVEL * level,
		"level": level,
	}


static func rival_kit(index: int) -> Dictionary:
	var r := rival(index)
	var ranks := {}
	for id in r.kit:
		ranks[id] = int(r.rank)
	return {"loadout": r.kit.duplicate(), "ranks": ranks, "passive": r.passive}


## Llena Game.match_config para pelear contra el rival `index`.
static func match_config(index: int, data: Dictionary) -> Dictionary:
	var r := rival(index)
	var stats := rival_stats(index, int(data.get("level", 1)), is_complete(data))
	return {
		"bot_name": TranslationServer.translate(r.name),
		"bot_element": int(r.element),
		"bot_skill": float(r.skill),
		"bot_style": str(r.style),
		"bot_level": int(stats.level),
		"bot_stats": stats,
		"bot_kit": rival_kit(index),
		"pillars": bool(r.pillars),
		"stage_id": "campaign_%d" % index,
		"campaign_index": index,
	}


## Marca la victoria. Devuelve el XP extra si fue la primera vez contra ese rival.
static func record_win(data: Dictionary, index: int) -> int:
	if not data.get("campaign") is Dictionary:
		data["campaign"] = {"beaten": 0}
	if index == beaten(data) and index < RIVALS.size():
		data.campaign.beaten = index + 1
		return first_win_bonus(index)
	if is_complete(data):
		return REPLAY_WIN_BONUS
	return 0
