extends Node2D
class_name AmbientFx
## Partículas de ambiente sobre la arena, según el tema: brasas que suben (fuego), burbujas
## (agua), polvo que flota (tierra) o hilos de viento (aire). Tenues, para dar vida sin distraer.

const COUNT := 34
var rect: Rect2 = Rect2()
var kind: String = "wisps"
var color: Color = Color.WHITE
var _parts: Array = []  # {p, v, life, max, size, phase}


func setup(p_rect: Rect2, p_kind: String, p_color: Color) -> void:
	rect = p_rect
	kind = p_kind
	color = p_color
	_parts.clear()
	for i in COUNT:
		_parts.append(_spawn(true))


func set_rect(p_rect: Rect2) -> void:
	rect = p_rect


func _spawn(anywhere: bool) -> Dictionary:
	var life := randf_range(3.0, 7.0)
	var p := Vector2(randf_range(rect.position.x, rect.end.x), randf_range(rect.position.y, rect.end.y))
	var v := Vector2.ZERO
	match kind:
		"embers":
			v = Vector2(randf_range(-12, 12), randf_range(-60, -25))
		"bubbles":
			v = Vector2(randf_range(-6, 6), randf_range(-35, -15))
		"dust":
			v = Vector2(randf_range(-14, 14), randf_range(-10, 10))
		_:
			v = Vector2(randf_range(70, 140), randf_range(-12, 12))
			if not anywhere:
				p.x = rect.position.x
	return {"p": p, "v": v, "life": life * (randf() if anywhere else 1.0), "max": life, "size": randf_range(2.0, 5.0), "phase": randf() * TAU}


func _process(delta: float) -> void:
	if rect.size.x <= 0.0:
		return
	for i in _parts.size():
		var q: Dictionary = _parts[i]
		q.life -= delta
		q.phase += delta
		q.p += (q.v + Vector2(sin(q.phase * 1.3) * 10.0, 0.0)) * delta
		if q.life <= 0.0 or not rect.grow(20.0).has_point(q.p):
			_parts[i] = _spawn(false)
	queue_redraw()


func _draw() -> void:
	for q in _parts:
		var k: float = clampf(q.life / q.max, 0.0, 1.0)
		var fade: float = sin(k * PI)
		var s: float = q.size
		match kind:
			"embers":
				draw_circle(q.p, s * 2.2, Color(color, 0.08 * fade))
				draw_circle(q.p, s * 0.7, Color(color.lightened(0.4), 0.75 * fade))
			"bubbles":
				draw_arc(q.p, s * 1.6, 0, TAU, 14, Color(color, 0.45 * fade), 1.5, true)
				draw_circle(q.p + Vector2(-s * 0.5, -s * 0.5), s * 0.4, Color(1, 1, 1, 0.5 * fade))
			"dust":
				draw_circle(q.p, s * 0.8, Color(color.lightened(0.2), 0.35 * fade))
			_:
				var v: Vector2 = q.v
				draw_line(q.p, q.p - v.normalized() * s * 9.0, Color(color, 0.35 * fade), 2.0, true)
