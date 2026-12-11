extends Node2D
class_name Fx
## Efectos one-shot dibujados a mano (compatibles con GL Compatibility): chispas, anillos, números.
## Uso: Fx.burst(parent, pos, color), Fx.ring(...), Fx.number(...). Se liberan solos.

var _parts: Array = []  # {p, v, life, max, size, color}
var _rings: Array = []  # {r, max_r, life, max, color, width}
var _drag: float = 3.0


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
		fx._parts.append({"p": Vector2.ZERO, "v": Vector2(cos(a), sin(a)) * s, "life": l, "max": l, "size": size * randf_range(0.6, 1.3), "color": color.lerp(Color.WHITE, randf() * 0.35)})


static func ring(parent: Node, pos: Vector2, color: Color, max_r: float = 60.0, life: float = 0.35, width: float = 5.0) -> void:
	if parent == null:
		return
	var fx := _host(parent)
	fx.position = pos
	fx._rings.append({"r": 4.0, "max_r": max_r, "life": life, "max": life, "color": color, "width": width})


static func number(parent: Node, pos: Vector2, amount: int, color: Color = Color(1, 0.35, 0.3)) -> void:
	if parent == null:
		return
	var lbl := Label.new()
	lbl.text = "-%d" % amount
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 30 if amount < 20 else 40)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("outline_size", 8)
	lbl.position = pos + Vector2(-24 + randf_range(-10, 10), -60)
	parent.add_child(lbl)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 60.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8).set_delay(0.35)
	tw.chain().tween_callback(lbl.queue_free)


static func shake(node: Node, amount: float) -> void:
	if node == null or not node.is_inside_tree():
		return
	for cam in node.get_tree().get_nodes_in_group("arena_camera"):
		cam.add_trauma(amount)


func _process(delta: float) -> void:
	for part in _parts:
		part.life -= delta
		part.p += part.v * delta
		part.v *= maxf(0.0, 1.0 - _drag * delta)
	_parts = _parts.filter(func(q): return q.life > 0.0)
	for rg in _rings:
		rg.life -= delta
		var t: float = 1.0 - rg.life / rg.max
		rg.r = lerpf(4.0, rg.max_r, 1.0 - pow(1.0 - t, 3.0))
	_rings = _rings.filter(func(q): return q.life > 0.0)
	if _parts.is_empty() and _rings.is_empty():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for part in _parts:
		var k: float = part.life / part.max
		var c: Color = part.color
		c.a = k
		draw_circle(part.p, part.size * (0.4 + 0.6 * k), c)
	for rg in _rings:
		var k: float = rg.life / rg.max
		var c: Color = rg.color
		c.a = k
		draw_arc(Vector2.ZERO, rg.r, 0.0, TAU, 40, c, rg.width * k + 1.0, true)
