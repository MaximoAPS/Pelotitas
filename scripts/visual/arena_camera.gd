extends Camera2D
class_name ArenaCamera
## Cámara de la arena. Encuadra a las dos pelotitas con margen: cuando pelean cerca se acerca
## (las pelotitas se ven grandes en el celular) y cuando se separan se aleja hasta mostrar
## toda la arena. Nunca deja a nadie fuera de cuadro ni muestra mucho fuera de la arena.
## Temblor por "trauma" (cuadrático, decae solo) y pequeño empujón de zoom en golpes fuertes.

const MAX_OFFSET := 18.0
## Margen alrededor de las pelotitas, en píxeles de mundo.
const FRAME_MARGIN := Vector2(330.0, 250.0)
## Lo más cerca que llega: así siempre se ve un buen pedazo de arena para esquivar.
const MAX_ZOOM := 1.85
## Lugar arriba para las barras de vida, en píxeles de pantalla.
const TOP_INSET := 120.0

var trauma: float = 0.0
var target_rect: Rect2
var shake_enabled: bool = true
## Cuando es falso, encuadra la arena entera.
var follow_players: bool = true
var _punch: float = 0.0


func _ready() -> void:
	add_to_group("arena_camera")
	shake_enabled = UserPrefs.screen_shake
	target_rect = GameRules.arena_rect()
	position = target_rect.get_center()
	zoom = Vector2.ONE * _arena_zoom()


func add_trauma(amount: float) -> void:
	if shake_enabled:
		trauma = clampf(trauma + amount, 0.0, 1.0)
		_punch = clampf(_punch + amount * 0.04, 0.0, 0.06)


func frame_rect(rect: Rect2) -> void:
	target_rect = rect


func _process(delta: float) -> void:
	var want_zoom := _arena_zoom()
	var want_pos := target_rect.get_center()
	var box := _players_box()
	if follow_players and box.size != Vector2.ZERO:
		var view := get_viewport_rect().size
		var need := box.grow_individual(FRAME_MARGIN.x, FRAME_MARGIN.y, FRAME_MARGIN.x, FRAME_MARGIN.y)
		var fit := minf(view.x / need.size.x, (view.y - TOP_INSET) / need.size.y)
		want_zoom = clampf(fit, want_zoom, MAX_ZOOM)
		want_pos = _clamp_center(box.get_center(), want_zoom)
	var k := clampf(delta * 2.6, 0.0, 1.0)
	zoom = zoom.lerp(Vector2.ONE * want_zoom * (1.0 + _punch), k)
	position = position.lerp(want_pos, clampf(delta * 4.0, 0.0, 1.0))
	# Se limita con el zoom actual: mientras se aleja no muestra más allá del borde.
	if follow_players:
		position = _clamp_center(position, zoom.x)
	_punch = maxf(0.0, _punch - delta * 0.25)
	trauma = maxf(0.0, trauma - delta * 1.8)
	var s := trauma * trauma
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * MAX_OFFSET * s


## Zoom que muestra la arena entera dejando lugar arriba para las barras de vida.
func _arena_zoom() -> float:
	var view := get_viewport_rect().size
	var fit := minf(view.x / maxf(target_rect.size.x + 120.0, 1.0), view.y / maxf(target_rect.size.y + 200.0, 1.0))
	return clampf(fit, 0.6, 1.8)


func _players_box() -> Rect2:
	var box := Rect2()
	var first := true
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node2D) or not (p as Node2D).is_inside_tree():
			continue
		var pos: Vector2 = (p as Node2D).global_position
		if first:
			box = Rect2(pos, Vector2.ZERO)
			first = false
		else:
			box = box.expand(pos)
	if first:
		return Rect2()
	# Una sola pelotita da una caja de tamaño cero: igual vale, el margen la agranda.
	return Rect2(box.position, box.size + Vector2(0.001, 0.001))


## Centro de cámara que no muestra más que un borde fino fuera de la arena.
func _clamp_center(center: Vector2, z: float) -> Vector2:
	var view := get_viewport_rect().size / z
	var arena := target_rect.grow(70.0)
	var half := view * 0.5
	# El HUD tapa la franja de arriba: ahí se deja ver un poco más allá de la pared.
	var top_extra := TOP_INSET / z
	var out := center
	if arena.size.x > view.x:
		out.x = clampf(center.x, arena.position.x + half.x, arena.end.x - half.x)
	else:
		out.x = arena.get_center().x
	if arena.size.y + top_extra > view.y:
		out.y = clampf(center.y, arena.position.y - top_extra + half.y, arena.end.y - half.y)
	else:
		out.y = arena.get_center().y - top_extra * 0.5
	return out
