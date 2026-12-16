extends Node2D
class_name ArenaDecor
## Dibuja todo lo que rodea al piso: fondo del tema, rocas y cristales fuera de la arena, paredes
## con bisel y luz interior, columnas de las esquinas con una gema que late, y pilares de piedra
## con runas del color del tema. La física vive en los StaticBody2D de la arena.

var rect: Rect2 = Rect2()
var pillars: Array = []  # Vector3(x, y, radio)
var hot: Array = []  # bool por obstáculo: quema al tocarlo
var danger: float = 0.0  # 0..1 cuánto se achicó la arena
var theme_data: Dictionary = ArenaTheme.of(3)
var _pulse: float = 0.0
var _t: float = 0.0
var _props: Array = []  # {p, r, kind, rot, shade}
var _props_for: Rect2 = Rect2()
var _back: Node2D


func _ready() -> void:
	# El fondo y las rocas van detrás del piso: un hijo con z negativo.
	_back = Node2D.new()
	_back.z_index = -30
	_back.draw.connect(_draw_backdrop)
	add_child(_back)


func set_layout(p_rect: Rect2, p_pillars: Array, p_danger: float, p_hot: Array = []) -> void:
	rect = p_rect
	pillars = p_pillars
	hot = p_hot
	if p_danger > danger:
		_pulse = 1.0
	danger = p_danger
	if _props_for == Rect2():
		_props_for = p_rect
		_make_props()
	queue_redraw()
	if _back:
		_back.queue_redraw()


## Obstáculos que se mueven: posiciones nuevas cada cuadro (el dibujo ya se repite en _process).
func set_obstacles(p_pillars: Array, p_hot: Array) -> void:
	pillars = p_pillars
	hot = p_hot


func set_theme_element(element: int) -> void:
	theme_data = ArenaTheme.of(element)
	queue_redraw()
	if _back:
		_back.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 1.5)
	queue_redraw()
	if _back and int(_t * 20.0) % 3 == 0:
		_back.queue_redraw()


## Rocas y cristales fijos alrededor de la arena original (no se mueven cuando se achica).
func _make_props() -> void:
	_props.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var outer := _props_for.grow(60.0)
	var n := 46
	for i in n:
		var side := i % 4
		var u := rng.randf()
		var off := rng.randf_range(20.0, 260.0)
		var p := Vector2.ZERO
		match side:
			0: p = Vector2(lerpf(outer.position.x - 200, outer.end.x + 200, u), outer.position.y - off)
			1: p = Vector2(lerpf(outer.position.x - 200, outer.end.x + 200, u), outer.end.y + off)
			2: p = Vector2(outer.position.x - off, lerpf(outer.position.y, outer.end.y, u))
			_: p = Vector2(outer.end.x + off, lerpf(outer.position.y, outer.end.y, u))
		_props.append({"p": p, "r": rng.randf_range(16.0, 46.0), "kind": rng.randi() % 3, "rot": rng.randf() * TAU, "shade": rng.randf_range(0.7, 1.1)})


