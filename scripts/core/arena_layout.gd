extends RefCounted
class_name ArenaLayout
## Campos del torneo: qué obstáculos hay, de qué tamaño, cuáles queman y cuáles se mueven.
##
## Todo obstáculo es un círculo (así los tiros, las ondas y la IA usan la misma cuenta).
## Un muro largo es una fila de círculos pegados. Las posiciones son relativas al centro
## de la arena y se mantienen dentro de lo que queda cuando la arena termina de achicarse
## (±480 × ±250), lejos de donde aparecen las pelotitas (±495, 0).
##
## Cada obstáculo: {p: Vector2, r: float, hot: bool, orbit: float, period: float, phase: float, slide: Vector2}
## - orbit > 0: gira alrededor del centro a esa distancia; p da el ángulo inicial.
## - slide != 0: va y viene alrededor de p con esa amplitud.
## Un período negativo gira o va al revés. El tiempo es el de la pelea (el mismo en los dos celulares).

const DEFAULT_FIELD := "pilares"
## Quemadura al tocar un obstáculo que quema, con una pausa entre toques.
const HOT_DAMAGE: int = 8
const HOT_COOLDOWN: float = 0.6

const FIELDS := {
	"abierto": {"name": "Abierto", "desc": "Sin obstáculos."},
	"pilares": {"name": "Pilares", "desc": "Cuatro pilares."},
	"pilares_centro": {"name": "Pilar central", "desc": "Un pilar grande en el medio y cuatro chicos."},
	"pilares_6": {"name": "Seis pilares", "desc": "Seis pilares en hexágono."},
	"estrecho": {"name": "Estrecho", "desc": "Dos muros largos dejan un pasillo en el medio."},
	"laberinto": {"name": "Laberinto", "desc": "Muros largos que cortan el paso y la línea de tiro."},
	"peligroso": {"name": "Brasas", "desc": "Pilares que queman al tocarlos."},
	"peligroso_muro": {"name": "Lava", "desc": "Muros que queman y pilares."},
	"movil": {"name": "Carrusel", "desc": "Cuatro pilares que giran alrededor del centro."},
	"movil_vaiven": {"name": "Vaivén", "desc": "Dos pilares que suben y bajan, y uno quieto en el medio."},
	"movil_peligroso": {"name": "Tormenta de fuego", "desc": "Pilares que giran y un centro que quema."},
}


static func has(id: String) -> bool:
	return FIELDS.has(id)


static func display_name(id: String) -> String:
	return str(FIELDS.get(id, FIELDS[DEFAULT_FIELD]).name)


static func description(id: String) -> String:
	return str(FIELDS.get(id, FIELDS[DEFAULT_FIELD]).desc)


static func _pillar(p: Vector2, r: float = GameRules.PILLAR_RADIUS, hot: bool = false) -> Dictionary:
	return {"p": p, "r": r, "hot": hot, "orbit": 0.0, "period": 0.0, "phase": 0.0, "slide": Vector2.ZERO}


## Fila de círculos pegados de a hasta b (un muro).
static func _chain(a: Vector2, b: Vector2, r: float, hot: bool = false) -> Array:
	var out := []
	var n := maxi(1, int(ceil(a.distance_to(b) / (r * 1.2))))
	for i in n + 1:
		out.append(_pillar(a.lerp(b, float(i) / float(n)), r, hot))
	return out


static func _orbiter(angle: float, dist: float, r: float, period: float, hot: bool = false) -> Dictionary:
	var o := _pillar(Vector2.RIGHT.rotated(angle) * dist, r, hot)
	o.orbit = dist
	o.period = period
	return o


static func _slider(p: Vector2, amp: Vector2, r: float, period: float, phase: float = 0.0) -> Dictionary:
	var o := _pillar(p, r)
	o.slide = amp
	o.period = period
	o.phase = phase
	return o


