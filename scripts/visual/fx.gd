extends Node2D
class_name Fx
## Efectos one-shot dibujados a mano (compatibles con GL Compatibility): chispas, anillos,
## destellos, polvo, astillas y números de daño. Se liberan solos.
## Uso: Fx.burst(parent, pos, color), Fx.ring(...), Fx.number(...), Fx.impact(...), etc.
## hitstop/slowmo solo actúan fuera de línea (en red el tiempo tiene que ser igual en los dos equipos).

var _parts: Array = []   # {p, v, life, max, size, color, streak}
var _rings: Array = []   # {r, max_r, life, max, color, width}
var _flashes: Array = [] # {r, life, max, color}
var _puffs: Array = []   # {p, v, r, life, max, color}
var _shards: Array = []  # {p, v, rot, spin, size, life, max, color}
var _drag: float = 3.0

static var _warps: Dictionary = {}  # id -> escala
static var _warp_id: int = 0
static var _warp_gen: int = 0


static func _host(parent: Node) -> Fx:
	var fx := Fx.new()
	fx.z_index = 30
	parent.add_child(fx)
	return fx


static func burst(parent: Node, pos: Vector2, color: Color, amount: int = 14, speed: float = 260.0, size: float = 5.0, life: float = 0.45) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	for i in amount:
		var a := randf() * TAU
		var s := speed * randf_range(0.35, 1.0)
		var l := life * randf_range(0.6, 1.0)
		# La mitad son chispas alargadas: se lee como impacto y no como confeti.
		fx._parts.append({"p": Vector2.ZERO, "v": Vector2(cos(a), sin(a)) * s, "life": l, "max": l, "size": size * randf_range(0.6, 1.3), "color": color.lerp(Color.WHITE, randf() * 0.35), "streak": i % 2 == 0})


## Chispas en abanico hacia `dir` (golpe direccional, choque contra pared o pelotita).
static func sparks(parent: Node, pos: Vector2, dir: Vector2, color: Color, amount: int = 10, speed: float = 520.0, spread: float = 0.9) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	var base := dir.angle() if dir.length_squared() > 0.001 else randf() * TAU
	for i in amount:
		var a := base + randf_range(-spread, spread)
		var s := speed * randf_range(0.45, 1.0)
		var l := randf_range(0.18, 0.32)
		fx._parts.append({"p": Vector2.ZERO, "v": Vector2(cos(a), sin(a)) * s, "life": l, "max": l, "size": randf_range(2.5, 4.5), "color": color.lerp(Color.WHITE, 0.5 + randf() * 0.5), "streak": true})


static func ring(parent: Node, pos: Vector2, color: Color, max_r: float = 60.0, life: float = 0.35, width: float = 5.0) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	fx._rings.append({"r": 4.0, "max_r": max_r, "life": life, "max": life, "color": color, "width": width})


## Destello redondo breve en el punto del golpe.
static func flash(parent: Node, pos: Vector2, color: Color, radius: float = 46.0, life: float = 0.12) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	fx._flashes.append({"r": radius, "life": life, "max": life, "color": color})


## Nubecitas de polvo que salen de una superficie (pared, piso).
static func dust(parent: Node, pos: Vector2, normal: Vector2, color: Color, amount: int = 6) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	fx.z_index = 4
	var base := normal.angle() if normal.length_squared() > 0.001 else -PI * 0.5
	for i in amount:
		var a := base + randf_range(-1.1, 1.1)
		var l := randf_range(0.35, 0.6)
		fx._puffs.append({"p": Vector2.ZERO, "v": Vector2(cos(a), sin(a)) * randf_range(40.0, 130.0), "r": randf_range(9.0, 16.0), "life": l, "max": l, "color": color})


## Astillas triangulares que giran: para cuando una pelotita revienta.
static func shards(parent: Node, pos: Vector2, color: Color, amount: int = 14, speed: float = 460.0) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	for i in amount:
		var a := randf() * TAU
		var l := randf_range(0.6, 1.0)
		fx._shards.append({"p": Vector2.ZERO, "v": Vector2(cos(a), sin(a)) * speed * randf_range(0.4, 1.0), "rot": randf() * TAU, "spin": randf_range(-14.0, 14.0), "size": randf_range(8.0, 16.0), "life": l, "max": l, "color": color.lerp(Color.WHITE, randf() * 0.3)})


## Golpe completo: destello + chispas + anillo. `strength` 0..1.
static func impact(parent: Node, pos: Vector2, dir: Vector2, color: Color, strength: float = 0.5) -> void:
	flash(parent, pos, Color(1, 1, 1, 0.9), 26.0 + 30.0 * strength, 0.1 + 0.05 * strength)
	sparks(parent, pos, dir, color, 6 + int(10.0 * strength), 380.0 + 300.0 * strength)
	ring(parent, pos, color.lerp(Color.WHITE, 0.4), 34.0 + 40.0 * strength, 0.25, 3.0 + 4.0 * strength)