func _draw() -> void:
	if rect.size.x <= 0.0:
		return
	var glow: Color = theme_data.glow
	var wall: Color = (theme_data.wall as Color).lerp(Color(0.62, 0.16, 0.2), danger)
	var t := GameRules.WALL_THICKNESS
	var outer := rect
	var inner := rect.grow(-t)
	# Sombra larga hacia afuera y sombra interior sobre el piso.
	for s in 4:
		draw_rect(outer.grow(8.0 + s * 8.0), Color(0, 0, 0, 0.12), false, 8.0)
	for s in 5:
		draw_rect(inner.grow(-2.0 - s * 5.0), Color(0, 0, 0, 0.09 - s * 0.015), false, 5.0)
	# Paredes: cara superior con degradé (claro arriba-izquierda), filo luminoso interior.
	var faces := [Rect2(outer.position, Vector2(outer.size.x, t)), Rect2(Vector2(outer.position.x, outer.end.y - t), Vector2(outer.size.x, t)),
			Rect2(outer.position, Vector2(t, outer.size.y)), Rect2(Vector2(outer.end.x - t, outer.position.y), Vector2(t, outer.size.y))]
	for i in faces.size():
		var r: Rect2 = faces[i]
		draw_rect(r, wall.darkened(0.15 if i == 1 or i == 3 else 0.0))
		var hi := Rect2(r.position, Vector2(r.size.x, r.size.y * 0.45)) if i < 2 else Rect2(r.position, Vector2(r.size.x * 0.45, r.size.y))
		draw_rect(hi, Color(1, 1, 1, 0.08))
	# Ladrillos marcados en las paredes.
	var brick := 64.0
	var x := outer.position.x + brick
	while x < outer.end.x - 1.0:
		draw_line(Vector2(x, outer.position.y + 3), Vector2(x, outer.position.y + t - 3), Color(0, 0, 0, 0.22), 2.0)
		draw_line(Vector2(x, outer.end.y - t + 3), Vector2(x, outer.end.y - 3), Color(0, 0, 0, 0.22), 2.0)
		x += brick
	var y := outer.position.y + brick
	while y < outer.end.y - 1.0:
		draw_line(Vector2(outer.position.x + 3, y), Vector2(outer.position.x + t - 3, y), Color(0, 0, 0, 0.22), 2.0)
		draw_line(Vector2(outer.end.x - t + 3, y), Vector2(outer.end.x - 3, y), Color(0, 0, 0, 0.22), 2.0)
		y += brick
	draw_rect(outer, wall.lightened(0.35), false, 3.0)
	var edge_a := 0.55 + 0.25 * sin(_t * 2.2)
	var edge_col: Color = glow.lerp(Color(1, 0.3, 0.25), danger)
	draw_rect(inner, Color(edge_col, 0.18 * edge_a), false, 10.0)
	draw_rect(inner, Color(edge_col, 0.75 * edge_a), false, 2.5)
	# Columnas de las esquinas con gema.
	for c in [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]:
		_draw_post(c, t, wall, edge_col)
	if _pulse > 0.0:
		draw_rect(inner, Color(1, 0.3, 0.3, _pulse * 0.8), false, 12.0 * _pulse + 2.0)
	for i in pillars.size():
		var c = pillars[i]
		var r := float(c.z) if c is Vector3 else GameRules.PILLAR_RADIUS
		var is_hot := i < hot.size() and bool(hot[i])
		_draw_pillar(Vector2(c.x, c.y), glow, r, is_hot)


func _draw_backdrop() -> void:
	if _props_for.size.x <= 0.0:
		return
	var glow: Color = theme_data.glow
	_back.draw_rect(_props_for.grow(2600.0), theme_data.bg)
	for k in 5:
		var a := float(k) * 1.7
		var c := _props_for.get_center() + Vector2(cos(a) * 1100.0, sin(a) * 700.0)
		_back.draw_circle(c, 480.0, Color(glow, 0.03))
		_back.draw_circle(c, 260.0, Color(glow, 0.035))
	for pr in _props:
		_draw_prop(pr)


func _draw_post(c: Vector2, t: float, wall: Color, gem: Color) -> void:
	var r := t * 0.95
	draw_circle(c + Vector2(5, 9), r * 1.05, Color(0, 0, 0, 0.35))
	draw_circle(c, r, wall.darkened(0.25))
	draw_circle(c + Vector2(-2, -3), r * 0.82, wall.lightened(0.12))
	draw_arc(c, r, 0, TAU, 28, wall.darkened(0.5), 3.0, true)
	var g := 0.6 + 0.4 * sin(_t * 3.0 + c.x * 0.01)
	for s in 4:
		draw_circle(c, r * (0.95 - s * 0.12), Color(gem, 0.06 * g))
	draw_circle(c, r * 0.38, gem.lerp(Color.WHITE, 0.2))
	draw_circle(c + Vector2(-r * 0.12, -r * 0.14), r * 0.14, Color(1, 1, 1, 0.8))


