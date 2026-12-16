extends RefCounted
class_name SkillCatalog
## Catálogo del árbol de habilidades (GDD 5.5, tier 1).
##
## Por elemento: disparo básico (rangos 1–3) → al nv 2 abre 3 usables de tier 2
## (rangos 1–3) → cada usable a nv 2 abre su pasiva. Se llevan 3 botones + 1 pasiva.
##
## Kit inicial (decisión para cumplir "tres ataques con botones" desde el nivel 1):
## el disparo del elemento dominante, la Embestida (neutral) y el primer usable
## de tier 2 de ese elemento vienen gratis. Lo demás cuesta 1 punto del elemento por rango.

const MAX_RANK := 3
const NEUTRAL := -1
const DASH_ID := "embestida"
## La Embestida tiene su propio botón (entre el 2 y el 3): no ocupa ninguno de los 3 lugares.
const DASH_SLOT := 3

## id → datos. type: "shot", "usable" o "passive". unlock: {id, rank} requisito.
const SKILLS := {
	# --- Fuego ---
	"disparo_fuego_basico": {"name": "Disparo de Fuego", "element": 0, "type": "shot", "res": "res://resources/abilities/disparo_fuego.tres", "icon": "shot",
		"desc": "Tiro recto que pega fuerte. Cada rango suma daño."},
	"bola_de_fuego": {"name": "Bola de Fuego", "element": 0, "type": "usable", "res": "res://resources/abilities/especial_fuego.tres", "icon": "fireball",
		"desc": "Explota al tocar y quema en área.", "unlock": {"id": "disparo_fuego_basico", "rank": 2}},
	"muro_de_fuego": {"name": "Muro de Fuego", "element": 0, "type": "usable", "res": "res://resources/abilities/fuego_muro.tres", "icon": "firewall",
		"desc": "Un muro de cinco llamas frente a vos que queman y frenan tiros.", "unlock": {"id": "disparo_fuego_basico", "rank": 2}},
	"brasas": {"name": "Brasas", "element": 0, "type": "usable", "res": "res://resources/abilities/fuego_brasas.tres", "icon": "embers",
		"desc": "Abanico de cinco chispas de corto alcance.", "unlock": {"id": "disparo_fuego_basico", "rank": 2}},
	"estallido": {"name": "Estallido", "element": 0, "type": "usable", "res": "res://resources/abilities/fuego_estallido.tres", "icon": "mines",
		"desc": "Suelta tres minas en zigzag hacia el rival que explotan al rato.", "unlock": {"id": "disparo_fuego_basico", "rank": 2}},
	"p_ascuas": {"name": "Ascuas", "element": 0, "type": "passive", "res": "res://resources/abilities/pasivas/p_ascuas.tres",
		"desc": "+10% de ataque.", "unlock": {"id": "bola_de_fuego", "rank": 2}},
	"p_piel_ardiente": {"name": "Piel Ardiente", "element": 0, "type": "passive", "res": "res://resources/abilities/pasivas/p_piel_ardiente.tres",
		"desc": "Quien te choca se quema: 6 de daño.", "unlock": {"id": "muro_de_fuego", "rank": 2}},
	"p_mecha_corta": {"name": "Mecha Corta", "element": 0, "type": "passive", "res": "res://resources/abilities/pasivas/p_mecha_corta.tres",
		"desc": "Los botones 2 y 3 recargan 15% más rápido.", "unlock": {"id": "brasas", "rank": 2}},
	# --- Agua ---
	"disparo_agua_basico": {"name": "Disparo de Agua", "element": 1, "type": "shot", "res": "res://resources/abilities/disparo_agua.tres", "icon": "shot",
		"desc": "Tiro que se curva hacia el rival. Cada rango lo curva más."},
	"ola": {"name": "Ola", "element": 1, "type": "usable", "res": "res://resources/abilities/especial_agua.tres", "icon": "wave",
		"desc": "Atraviesa y empuja fuerte.", "unlock": {"id": "disparo_agua_basico", "rank": 2}},
	"torbellino": {"name": "Torbellino", "element": 1, "type": "usable", "res": "res://resources/abilities/agua_torbellino.tres", "icon": "whirl",
		"desc": "Dos gotas giran a tu alrededor: pegan y te cubren.", "unlock": {"id": "disparo_agua_basico", "rank": 2}},
	"rebote": {"name": "Rebote", "element": 1, "type": "usable", "res": "res://resources/abilities/agua_rebote.tres", "icon": "bounce",
		"desc": "Tiro que rebota tres veces en paredes y obstáculos.", "unlock": {"id": "disparo_agua_basico", "rank": 2}},
	"charco": {"name": "Charco", "element": 1, "type": "usable", "res": "res://resources/abilities/agua_charco.tres", "icon": "puddle",
		"desc": "Charco delante tuyo: el rival resbala encima y los golpes lo empujan más.", "unlock": {"id": "disparo_agua_basico", "rank": 2}},
	"p_escudo_de_agua": {"name": "Escudo de Agua", "element": 1, "type": "passive", "res": "res://resources/abilities/pasivas/p_escudo_de_agua.tres",
		"desc": "Recibís 12% menos daño.", "unlock": {"id": "ola", "rank": 2}},
	"p_marea": {"name": "Marea", "element": 1, "type": "passive", "res": "res://resources/abilities/pasivas/p_marea.tres",
		"desc": "Recuperás 1 de vida cada 4 segundos.", "unlock": {"id": "torbellino", "rank": 2}},
	"p_espuma": {"name": "Espuma", "element": 1, "type": "passive", "res": "res://resources/abilities/pasivas/p_espuma.tres",
		"desc": "Las paredes te hacen 40% menos daño.", "unlock": {"id": "rebote", "rank": 2}},
	# --- Tierra ---
	"disparo_tierra_basico": {"name": "Disparo de Tierra", "element": 2, "type": "shot", "res": "res://resources/abilities/disparo_tierra.tres", "icon": "shot",
		"desc": "Tiro pesado que gana los choques. Cada rango suma masa."},
	"temblor": {"name": "Temblor", "element": 2, "type": "usable", "res": "res://resources/abilities/especial_tierra.tres", "icon": "quake",
		"desc": "Onda alrededor tuyo que golpea y aleja.", "unlock": {"id": "disparo_tierra_basico", "rank": 2}},
	"muro_de_tierra": {"name": "Muro de Tierra", "element": 2, "type": "usable", "res": "res://resources/abilities/tierra_muro.tres", "icon": "rockwall",
		"desc": "Un muro de cinco rocas que paran los tiros enemigos.", "unlock": {"id": "disparo_tierra_basico", "rank": 2}},
	"roca": {"name": "Roca", "element": 2, "type": "usable", "res": "res://resources/abilities/tierra_roca.tres", "icon": "boulder",
		"desc": "Roca lenta y enorme que arrastra al rival.", "unlock": {"id": "disparo_tierra_basico", "rank": 2}},
	"p_armadura_de_roca": {"name": "Armadura de Roca", "element": 2, "type": "passive", "res": "res://resources/abilities/pasivas/p_armadura_de_roca.tres",
		"desc": "+20% de defensa y 5% menos velocidad.", "unlock": {"id": "temblor", "rank": 2}},
	"p_raices": {"name": "Raíces", "element": 2, "type": "passive", "res": "res://resources/abilities/pasivas/p_raices.tres",
		"desc": "+30% de masa: te empujan menos.", "unlock": {"id": "muro_de_tierra", "rank": 2}},
	"p_puno_de_piedra": {"name": "Puño de Piedra", "element": 2, "type": "passive", "res": "res://resources/abilities/pasivas/p_puno_de_piedra.tres",
		"desc": "La Embestida pega 60% más.", "unlock": {"id": "roca", "rank": 2}},
	# --- Aire ---
	"disparo_viento_basico": {"name": "Disparo de Viento", "element": 3, "type": "shot", "res": "res://resources/abilities/disparo_viento.tres", "icon": "shot",
		"desc": "El tiro más rápido. Cada rango lo acelera."},
	"corriente": {"name": "Corriente", "element": 3, "type": "usable", "res": "res://resources/abilities/viento_corriente.tres", "icon": "current",
		"desc": "Sale muy lenta y de golpe acelera a mucha velocidad.", "unlock": {"id": "disparo_viento_basico", "rank": 2}},
	"tornado": {"name": "Tornado", "element": 3, "type": "usable", "res": "res://resources/abilities/aire_tornado.tres", "icon": "tornado",
		"desc": "Remolino que persigue al rival.", "unlock": {"id": "disparo_viento_basico", "rank": 2}},
	"remolino": {"name": "Remolino", "element": 3, "type": "usable", "res": "res://resources/abilities/viento_remolino.tres", "icon": "vortex",
		"desc": "Remolino quieto delante tuyo: atrae a la pelotita rival y se traga sus tiros.", "unlock": {"id": "disparo_viento_basico", "rank": 2}},
	"p_velocidad_del_viento": {"name": "Velocidad del Viento", "element": 3, "type": "passive", "res": "res://resources/abilities/pasivas/p_velocidad_del_viento.tres",
		"desc": "+12% de velocidad máxima.", "unlock": {"id": "corriente", "rank": 2}},
	"p_ojo_del_viento": {"name": "Ojo del Viento", "element": 3, "type": "passive", "res": "res://resources/abilities/pasivas/p_ojo_del_viento.tres",
		"desc": "Tus tiros vuelan 25% más rápido.", "unlock": {"id": "tornado", "rank": 2}},
	"p_viento_a_favor": {"name": "Viento a Favor", "element": 3, "type": "passive", "res": "res://resources/abilities/pasivas/p_viento_a_favor.tres",
		"desc": "La Embestida recarga 35% más rápido.", "unlock": {"id": "remolino", "rank": 2}},
	# --- Neutral ---
	"embestida": {"name": "Embestida", "element": -1, "type": "usable", "res": "res://resources/abilities/embestida.tres", "icon": "dash",
		"desc": "Salto de velocidad. Si chocás al rival en plena carga, le pegás."},
}