## Obstáculos del campo, con posiciones relativas al centro.
static func obstacles(id: String) -> Array:
	match id:
		"abierto":
			return []
		"pilares_centro":
			return [_pillar(Vector2.ZERO, 85.0),
				_pillar(Vector2(-330, -150), 32.0), _pillar(Vector2(330, -150), 32.0),
				_pillar(Vector2(-330, 150), 32.0), _pillar(Vector2(330, 150), 32.0)]
		"pilares_6":
			return [_pillar(Vector2(-300, 0), 44.0), _pillar(Vector2(300, 0), 44.0),
				_pillar(Vector2(-150, -170), 44.0), _pillar(Vector2(150, -170), 44.0),
				_pillar(Vector2(-150, 170), 44.0), _pillar(Vector2(150, 170), 44.0)]
		"estrecho":
			return _chain(Vector2(-300, -150), Vector2(300, -150), 30.0) + _chain(Vector2(-300, 150), Vector2(300, 150), 30.0)
		"laberinto":
			# Simétrico respecto del centro: los dos lados tienen el mismo campo.
			return (_chain(Vector2(-170, -215), Vector2(-170, -20), 26.0) + _chain(Vector2(170, 20), Vector2(170, 215), 26.0)
				+ _chain(Vector2(-40, 0), Vector2(40, 0), 26.0)
				+ _chain(Vector2(-360, 70), Vector2(-360, 200), 26.0) + _chain(Vector2(360, -200), Vector2(360, -70), 26.0))
		"peligroso":
			return [_pillar(Vector2(-250, -150), 46.0, true), _pillar(Vector2(250, -150), 46.0, true),
				_pillar(Vector2(-250, 150), 46.0, true), _pillar(Vector2(250, 150), 46.0, true),
				_pillar(Vector2.ZERO, 40.0, true)]
		"peligroso_muro":
			return (_chain(Vector2(-110, -160), Vector2(110, -160), 26.0, true) + _chain(Vector2(-110, 160), Vector2(110, 160), 26.0, true)
				+ [_pillar(Vector2(-320, 0), 44.0), _pillar(Vector2(320, 0), 44.0)])
		"movil":
			return [_orbiter(PI * 0.25, 195.0, 42.0, 16.0), _orbiter(PI * 0.75, 195.0, 42.0, 16.0),
				_orbiter(PI * 1.25, 195.0, 42.0, 16.0), _orbiter(PI * 1.75, 195.0, 42.0, 16.0)]
		"movil_vaiven":
			return [_slider(Vector2(-230, 0), Vector2(0, 150), 46.0, 6.0), _slider(Vector2(230, 0), Vector2(0, 150), 46.0, 6.0, PI),
				_pillar(Vector2.ZERO, 50.0)]
		"movil_peligroso":
			return [_orbiter(0.0, 205.0, 38.0, -12.0), _orbiter(TAU / 3.0, 205.0, 38.0, -12.0), _orbiter(TAU * 2.0 / 3.0, 205.0, 38.0, -12.0),
				_pillar(Vector2.ZERO, 55.0, true)]
		_:
			var out := []
			for off in GameRules.PILLAR_OFFSETS:
				out.append(_pillar(off))
			return out


static func is_moving(ob: Dictionary) -> bool:
	return float(ob.get("period", 0.0)) != 0.0


static func has_moving(id: String) -> bool:
	for ob in obstacles(id):
		if is_moving(ob):
			return true
	return false


## Posición del obstáculo en el momento t de la pelea.
static func position_at(ob: Dictionary, center: Vector2, t: float) -> Vector2:
	var p: Vector2 = ob.p
	var period := float(ob.get("period", 0.0))
	if period == 0.0:
		return center + p
	var w := TAU / period
	if float(ob.get("orbit", 0.0)) > 0.0:
		return center + p.rotated(w * t)
	return center + p + Vector2(ob.slide) * sin(w * t + float(ob.get("phase", 0.0)))


## Círculos del campo en el momento t: Vector3(x, y, radio).
static func circles(id: String, center: Vector2, t: float = 0.0) -> Array:
	var out := []
	for ob in obstacles(id):
		var p := position_at(ob, center, t)
		out.append(Vector3(p.x, p.y, float(ob.r)))
	return out
