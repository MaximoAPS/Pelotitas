extends Node2D
class_name ArenaDecor
## Dibuja paredes con relieve y pilares de piedra. La física vive en los StaticBody2D de la arena.

var rect: Rect2 = Rect2()
var pillars: Array[Vector2] = []
var danger: float = 0.0  # 0..1 cuánto se achicó la arena
var _pulse: float = 0.0


func set_layout(p_rect: Rect2, p_pillars: Array[Vector2], p_danger: float) -> void:
	rect = p_rect
	pillars = p_pillars
	danger = p_danger
	_pulse = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 1.5)
		queue_redraw()


func _draw() -> void:
	if rect.size.x <= 0.0:
		return
	var t := GameRules.WALL_THICKNESS
	var base := Color(0.30, 0.25, 0.42).lerp(Color(0.62, 0.18, 0.22), danger)
	var hi := base.lightened(0.35)
	var lo := base.darkened(0.45)
	# Sombra exterior para despegar la arena del fondo.
	draw_rect(rect.grow(10.0), Color(0, 0, 0, 0.35))
	var outer := rect
	var inner := rect.grow(-t)
	# Cuatro paredes: cara superior clara, borde interior oscuro.
	for r in [Rect2(outer.position, Vector2(outer.size.x, t)), Rect2(Vector2(outer.position.x, outer.end.y - t), Vector2(outer.size.x, t)),
			Rect2(outer.position, Vector2(t, outer.size.y)), Rect2(Vector2(outer.end.x - t, outer.position.y), Vector2(t, outer.size.y))]:
		draw_rect(r, base)
	draw_rect(outer, hi, false, 3.0)
	draw_rect(inner, lo, false, 4.0)
	# Remaches en las esquinas.
	for c in [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]:
		var cc: Vector2 = c + (rect.get_center() - c).normalized() * t * 0.7
		draw_circle(cc, t * 0.55, hi)
		draw_circle(cc, t * 0.35, base)
	if _pulse > 0.0:
		draw_rect(inner, Color(1, 0.3, 0.3, _pulse * 0.8), false, 10.0 * _pulse + 2.0)
	for p in pillars:
		_draw_pillar(p)


func _draw_pillar(p: Vector2) -> void:
	var r := GameRules.PILLAR_RADIUS
	draw_circle(p + Vector2(6, 12), r * 1.02, Color(0, 0, 0, 0.3))
	draw_circle(p, r, Color(0.36, 0.33, 0.45))
	draw_circle(p + Vector2(-4, -5), r * 0.86, Color(0.48, 0.45, 0.58))
	draw_circle(p + Vector2(-8, -10), r * 0.55, Color(0.58, 0.55, 0.68))
	draw_arc(p, r, 0, TAU, 40, Color(0.2, 0.18, 0.27), 4.0, true)
	# Anillo tallado y motas para que se lea como piedra pulida.
	draw_arc(p + Vector2(-3, -4), r * 0.62, 0, TAU, 32, Color(0.32, 0.29, 0.42, 0.8), 3.0, true)
	for k in 5:
		var a := float(k) * 2.4 + p.x * 0.01
		draw_circle(p + Vector2(cos(a), sin(a)) * r * (0.35 + 0.1 * (k % 2)), 2.5, Color(0.3, 0.27, 0.38, 0.8))