func _draw_pillar(p: Vector2, glow: Color, r: float = GameRules.PILLAR_RADIUS, is_hot: bool = false) -> void:
	var base: Color = theme_data.pillar
	if is_hot:
		# Los que queman: piedra al rojo con brillo que late.
		base = Color(0.55, 0.16, 0.08)
		glow = Color(1.0, 0.55, 0.15)
		var h := 0.6 + 0.4 * sin(_t * 5.0 + p.x * 0.02)
		for s in 3:
			draw_circle(p, r * (1.5 - s * 0.15), Color(1.0, 0.4, 0.1, 0.07 * h))
	# Sombra proyectada y base.
	draw_circle(p + Vector2(10, 16), r * 1.06, Color(0, 0, 0, 0.32))
	draw_circle(p + Vector2(0, 6), r * 1.02, base.darkened(0.45))
	# Tapa con degradé radial (piedra pulida).
	draw_circle(p, r, base.darkened(0.12))
	for s in 6:
		var k := float(s) / 6.0
		draw_circle(p + Vector2(-6, -8) * k, r * (0.92 - k * 0.55), base.lerp(Color.WHITE, 0.05 + k * 0.14))
	draw_arc(p, r, 0, TAU, 44, base.darkened(0.6), 4.0, true)
	# Runas que laten (los muros hechos de piezas chicas van sin runas).
	if r < 36.0:
		draw_circle(p, r * 0.3, Color(glow, 0.5 + 0.3 * sin(_t * 2.0 + p.x * 0.013)))
		return
	var g := 0.55 + 0.45 * sin(_t * 2.0 + p.x * 0.013 + p.y * 0.007)
	draw_arc(p, r * 0.66, 0, TAU, 40, Color(glow, 0.25 * g), 9.0, true)
	draw_arc(p, r * 0.66, 0, TAU, 40, Color(glow, 0.85 * g), 2.5, true)
	for k in 6:
		var a := TAU * k / 6.0 + p.x * 0.002
		var q := p + Vector2(cos(a), sin(a)) * r * 0.66
		draw_line(q - Vector2(cos(a), sin(a)) * 7.0, q + Vector2(cos(a), sin(a)) * 7.0, Color(glow, 0.9 * g), 3.0, true)
	draw_circle(p + Vector2(-r * 0.32, -r * 0.38), r * 0.12, Color(1, 1, 1, 0.35))


func _draw_prop(pr: Dictionary) -> void:
	var p: Vector2 = pr.p
	var r: float = pr.r
	var shade: float = pr.shade
	var wall: Color = theme_data.wall
	var glow: Color = theme_data.glow
	_back.draw_circle(p + Vector2(r * 0.25, r * 0.4), r, Color(0, 0, 0, 0.3))
	match int(pr.kind):
		0, 1:
			# Roca: polígono irregular con cara clara.
			var pts := PackedVector2Array()
			var rot: float = pr.rot
			for i in 7:
				var a := rot + TAU * i / 7.0
				var rr := r * (0.75 + 0.25 * sin(a * 3.0 + rot))
				pts.append(p + Vector2(cos(a), sin(a)) * rr)
			_back.draw_colored_polygon(pts, (wall * shade).darkened(0.25))
			var top := PackedVector2Array()
			for q in pts:
				top.append(p + (q - p) * 0.62 + Vector2(-r * 0.12, -r * 0.16))
			_back.draw_colored_polygon(top, (wall * shade).lightened(0.08))
		_:
			# Cristal del color del tema.
			var g := 0.65 + 0.35 * sin(_t * 1.5 + p.x)
			for s in 3:
				_back.draw_circle(p, r * (1.3 - s * 0.25), Color(glow, 0.05 * g))
			var h := r * 1.2
			var w := r * 0.45
			var rot2: float = pr.rot * 0.3 - 0.15
			var pts2 := PackedVector2Array([p + Vector2(0, -h).rotated(rot2), p + Vector2(w, 0).rotated(rot2), p + Vector2(0, h * 0.35).rotated(rot2), p + Vector2(-w, 0).rotated(rot2)])
			_back.draw_colored_polygon(pts2, glow.darkened(0.25))
			var half := PackedVector2Array([pts2[0], pts2[2], pts2[3]])
			_back.draw_colored_polygon(half, Color(glow.lightened(0.3), 0.9))
