extends Control
class_name BallPortrait
## Control que muestra una pelotita animada (BallVisual) centrada, para menús.

var visual: BallVisual
var _t: float = 0.0
var bob: bool = true


func setup(element: int, radius: float, mood: String = "") -> BallPortrait:
	custom_minimum_size = Vector2(radius * 2.6, radius * 2.6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual = BallVisual.new()
	visual.radius = radius
	visual.element = element
	visual.mood = mood
	add_child(visual)
	resized.connect(_center)
	return self


func set_element(el: int) -> void:
	if visual:
		visual.set_element(el)


func _center() -> void:
	if visual:
		visual.position = size * 0.5


func _process(delta: float) -> void:
	if visual == null:
		return
	_t += delta
	_center()
	if bob:
		visual.position.y -= absf(sin(_t * 2.6)) * visual.radius * 0.18
		visual.look_dir = Vector2(cos(_t * 0.7), sin(_t * 1.1) * 0.5)
