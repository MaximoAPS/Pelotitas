extends RefCounted
class_name SkillIcon
## Íconos vectoriales de las habilidades (botones del HUD y árbol de habilidades).


static func draw(ci: CanvasItem, icon: String, c: Vector2, s: float, col: Color) -> void:
	match icon:
		"dash":
			for k in [-0.45, 0.25]:
				var o := c + Vector2(s * k, 0)
				ci.draw_polyline(PackedVector2Array([o + Vector2(-s * 0.3, -s * 0.6), o + Vector2(s * 0.3, 0), o + Vector2(-s * 0.3, s * 0.6)]), col, s * 0.22, true)
		"fireball":
			ci.draw_circle(c + Vector2(s * 0.15, s * 0.15), s * 0.5, col)
			for a in [-2.4, -1.9, -2.9]:
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(c + d * s * 0.4, c + d * s * 1.05, col, s * 0.2, true)
		"wave":
			for k in 3:
				var o := c + Vector2(-s * 0.55 + k * s * 0.45, 0)
				ci.draw_arc(o, s * 0.6, -0.9, 0.9, 12, col, s * 0.16, true)
		"quake":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.2), c + Vector2(-s * 0.45, -s * 0.3), c + Vector2(0, s * 0.3), c + Vector2(s * 0.45, -s * 0.3), c + Vector2(s, s * 0.2)]), col, s * 0.2, true)
			ci.draw_arc(c + Vector2(0, s * 0.2), s * 1.1, PI * 1.15, PI * 1.85, 16, Color(col, 0.6), s * 0.1, true)
		"firewall":
			for k in [-1, 0, 1]:
				var o := c + Vector2(s * 0.62 * k, s * 0.25)
				ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-s * 0.26, 0), o + Vector2(0, -s * (0.85 if k == 0 else 0.62)), o + Vector2(s * 0.26, 0), o + Vector2(0, s * 0.22)]), col)
			ci.draw_line(c + Vector2(-s, s * 0.6), c + Vector2(s, s * 0.6), Color(col, 0.6), s * 0.12, true)
		"embers":
			for a in [-0.6, -0.3, 0.0, 0.3, 0.6]:
				var d := Vector2(cos(a), sin(a))
				ci.draw_circle(c - Vector2(s * 0.5, 0) + d * s * 1.2, s * 0.17, col)
			ci.draw_circle(c - Vector2(s * 0.5, 0), s * 0.26, Color(col, 0.7))
		"whirl":
			ci.draw_arc(c, s * 0.75, 0.0, TAU, 28, Color(col, 0.5), s * 0.09, true)
			ci.draw_circle(c, s * 0.24, Color(col, 0.6))
			ci.draw_circle(c + Vector2(s * 0.75, 0), s * 0.26, col)
			ci.draw_circle(c - Vector2(s * 0.75, 0), s * 0.26, col)
		"bubble":
			ci.draw_arc(c, s * 0.72, 0.0, TAU, 28, col, s * 0.14, true)
			ci.draw_arc(c + Vector2(-s * 0.18, -s * 0.18), s * 0.38, PI * 1.05, PI * 1.55, 8, col, s * 0.12, true)
		"rockwall":
			for k in [-1, 0, 1]:
				var o := c + Vector2(s * 0.62 * k, 0)
				ci.draw_colored_polygon(PackedVector2Array([o + Vector2(-s * 0.28, s * 0.5), o + Vector2(-s * 0.3, -s * 0.2), o + Vector2(0, -s * 0.5), o + Vector2(s * 0.3, -s * 0.25), o + Vector2(s * 0.26, s * 0.5)]), col)
		"boulder":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.8, s * 0.2), c + Vector2(-s * 0.55, -s * 0.55), c + Vector2(s * 0.1, -s * 0.8), c + Vector2(s * 0.75, -s * 0.35), c + Vector2(s * 0.8, s * 0.4), c + Vector2(s * 0.1, s * 0.8), c + Vector2(-s * 0.5, s * 0.65)]), col)
		"tornado":
			for k in 4:
				var w := s * (1.0 - k * 0.2)
				var y := -s * 0.7 + k * s * 0.42
				ci.draw_line(c + Vector2(-w * 0.8 + k * s * 0.08, y), c + Vector2(w * 0.8 + k * s * 0.08, y), col, s * 0.16, true)
		"gale":
			for r in [0.4, 0.7, 1.0]:
				ci.draw_arc(c, s * r, -0.7, 0.7, 10, Color(col, 1.1 - r * 0.5), s * 0.12, true)
				ci.draw_arc(c, s * r, PI - 0.7, PI + 0.7, 10, Color(col, 1.1 - r * 0.5), s * 0.12, true)
			ci.draw_circle(c, s * 0.18, col)
		"bounce":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.9, -s * 0.6), c + Vector2(-s * 0.2, s * 0.6), c + Vector2(s * 0.4, -s * 0.4), c + Vector2(s * 0.75, s * 0.1)]), Color(col, 0.6), s * 0.12, true)
			ci.draw_line(c + Vector2(-s, s * 0.78), c + Vector2(s * 0.2, s * 0.78), Color(col, 0.6), s * 0.1, true)
			ci.draw_circle(c + Vector2(s * 0.75, s * 0.1), s * 0.26, col)
		"current":
			for k in 3:
				var x := -s * 0.85 + k * s * 0.28
				ci.draw_circle(c + Vector2(x, 0), s * (0.08 + 0.03 * k), Color(col, 0.5))
			ci.draw_line(c + Vector2(-s * 0.05, 0), c + Vector2(s * 0.9, 0), col, s * 0.2, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.5, -s * 0.4), c + Vector2(s * 0.95, 0), c + Vector2(s * 0.5, s * 0.4)]), col, s * 0.18, true)
		"vortex":
			for k in 3:
				var r := s * (0.3 + k * 0.28)
				ci.draw_arc(c, r, k * 1.2, k * 1.2 + PI * 1.3, 14, Color(col, 1.0 - k * 0.22), s * 0.12, true)
			ci.draw_circle(c, s * 0.14, col)
		"puddle":
			var pts := PackedVector2Array()
			for k in 20:
				var a := TAU * k / 20.0
				pts.append(c + Vector2(cos(a) * s * 0.95, sin(a) * s * 0.5 + s * 0.2))
			ci.draw_colored_polygon(pts, Color(col, 0.55))
			ci.draw_circle(c + Vector2(-s * 0.2, -s * 0.55), s * 0.16, col)
			ci.draw_circle(c + Vector2(s * 0.3, -s * 0.75), s * 0.11, col)
		"mines":
			var path := [c + Vector2(-s * 0.85, s * 0.55), c + Vector2(-s * 0.25, -s * 0.35), c + Vector2(s * 0.3, s * 0.4), c + Vector2(s * 0.8, -s * 0.5)]
			for k in 3:
				ci.draw_line(path[k], path[k + 1], Color(col, 0.45), s * 0.08, true)
			for k in [1, 2, 3]:
				ci.draw_circle(path[k], s * 0.2, col)
				ci.draw_circle(path[k], s * 0.08, Color(1, 1, 1, 0.9))
		"passive":
			ci.draw_arc(c, s * 0.7, 0.0, TAU, 6, col, s * 0.16, true)
			ci.draw_circle(c, s * 0.25, col)
		"gust":
			for a in [-0.35, 0.0, 0.35]:
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(c - d * s * 0.7, c + d * s * 0.9, col, s * 0.16, true)
				ci.draw_circle(c + d * s * 0.9, s * 0.16, col)
		_:
			ci.draw_circle(c + Vector2(s * 0.3, 0), s * 0.42, col)
			for k in [-0.35, 0.0, 0.35]:
				ci.draw_line(c + Vector2(-s * 0.9, s * k), c + Vector2(-s * 0.15, s * k * 0.6), Color(col, 0.7), s * 0.13, true)