## Primer usable de tier 2 de cada elemento: viene gratis en el kit inicial.
const STARTER_SPECIAL := ["bola_de_fuego", "ola", "temblor", "corriente"]

## Habilidades que cambiaron de nombre (16/12): las partidas guardadas pasan a la nueva.
const RENAMED := {"burbuja": "rebote", "rafaga": "corriente", "vendaval": "remolino"}


static func has(id: String) -> bool:
	return SKILLS.has(id)


static func info(id: String) -> Dictionary:
	return SKILLS.get(id, {})


static func display_name(id: String) -> String:
	return TranslationServer.translate(str(info(id).get("name", id)))


static func shot_id(element: int) -> String:
	return GameRules.basic_shot_id(element)


static func element_of(id: String) -> int:
	return int(info(id).get("element", NEUTRAL))


static func type_of(id: String) -> String:
	return str(info(id).get("type", ""))


## Habilidades de un elemento, en el orden del árbol.
static func tree(element: int) -> Array[String]:
	var out: Array[String] = []
	for id in SKILLS:
		if element_of(id) == element:
			out.append(id)
	return out


static func passive_for(usable_id: String) -> String:
	for id in SKILLS:
		var u: Dictionary = info(id).get("unlock", {})
		if type_of(id) == "passive" and u.get("id", "") == usable_id:
			return id
	return ""


