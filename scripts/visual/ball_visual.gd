extends Node2D
class_name BallVisual
## Dibujo de una pelotita: sombra, cuerpo con shader elemental, cara expresiva y squash.

const BALL_SHADER := preload("res://assets/shaders/ball.gdshader")

var radius: float = 20.0
var element: int = 0
var look_dir: Vector2 = Vector2.RIGHT
var velocity_hint: Vector2 = Vector2.ZERO
var mood: String = ""  # "", "aim", "hurt", "dizzy", "win"
## Anillo en el piso para reconocer tu pelotita (transparente = sin anillo).
var marker_color: Color = Color(0, 0, 0, 0)
var marker_local: bool = false  # flechita arriba: "esta sos vos"

var _rig: Node2D
var _body: Sprite2D
var _face: Node2D
var _mat: ShaderMaterial
var _flash: float = 0.0
var _squash: float = 0.0
var _squash_dir: Vector2 = Vector2.RIGHT
var _blink: float = 0.0
var _blink_timer: float = 2.0
var _hurt_t: float = 0.0
var _eye_dir: Vector2 = Vector2.RIGHT
var _trail: Array[Vector2] = []  # posiciones globales recientes, para la estela cuando va rápido
var _trail_t: float = 0.0

static var _tex: Texture2D


static func white_texture() -> Texture2D:
	if _tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_tex = ImageTexture.create_from_image(img)
	return _tex


func _ready() -> void:
	_rig = Node2D.new()
	add_child(_rig)
	_body = Sprite2D.new()
	_body.texture = white_texture()
	_mat = ShaderMaterial.new()
	_mat.shader = BALL_SHADER
	_body.material = _mat
	_rig.add_child(_body)
	_face = Node2D.new()
	_face.draw.connect(_draw_face)
	_rig.add_child(_face)
	set_element(element)


func set_element(el: int) -> void:
	element = el
	if _mat == null:
		return
	var pal := GameRules.element_palette(el)
	_mat.set_shader_parameter("element", el)
	_mat.set_shader_parameter("base_color", pal[0])
	_mat.set_shader_parameter("accent_color", pal[1])
	_mat.set_shader_parameter("seed", randf())
	_body.scale = Vector2.ONE * (radius * 2.0 / 64.0)
	queue_redraw()


func hit(strength: float = 1.0) -> void:
	_flash = 1.0
	_hurt_t = 0.35 + 0.2 * strength
	squash(Vector2.RIGHT.rotated(randf() * TAU), 0.18 * strength)


func squash(normal: Vector2, amount: float) -> void:
	if normal.length_squared() < 0.0001:
		return
	_squash_dir = normal.normalized()
	_squash = clampf(maxf(_squash, amount), 0.0, 0.4)


func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	_hurt_t = maxf(0.0, _hurt_t - delta)
	_squash = move_toward(_squash, 0.0, delta * 1.6)
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 0.12
		_blink_timer = randf_range(2.0, 4.5)
	_blink = maxf(0.0, _blink - delta)
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.016
		if velocity_hint.length() > 330.0:
			_trail.push_front(global_position)
		elif not _trail.is_empty():
			_trail.pop_back()
		if _trail.size() > 9:
			_trail.pop_back()
	_mat.set_shader_parameter("flash", _flash)
	# Squash al chocar; si no, estirar un poco según velocidad.
	var dir := _squash_dir
	var amount := -_squash
	var speed := velocity_hint.length()
	if _squash < 0.02 and speed > 40.0:
		dir = velocity_hint / speed
		amount = clampf(speed / 1600.0, 0.0, 0.12)
	_rig.rotation = dir.angle()
	_rig.scale = Vector2(1.0 + amount, 1.0 - amount * 0.8)
	_face.rotation = -_rig.rotation
	var want := look_dir if look_dir.length_squared() > 0.01 else Vector2.RIGHT
	_eye_dir = _eye_dir.lerp(want.normalized(), clampf(delta * 10.0, 0.0, 1.0))
	_face.queue_redraw()
	queue_redraw()


func _draw() -> void:
	# Sombra en el piso (no rota con el rig).
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * radius * 1.05, sin(a) * radius * 0.45 + radius * 0.85))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.28))
	var pal := GameRules.element_palette(element)
	# Estela: círculos que se achican hacia atrás, del color del elemento.
	for i in range(_trail.size() - 1, -1, -1):
		var k := 1.0 - float(i + 1) / 10.0
		draw_circle(to_local(_trail[i]), radius * (0.35 + 0.6 * k), Color(pal[0].lerp(pal[1], 0.4), 0.28 * k))
	# Halo suave del elemento alrededor de la pelotita.
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004 + float(element))
	draw_circle(Vector2.ZERO, radius * (1.32 + 0.05 * pulse), Color(pal[1], 0.07 + 0.04 * pulse))
	draw_circle(Vector2.ZERO, radius * 1.15, Color(pal[1], 0.08))
	if marker_color.a > 0.0:
		var ring := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			ring.append(Vector2(cos(a) * radius * 1.45, sin(a) * radius * 0.62 + radius * 0.85))
		draw_polyline(ring, marker_color, 4.0, true)
	if marker_local:
		var bob := sin(Time.get_ticks_msec() * 0.006) * 5.0
		var tip := Vector2(0, -radius * 1.55 + bob)
		var tri := PackedVector2Array([tip, tip + Vector2(-13, -16), tip + Vector2(13, -16)])
		draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(0, 3), tri[1] + Vector2(0, 3), tri[2] + Vector2(0, 3)]), Color(0, 0, 0, 0.35))
		draw_colored_polygon(tri, Color(1, 1, 1, 0.9))


func _draw_face() -> void:
	var r := radius
	var off := _eye_dir * r * 0.22
	var eye_y := -r * 0.12
	var spacing := r * 0.36
	var dark := Color(0.08, 0.06, 0.1)
	if _hurt_t > 0.0 or mood == "dizzy":
		for s in [-1.0, 1.0]:
			var c := Vector2(s * spacing, eye_y) + off * 0.5
			var w := r * 0.16
			_face.draw_line(c + Vector2(-w, -w), c + Vector2(w, w), dark, r * 0.11, true)
			_face.draw_line(c + Vector2(-w, w), c + Vector2(w, -w), dark, r * 0.11, true)
		_face.draw_arc(Vector2(0, r * 0.38) + off * 0.4, r * 0.14, PI * 1.15, PI * 1.85, 10, dark, r * 0.08, true)
		return
	var open := 1.0 if _blink <= 0.0 else 0.15
	for s in [-1.0, 1.0]:
		var c := Vector2(s * spacing, eye_y) + off * 0.45
		var eye_r := r * 0.24
		_draw_ellipse(c, Vector2(eye_r * 0.85, eye_r * open), Color(1, 1, 1, 0.97))
		if open > 0.5:
			_draw_ellipse(c + off * 0.5, Vector2(eye_r * 0.5, eye_r * 0.55), dark)
			_face.draw_circle(c + off * 0.5 + Vector2(-eye_r * 0.18, -eye_r * 0.22), eye_r * 0.16, Color.WHITE)
		if mood == "aim":
			_face.draw_line(c + Vector2(s * eye_r, -eye_r * 1.4), c + Vector2(-s * eye_r * 0.8, -eye_r * 0.95), dark, r * 0.09, true)
	if mood == "win":
		_face.draw_arc(Vector2(0, r * 0.3) + off * 0.4, r * 0.2, 0.15, PI - 0.15, 12, dark, r * 0.08, true)


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	_face.draw_colored_polygon(pts, color)
