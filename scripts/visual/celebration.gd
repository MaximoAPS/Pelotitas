extends Control
class_name Celebration
## Festejo de victoria dibujado a mano: rayos de luz que giran detrás del panel
## y papelitos que caen por toda la pantalla. No toma toques.

const COLORS := [Color(1.0, 0.66, 0.16), Color(0.35, 0.85, 0.5), Color(0.3, 0.6, 1.0), Color(0.95, 0.35, 0.45), Color(1, 1, 1)]

var rays: bool = true
var confetti: bool = true
var _t: float = 0.0
var _bits: Array = []  # {p, v, rot, spin, w, h, color, sway}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS


func burst_confetti(amount: int = 90) -> void:
	var s := get_viewport_rect().size
	for i in amount:
		# Salen desde los costados de abajo hacia arriba y caen.
		var left := i % 2 == 0
		var p := Vector2(-20.0 if left else s.x + 20.0, s.y * randf_range(0.55, 0.9))
		var v := Vector2(randf_range(350, 900) * (1.0 if left else -1.0), -randf_range(700, 1300))
		_bits.append({"p": p, "v": v, "rot": randf() * TAU, "spin": randf_range(-9.0, 9.0), "w": randf_range(10, 18), "h": randf_range(6, 10), "color": COLORS[randi() % COLORS.size()], "sway": randf() * TAU})


func _process(delta: float) -> void:
	_t += delta
	var s := get_viewport_rect().size
	for b in _bits:
		b.v.y += 1400.0 * delta
		b.v *= maxf(0.0, 1.0 - 1.6 * delta)
		b.v.y = minf(b.v.y, 260.0)
		b.p += b.v * delta + Vector2(sin(_t * 3.0 + b.sway) * 40.0 * delta, 0)
		b.rot += b.spin * delta
	_bits = _bits.filter(func(b): return b.p.y < s.y + 40.0)
	queue_redraw()


func _draw() -> void:
	var s := get_viewport_rect().size
	if rays:
		var c := s * Vector2(0.5, 0.46)
		var n := 14
		var reach := s.length()
		var a_in := clampf(_t * 2.0, 0.0, 1.0)
		for i in n:
			var a := _t * 0.25 + TAU * float(i) / n
			var w := 0.09
			var pts := PackedVector2Array([c, c + Vector2.RIGHT.rotated(a - w) * reach, c + Vector2.RIGHT.rotated(a + w) * reach])
			draw_colored_polygon(pts, Color(1.0, 0.8, 0.35, 0.045 * a_in))
		draw_circle(c, 260.0, Color(1.0, 0.75, 0.3, 0.06 * a_in))
	for b in _bits:
		var flip := absf(sin(b.rot * 1.3))
		var xf := Transform2D(b.rot, b.p)
		var hw: float = b.w * 0.5
		var hh: float = b.h * 0.5 * (0.25 + 0.75 * flip)
		var col: Color = b.color.darkened(0.25 * (1.0 - flip))
		draw_colored_polygon(xf * PackedVector2Array([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)]), col)