## Lo que viene gratis según el elemento dominante (no ocupa puntos).
static func innate(dominant: int) -> Dictionary:
	return {shot_id(dominant): 1, DASH_ID: 1, STARTER_SPECIAL[clampi(dominant, 0, 3)]: 1}


## Kit armado para jugar: 3 botones (vacío = sin habilidad), rangos, Embestida y pasiva (vacía = ninguna).
static func default_kit(dominant: int, rank: int = 1) -> Dictionary:
	var el := clampi(dominant, 0, 3)
	var ids := [shot_id(el), STARTER_SPECIAL[el], ""]
	var ranks := {}
	for id in ids:
		if id != "":
			ranks[id] = rank
	return {"loadout": ids, "ranks": ranks, "passive": "", "dash_rank": rank}


## Corrige un kit que venga de disco o de la red: ids válidos y en el tipo de slot correcto.
static func sanitize_kit(kit: Variant, dominant: int) -> Dictionary:
	var base := default_kit(dominant)
	if not kit is Dictionary:
		return base
	var out := {"loadout": [], "ranks": {}, "passive": "", "dash_rank": 1}
	var src: Array = kit.get("loadout", []) if kit.get("loadout", []) is Array else []
	var ranks: Dictionary = kit.get("ranks", {}) if kit.get("ranks", {}) is Dictionary else {}
	# Cualquier botón acepta un disparo o una activa, sin repetir. La Embestida va aparte.
	var had_dash := false
	for slot in 3:
		var id := str(src[slot]) if slot < src.size() else ""
		had_dash = had_dash or id == DASH_ID
		var ok: bool = has(id) and type_of(id) in ["shot", "usable"] and id != DASH_ID and not id in out.loadout
		out.loadout.append(id if ok else "")
	# Un lugar que quedó vacío porque tenía la Embestida (kits guardados antes de su botón propio)
	# se llena con otra habilidad aprendida; si no, con el kit inicial.
	var pool: Array = []
	if had_dash:
		for id in SKILLS:
			if id != DASH_ID and type_of(id) in ["shot", "usable"] and int(ranks.get(id, 0)) > 0:
				pool.append(id)
	pool.append_array(base.loadout)
	for slot in 3:
		if out.loadout[slot] != "":
			continue
		for fallback in pool:
			if fallback != "" and not fallback in out.loadout:
				out.loadout[slot] = fallback
				break
	for id in out.loadout:
		if id != "":
			out.ranks[id] = clampi(int(ranks.get(id, 1)), 1, MAX_RANK)
	out.dash_rank = clampi(int(kit.get("dash_rank", ranks.get(DASH_ID, 1))), 1, MAX_RANK)
	var pas := str(kit.get("passive", ""))
	out.passive = pas if has(pas) and type_of(pas) == "passive" else ""
	return out


static func load_ability(id: String) -> Ability:
	var path := str(info(id).get("res", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	return res.duplicate() if res else null
