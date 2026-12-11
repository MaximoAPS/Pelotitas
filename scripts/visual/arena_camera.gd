extends Camera2D
class_name ArenaCamera
## Cámara de la arena: encuadra el rectángulo jugable (zoom in cuando la arena se achica)
## y aplica temblor por "trauma" (cuadrático, decae solo). Ambos jugadores siempre en pantalla.

const MAX_OFFSET := 18.0
var trauma: float = 0.0
var target_rect: Rect2
var shake_enabled: bool = true


func _ready() -> void:
	add_to_group("arena_camera")
	shake_enabled = UserPrefs.screen_shake
	target_rect = GameRules.arena_rect()
	position = target_rect.get_center()
	zoom = Vector2.ONE * _wanted_zoom()


func add_trauma(amount: float) -> void:
	if shake_enabled:
		trauma = clampf(trauma + amount, 0.0, 1.0)


func frame_rect(rect: Rect2) -> void:
	target_rect = rect


func _process(delta: float) -> void:
	var want := _wanted_zoom()
	zoom = zoom.lerp(Vector2.ONE * want, clampf(delta * 2.0, 0.0, 1.0))
	position = position.lerp(target_rect.get_center(), clampf(delta * 3.0, 0.0, 1.0))
	trauma = maxf(0.0, trauma - delta * 1.8)
	var s := trauma * trauma
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * MAX_OFFSET * s


## Encuadra la arena dejando lugar arriba para las barras de vida.
func _wanted_zoom() -> float:
	var view := get_viewport_rect().size
	var fit := minf(view.x / maxf(target_rect.size.x + 120.0, 1.0), view.y / maxf(target_rect.size.y + 200.0, 1.0))
	return clampf(fit, 0.6, 1.8)
