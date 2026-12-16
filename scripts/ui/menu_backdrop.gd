extends Control
class_name MenuBackdrop
## Fondo vivo de los menús: piso de la arena con shader y pelotitas que rebotan
## entre sí y contra los bordes (choque elástico de masas iguales). Tocar una la empuja.

const FLOOR_SHADER := preload("res://assets/shaders/arena_floor.gdshader")

var ball_count: int = 6
var _floor: ColorRect
var _layer: Node2D
var _balls: Array = []  # {v: BallVisual, vel: Vector2}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_floor = ColorRect.new()
	_floor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_SHADER
	_floor.material = mat
	add_child(_floor)
	_layer = Node2D.new()
	add_child(_layer)
	resized.connect(_on_resized)
	_on_resized()
	for i in ball_count:
		_spawn(i)


func _on_resized() -> void:
	if _floor and _floor.material:
		(_floor.material as ShaderMaterial).set_shader_parameter("size", size)


func _spawn(i: int) -> void:
	var v := BallVisual.new()
	v.radius = randf_range(46.0, 78.0)
	v.element = i % 4
	_layer.add_child(v)
	var area := size if size.x > 10.0 else Vector2(1920, 1080)
	v.position = Vector2(randf_range(120.0, area.x - 120.0), randf_range(120.0, area.y - 120.0))
	var vel := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(140.0, 260.0)
	_balls.append({"v": v, "vel": vel})


func _process(delta: float) -> void:
	var area := size
	for b in _balls:
		var v: BallVisual = b.v
		var r := v.radius
		v.position += b.vel * delta
		if v.position.x < r and b.vel.x < 0.0:
			_wall(b, Vector2.RIGHT)
		elif v.position.x > area.x - r and b.vel.x > 0.0:
			_wall(b, Vector2.LEFT)
		if v.position.y < r and b.vel.y < 0.0:
			_wall(b, Vector2.DOWN)
		elif v.position.y > area.y - r and b.vel.y > 0.0:
			_wall(b, Vector2.UP)
		v.position = v.position.clamp(Vector2(r, r), area - Vector2(r, r))
		# Fricción suave hacia una velocidad de crucero para que nunca se queden quietas.
		var speed: float = b.vel.length()
		if speed > 260.0:
			b.vel = b.vel * lerpf(1.0, 260.0 / speed, clampf(delta * 0.8, 0.0, 1.0))
		elif speed < 120.0:
			b.vel = b.vel.normalized() * 120.0 if speed > 1.0 else Vector2.RIGHT * 120.0
		v.velocity_hint = b.vel
		v.look_dir = b.vel.normalized()
	for i in _balls.size():
		for j in range(i + 1, _balls.size()):
			_collide(_balls[i], _balls[j])


func _wall(b: Dictionary, normal: Vector2) -> void:
	b.vel = b.vel.bounce(normal)
	(b.v as BallVisual).squash(normal, 0.16)


func _collide(a: Dictionary, b: Dictionary) -> void:
	var va: BallVisual = a.v
	var vb: BallVisual = b.v
	var d := vb.position - va.position
	var min_d := va.radius + vb.radius
	var dist := d.length()
	if dist >= min_d or dist < 0.01:
		return
	var n := d / dist
	var rel: float = (a.vel - b.vel).dot(n)
	var overlap := (min_d - dist) * 0.5
	va.position -= n * overlap
	vb.position += n * overlap
	if rel <= 0.0:
		return
	# Masa proporcional al área: las grandes empujan más.
	var ma := va.radius * va.radius
	var mb := vb.radius * vb.radius
	var imp := 2.0 * rel / (ma + mb)
	a.vel -= n * imp * mb
	b.vel += n * imp * ma
	va.squash(-n, 0.2)
	vb.squash(n, 0.2)
	if is_visible_in_tree() and rel > 160.0:
		Sfx.play("bonk", 0.25, 0.15)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		for b in _balls:
			var v: BallVisual = b.v
			if v.position.distance_to(event.position) < v.radius * 1.3:
				b.vel = (v.position - event.position).normalized() * 900.0 + Vector2.UP * 200.0
				v.hit(0.6)
				Sfx.play("bonk", 0.6, 0.1)
				accept_event()
				return
