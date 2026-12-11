extends Control
class_name AbilityButton
## Botón redondo de habilidad: tocar = disparo automático al rival; mantener y arrastrar = apuntar.
## Dibuja su icono, el nombre y el enfriamiento como un reloj que se va vaciando.

var slot: int = 0
var icon: String = "shot"
var tint: Color = Color(0.9, 0.5, 0.2)
var label_text: String = ""
var radius: float = 90.0
var cooldown_frac: float = 0.0
var cooldown_left: float = 0.0

var _touch: int = -1
var _press_t: float = 0.0
var _ready_flash: float = 0.0
var _was_cooling: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_resize()


func setup(p_slot: int, p_icon: String, p_tint: Color, p_label: String, p_radius: float) -> void:
	slot = p_slot
	icon = p_icon
	tint = p_tint
	label_text = p_label
	radius = p_radius
	_resize()
	queue_redraw()


func _resize() -> void:
	custom_minimum_size = Vector2.ONE * radius * 2.0
	size = custom_minimum_size
	pivot_offset = size * 0.5


func set_cooldown(left: float, total: float) -> void:
	var cooling := left > 0.01
	if _was_cooling and not cooling:
		_ready_flash = 1.0
		Sfx.play("ready", 0.35, 0.0)
	_was_cooling = cooling
	cooldown_left = left
	cooldown_frac = clampf(left / maxf(total, 0.01), 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -1:
			_touch = event.index
			_press_t = 1.0
			TouchInput.start_ability_aim(slot, event.position, event.index)
			accept_event()
		elif not event.pressed and event.index == _touch:
			_touch = -1
			if TouchInput.ability_slot_aiming == slot:
				TouchInput.fire_ability()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch:
		TouchInput.update_ability_aim(event.position)
		accept_event()


func _process(delta: float) -> void:
	var target := 0.9 if _touch != -1 else 1.0
	scale = scale.lerp(Vector2.ONE * target, clampf(delta * 18.0, 0.0, 1.0))
	_ready_flash = maxf(0.0, _ready_flash - delta * 2.5)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := radius
	var avail := cooldown_frac <= 0.0
	var body := tint if avail else tint.darkened(0.55)
	draw_circle(c + Vector2(0, 8), r, Color(0, 0, 0, 0.35))
	draw_circle(c, r, body.darkened(0.25))
	draw_circle(c - Vector2(0, r * 0.06), r * 0.9, body)
	draw_circle(c - Vector2(r * 0.25, r * 0.32), r * 0.42, Color(1, 1, 1, 0.12))
	draw_arc(c, r - 2.0, 0, TAU, 48, Color(1, 1, 1, 0.55 if avail else 0.2), 4.0, true)
	_draw_icon(c, r * 0.48, Color(1, 1, 1, 0.95 if avail else 0.45))
	if not avail:
		var pts := PackedVector2Array([c])
		var steps := 40
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * cooldown_frac * float(i) / steps
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 3.0))
		if pts.size() >= 3:
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.06, 0.55))
		var font := ThemeDB.fallback_font
		var txt := "%.1f" % cooldown_left if cooldown_left < 10.0 else str(int(cooldown_left))
		var fs := int(r * 0.42)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string_outline(font, c + Vector2(-w * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0, 0, 0.8))
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if _ready_flash > 0.0:
		draw_arc(c, r + 10.0 * (1.0 - _ready_flash), 0, TAU, 48, Color(1, 1, 1, _ready_flash), 6.0, true)
	if not label_text.is_empty():
		var font2 := ThemeDB.fallback_font
		var fs2 := 22
		var w2 := font2.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs2).x
		var pos := c + Vector2(-w2 * 0.5, r + 30.0)
		draw_string_outline(font2, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 6, Color(0, 0, 0, 0.7))
		draw_string(font2, pos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, 0.9))


func _draw_icon(c: Vector2, s: float, col: Color) -> void:
	match icon:
		"dash":
			for k in [-0.45, 0.25]:
				var o := c + Vector2(s * k, 0)
				draw_polyline(PackedVector2Array([o + Vector2(-s * 0.3, -s * 0.6), o + Vector2(s * 0.3, 0), o + Vector2(-s * 0.3, s * 0.6)]), col, s * 0.22, true)
		"fireball":
			draw_circle(c + Vector2(s * 0.15, s * 0.15), s * 0.5, col)
			for a in [-2.4, -1.9, -2.9]:
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * s * 0.4, c + d * s * 1.05, col, s * 0.2, true)
		"wave":
			for k in 3:
				var o := c + Vector2(-s * 0.55 + k * s * 0.45, 0)
				draw_arc(o, s * 0.6, -0.9, 0.9, 12, col, s * 0.16, true)
		"quake":
			draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.2), c + Vector2(-s * 0.45, -s * 0.3), c + Vector2(0, s * 0.3), c + Vector2(s * 0.45, -s * 0.3), c + Vector2(s, s * 0.2)]), col, s * 0.2, true)
			draw_arc(c + Vector2(0, s * 0.2), s * 1.1, PI * 1.15, PI * 1.85, 16, Color(col, 0.6), s * 0.1, true)
		"gust":
			for a in [-0.35, 0.0, 0.35]:
				var d := Vector2(cos(a), sin(a))
				draw_line(c - d * s * 0.7, c + d * s * 0.9, col, s * 0.16, true)
				draw_circle(c + d * s * 0.9, s * 0.16, col)
		_:
			draw_circle(c + Vector2(s * 0.3, 0), s * 0.42, col)
			for k in [-0.35, 0.0, 0.35]:
				draw_line(c + Vector2(-s * 0.9, s * k), c + Vector2(-s * 0.15, s * k * 0.6), Color(col, 0.7), s * 0.13, true)