static func number(parent: Node, pos: Vector2, amount: int, color: Color = Color(1, 0.35, 0.3)) -> void:
	if parent == null:
		return
	var big := amount >= 15
	var lbl := Label.new()
	lbl.text = "-%d" % amount
	lbl.z_index = 40
	lbl.add_theme_font_override("font", Ui.FONT_TITLE)
	lbl.add_theme_font_size_override("font_size", 52 if big else 38)
	lbl.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.15))
	lbl.add_theme_color_override("font_outline_color", Color(0.07, 0.03, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 12 if big else 10)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	lbl.add_theme_constant_override("shadow_offset_y", 5)
	parent.add_child(lbl)
	lbl.size = lbl.get_minimum_size()
	lbl.pivot_offset = lbl.size * 0.5
	var drift := randf_range(-30.0, 30.0)
	lbl.position = pos + Vector2(-lbl.size.x * 0.5 + drift * 0.3, -70.0 - lbl.size.y * 0.5)
	lbl.rotation = deg_to_rad(randf_range(-8.0, 8.0))
	lbl.scale = Vector2.ONE * (1.9 if big else 1.6)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "position", lbl.position + Vector2(drift, -70.0), 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.tween_callback(lbl.queue_free)


static func shake(node: Node, amount: float) -> void:
	if node == null or not node.is_inside_tree():
		return
	for cam in node.get_tree().get_nodes_in_group("arena_camera"):
		cam.add_trauma(amount)


## Congela un instante el juego para que el golpe "pese". Solo fuera de línea.
static func hitstop(node: Node, seconds: float = 0.06) -> void:
	_time_warp(node, 0.05, seconds)


## Cámara lenta breve (fin de la pelea). Solo fuera de línea.
static func slowmo(node: Node, scale: float = 0.3, seconds: float = 0.6) -> void:
	_time_warp(node, scale, seconds)


static func _time_warp(node: Node, scale: float, seconds: float) -> void:
	if node == null or not node.is_inside_tree() or Net.is_networked():
		return
	# Cada efecto activo guarda su escala; manda el más lento de los que siguen vivos.
	_warp_id += 1
	var id := _warp_id
	_warps[id] = scale
	_apply_warps()
	var t := node.get_tree().create_timer(seconds, true, false, true)
	t.timeout.connect(_time_restore.bind(id, _warp_gen))


static func _apply_warps() -> void:
	var s := 1.0
	for k in _warps:
		s = minf(s, float(_warps[k]))
	Engine.time_scale = s


static func _time_restore(id: int, gen: int) -> void:
	if gen != _warp_gen:
		return
	_warps.erase(id)
	_apply_warps()


## Por si la escena se cierra en medio de una cámara lenta.
static func reset_time() -> void:
	_warp_gen += 1
	_warps.clear()
	Engine.time_scale = 1.0


## Fogonazo de pantalla completa (por ejemplo cuando revienta una pelotita).
static func screen_flash(node: Node, color: Color = Color(1, 1, 1, 0.6), life: float = 0.25) -> void:
	if node == null or not node.is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.layer = 40
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	node.add_child(layer)
	var tw := rect.create_tween()
	tw.tween_property(rect, "color:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(layer.queue_free)


func _process(delta: float) -> void:
	for part in _parts:
		part.life -= delta
		part.p += part.v * delta
		part.v *= maxf(0.0, 1.0 - _drag * delta)
	if not _parts.is_empty():
		_parts = _parts.filter(func(q): return q.life > 0.0)
	for rg in _rings:
		rg.life -= delta
		var t: float = 1.0 - rg.life / rg.max
		rg.r = lerpf(4.0, rg.max_r, 1.0 - pow(1.0 - t, 3.0))
	if not _rings.is_empty():
		_rings = _rings.filter(func(q): return q.life > 0.0)
	for f in _flashes:
		f.life -= delta
	if not _flashes.is_empty():
		_flashes = _flashes.filter(func(q): return q.life > 0.0)
	for pf in _puffs:
		pf.life -= delta
		pf.p += pf.v * delta
		pf.v *= maxf(0.0, 1.0 - 4.0 * delta)
	if not _puffs.is_empty():
		_puffs = _puffs.filter(func(q): return q.life > 0.0)
	for sh in _shards:
		sh.life -= delta
		sh.p += sh.v * delta
		sh.v *= maxf(0.0, 1.0 - 2.2 * delta)
		sh.rot += sh.spin * delta
	if not _shards.is_empty():
		_shards = _shards.filter(func(q): return q.life > 0.0)
	if _parts.is_empty() and _rings.is_empty() and _flashes.is_empty() and _puffs.is_empty() and _shards.is_empty():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for pf in _puffs:
		var k: float = pf.life / pf.max
		var c: Color = pf.color
		c.a = 0.45 * k
		draw_circle(pf.p, pf.r * (1.6 - 0.6 * k), c)
	for f in _flashes:
		var k: float = f.life / f.max
		var c: Color = f.color
		c.a *= k
		draw_circle(Vector2.ZERO, f.r * (1.25 - 0.25 * k), Color(c, c.a * 0.35))
		draw_circle(Vector2.ZERO, f.r * (0.8 - 0.2 * k), c)
	for part in _parts:
		var k: float = part.life / part.max
		var c: Color = part.color
		c.a = k
		var sz: float = part.size * (0.4 + 0.6 * k)
		var v: Vector2 = part.v
		if part.streak and v.length_squared() > 400.0:
			var tail: Vector2 = part.p - v * 0.045
			draw_line(tail, part.p, c, sz, true)
			draw_line(part.p - v * 0.015, part.p, Color(1, 1, 1, k), maxf(sz * 0.5, 1.0), true)
		else:
			if sz > 4.0:
				draw_circle(part.p, sz * 1.8, Color(c, c.a * 0.25))
			draw_circle(part.p, sz, c)
	for sh in _shards:
		var k: float = sh.life / sh.max
		var c: Color = sh.color
		c.a = minf(1.0, k * 1.6)
		var s: float = sh.size
		var pts := PackedVector2Array([Vector2(s, 0), Vector2(-s * 0.6, s * 0.55), Vector2(-s * 0.4, -s * 0.6)])
		var xf := Transform2D(sh.rot, sh.p)
		draw_colored_polygon(xf * pts, c)
	for rg in _rings:
		var k: float = rg.life / rg.max
		var c: Color = rg.color
		c.a = k
		draw_arc(Vector2.ZERO, rg.r, 0.0, TAU, 40, c, rg.width * k + 1.0, true)
