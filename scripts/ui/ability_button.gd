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
	add_to_group("touch_owners")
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
	var frac := clampf(left / maxf(total, 0.01), 0.0, 1.0)
	if frac != cooldown_frac or left != cooldown_left:
		queue_redraw()
	cooldown_left = left
	cooldown_frac = frac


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


## La pausa cancela el apuntado sin disparar.
func release_touches() -> void:
	_touch = -1


func _process(delta: float) -> void:
	var target := 0.9 if _touch != -1 else 1.0
	scale = scale.lerp(Vector2.ONE * target, clampf(delta * 18.0, 0.0, 1.0))
	# Solo se redibuja mientras hay algo que animar (ahorra batería en el celular).
	if _ready_flash > 0.0:
		_ready_flash = maxf(0.0, _ready_flash - delta * 2.5)
		queue_redraw()


var _pill_sb: StyleBoxFlat


func _draw() -> void:
	var c := size * 0.5
	var r := radius
	var avail := cooldown_frac <= 0.0
	var body := tint if avail else tint.darkened(0.55)
	draw_circle(c + Vector2(0, 9), r + 4, Color(0, 0, 0, 0.38))
	# Bisel oscuro y anillo claro: botón físico.
	draw_circle(c, r + 4, Color(0.05, 0.04, 0.11, 0.92))
	draw_circle(c, r, body.darkened(0.35))
	for i in 6:
		var t := float(i) / 5.0
		draw_circle(c - Vector2(0, r * 0.08) * t, r * (0.94 - t * 0.12), body.darkened(0.2).lerp(body.lightened(0.12), t))
	draw_arc(c - Vector2(0, r * 0.06), r * 0.72, PI * 1.08, PI * 1.92, 32, Color(1, 1, 1, 0.22 if avail else 0.08), r * 0.16, true)
	draw_arc(c, r + 1.0, 0, TAU, 64, Color(1, 1, 1, 0.6 if avail else 0.18), 4.0, true)
	_draw_icon(c + Vector2(0, 3), r * 0.48, Color(0, 0, 0, 0.25 if avail else 0.1))
	_draw_icon(c, r * 0.48, Color(1, 1, 1, 0.97 if avail else 0.42))
	if not avail:
		var pts := PackedVector2Array([c])
		var steps := 40
		for i in steps + 1:
			var a := -PI * 0.5 + TAU * cooldown_frac * float(i) / steps
			pts.append(c + Vector2(cos(a), sin(a)) * (r - 2.0))
		if pts.size() >= 3:
			draw_colored_polygon(pts, Color(0.02, 0.02, 0.06, 0.55))
		var lead := -PI * 0.5 + TAU * cooldown_frac
		draw_line(c, c + Vector2(cos(lead), sin(lead)) * (r - 2.0), Color(1, 1, 1, 0.35), 2.0, true)
		var font: Font = Ui.FONT_TITLE
		var txt := "%.1f" % cooldown_left if cooldown_left < 10.0 else str(int(cooldown_left))
		var fs := int(r * 0.44)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string_outline(font, c + Vector2(-w * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0, 0, 0, 0.85))
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if _ready_flash > 0.0:
		draw_circle(c, r, Color(1, 1, 1, _ready_flash * 0.35))
		draw_arc(c, r + 4.0 + 16.0 * (1.0 - _ready_flash), 0, TAU, 48, Color(tint.lightened(0.5), _ready_flash), 6.0, true)
	if not label_text.is_empty():
		var shown := tr(label_text)
		var font2: Font = Ui.FONT_BODY
		var fs2 := 21
		var w2 := font2.get_string_size(shown, HORIZONTAL_ALIGNMENT_CENTER, -1, fs2).x
		var pill := Rect2(c + Vector2(-w2 * 0.5 - 12, r + 10.0), Vector2(w2 + 24, 32))
		if _pill_sb == null:
			_pill_sb = StyleBoxFlat.new()
			_pill_sb.bg_color = Color(0.04, 0.03, 0.1, 0.72)
			_pill_sb.set_corner_radius_all(16)
			_pill_sb.anti_aliasing = true
		draw_style_box(_pill_sb, pill)
		draw_string(font2, pill.position + Vector2(12, 23), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(1, 1, 1, 0.92))


func _draw_icon(c: Vector2, s: float, col: Color) -> void:
	SkillIcon.draw(self, icon, c, s, col)
