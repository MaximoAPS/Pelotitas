extends CanvasLayer
## HUD del duelo (móvil, apaisado):
## - Palanca flotante: tocá en cualquier lugar de la mitad izquierda y arrastrá.
## - 3 botones redondos a la derecha: tocar = tiro automático al rival; mantener y arrastrar = apuntar.
## - Arriba: tu vida (izquierda) y la del rival (derecha). El reloj aparece en los últimos 30 s.

const BAR_W := 560.0
const BAR_H := 34.0
const STICK_RADIUS := 120.0

var _overlay: Control
var _move_zone: Control
var _buttons: Array[AbilityButton] = []
var _hp := [1.0, 1.0]
var _hp_ghost := [1.0, 1.0]
var _hp_text := ["", ""]
var _names := ["", ""]
var _colors := [Color(0.9, 0.4, 0.2), Color(0.3, 0.6, 1.0)]
var _hit_flash := [0.0, 0.0]
var _time_left: float = GameRules.MATCH_DURATION
var _banner: String = ""
var _banner_t: float = 0.0
var _banner_max: float = 1.0
var _banner_color: Color = Color.WHITE
var _stick_touch: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("touch_owners")
	_move_zone = Control.new()
	_move_zone.name = "MoveZone"
	_move_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_move_zone.gui_input.connect(_on_move_input)
	add_child(_move_zone)
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	for i in 3:
		var b := AbilityButton.new()
		b.name = "Ability%d" % (i + 1)
		b.visible = false
		add_child(b)
		_buttons.append(b)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func _layout() -> void:
	var s := _screen()
	_overlay.position = Vector2.ZERO
	_overlay.size = s
	_move_zone.position = Vector2(0, 110)
	_move_zone.size = Vector2(s.x * 0.45, s.y - 110)
	var main_c := Vector2(s.x - 210, s.y - 200)
	var centers := [main_c, main_c + Vector2(-265, 55), main_c + Vector2(-25, -265)]
	var radii := [105.0, 74.0, 74.0]
	for i in 3:
		_buttons[i].radius = radii[i]
		_buttons[i].setup(_buttons[i].slot, _buttons[i].icon, _buttons[i].tint, _buttons[i].label_text, radii[i])
		_buttons[i].position = centers[i] - Vector2.ONE * radii[i]
	_overlay.queue_redraw()


## Muestra solo los botones de slots con habilidad equipada.
func sync_ability_buttons(loadout) -> void:
	for i in 3:
		var ab = loadout.usable_abilities[i] if loadout != null else null
		_buttons[i].visible = ab != null
		if ab != null:
			var tint := GameRules.element_palette(int(ab.element))[0] if ab.ui_icon != "dash" else Color(0.55, 0.5, 0.75)
			_buttons[i].setup(i, ab.ui_icon, tint, ab.ability_name, _buttons[i].radius)


func update_cooldowns(loadout) -> void:
	if loadout == null:
		return
	for i in 3:
		var ab = loadout.usable_abilities[i]
		if ab != null:
			_buttons[i].set_cooldown(ab.get_cooldown_remaining(), ab.effective_cooldown())


func set_player_info(side: int, nick: String, element: int) -> void:
	_names[side] = nick
	_colors[side] = GameRules.element_palette(element)[0]
	_overlay.queue_redraw()


func update_health(current: int, maximum: int) -> void:
	_set_hp(0, current, maximum)


func update_rival_health(current: int, maximum: int) -> void:
	_set_hp(1, current, maximum)


func _set_hp(side: int, current: int, maximum: int) -> void:
	var f := clampf(float(current) / maxf(float(maximum), 1.0), 0.0, 1.0)
	if f < _hp[side]:
		_hit_flash[side] = 1.0
	_hp[side] = f
	_hp_text[side] = "%d / %d" % [current, maximum]


func set_timer(left: float) -> void:
	_time_left = left


func show_banner(text: String, duration: float = 1.0, color: Color = Color.WHITE) -> void:
	_banner = text
	_banner_t = duration
	_banner_max = duration
	_banner_color = color


func _process(delta: float) -> void:
	for i in 2:
		_hp_ghost[i] = move_toward(_hp_ghost[i], _hp[i], delta * (0.25 if _hp_ghost[i] - _hp[i] < 0.3 else 0.6))
		if _hp_ghost[i] < _hp[i]:
			_hp_ghost[i] = _hp[i]
		_hit_flash[i] = maxf(0.0, _hit_flash[i] - delta * 3.0)
	_banner_t = maxf(0.0, _banner_t - delta)
	_overlay.queue_redraw()


func _on_move_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _stick_touch == -1:
			_stick_touch = event.index
			_stick_center = event.position + _move_zone.position
			_stick_pos = _stick_center
			TouchInput.start_virtual_joystick(_stick_center, event.index)
		elif not event.pressed and event.index == _stick_touch:
			_stick_touch = -1
			TouchInput.end_virtual_joystick()
	elif event is InputEventScreenDrag and event.index == _stick_touch:
		_stick_pos = event.position + _move_zone.position
		TouchInput.update_virtual_joystick(_stick_pos)


## La pausa suelta la palanca (el dedo que se levante bajo el velo no llega acá).
func release_touches() -> void:
	_stick_touch = -1


# ---------------------------------------------------------------- dibujo

func _draw_overlay() -> void:
	var s := _screen()
	var font := ThemeDB.fallback_font
	_draw_bar(0, Vector2(40, 34), false, font)
	_draw_bar(1, Vector2(s.x - 40 - BAR_W, 34), true, font)
	_draw_timer(s, font)
	_draw_stick(s)
	if _banner_t > 0.0 and not _banner.is_empty():
		var k := _banner_t / _banner_max
		var pop := 1.0 + 0.35 * pow(maxf(0.0, k - 0.75) / 0.25, 2.0)
		var fs := 120 if _banner.length() <= 4 else 72
		var w := font.get_string_size(_banner, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_overlay.draw_set_transform(s * Vector2(0.5, 0.4), 0.0, Vector2.ONE * pop)
		var a := clampf(k * 3.0, 0.0, 1.0)
		_overlay.draw_string_outline(font, Vector2(-w * 0.5, fs * 0.35), _banner, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Color(0.05, 0.03, 0.1, a))
		_overlay.draw_string(font, Vector2(-w * 0.5, fs * 0.35), _banner, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(_banner_color, a))
		_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bar(side: int, pos: Vector2, mirrored: bool, font: Font) -> void:
	var o := _overlay
	var col: Color = _colors[side]
	var frame := Rect2(pos - Vector2(6, 6), Vector2(BAR_W + 12, BAR_H + 12))
	o.draw_rect(frame, Color(0.05, 0.04, 0.1, 0.75))
	o.draw_rect(Rect2(pos, Vector2(BAR_W, BAR_H)), Color(0.18, 0.15, 0.25))
	var ghost_w := BAR_W * float(_hp_ghost[side])
	var fill_w := BAR_W * float(_hp[side])
	var gx := pos.x + (BAR_W - ghost_w if mirrored else 0.0)
	var fx := pos.x + (BAR_W - fill_w if mirrored else 0.0)
	o.draw_rect(Rect2(Vector2(gx, pos.y), Vector2(ghost_w, BAR_H)), Color(1, 0.95, 0.85, 0.85))
	var fill_col := col.lerp(Color(1, 0.25, 0.2), clampf(1.0 - float(_hp[side]) * 3.0, 0.0, 0.8))
	o.draw_rect(Rect2(Vector2(fx, pos.y), Vector2(fill_w, BAR_H)), fill_col.lerp(Color.WHITE, float(_hit_flash[side]) * 0.6))
	o.draw_rect(Rect2(Vector2(fx, pos.y), Vector2(fill_w, BAR_H * 0.35)), Color(1, 1, 1, 0.18))
	o.draw_rect(Rect2(pos, Vector2(BAR_W, BAR_H)), Color(1, 1, 1, 0.35), false, 2.0)
	var name_txt: String = _names[side]
	var fs := 26
	var name_w := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var npos := Vector2(pos.x + (BAR_W - name_w if mirrored else 0.0), pos.y + BAR_H + 34)
	o.draw_circle(npos + Vector2(-16 if not mirrored else name_w + 16, -9), 9, col)
	o.draw_string_outline(font, npos, name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
	o.draw_string(font, npos, name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	var hp_txt: String = _hp_text[side]
	var hfs := 22
	var hw := font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs).x
	var hpos := Vector2(pos.x + (8.0 if not mirrored else BAR_W - hw - 8.0), pos.y + BAR_H * 0.5 + 8)
	o.draw_string_outline(font, hpos, hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, 5, Color(0, 0, 0, 0.8))
	o.draw_string(font, hpos, hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, Color.WHITE)


func _draw_timer(s: Vector2, font: Font) -> void:
	if _time_left > GameRules.TIMER_UI_THRESHOLD:
		return
	var secs := int(ceil(_time_left))
	var txt := "0:%02d" % secs
	var urgent := _time_left <= 10.0
	var fs := 64 if not urgent else 64 + int(10.0 * absf(sin(_time_left * PI)))
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(s.x * 0.5 - w * 0.5, 165)
	var col := Color(1, 0.3, 0.25) if urgent else Color.WHITE
	_overlay.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(0.05, 0.03, 0.1, 0.9))
	_overlay.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_stick(s: Vector2) -> void:
	var o := _overlay
	var center := _stick_center
	var knob := _stick_pos
	var alpha := 0.9
	if _stick_touch == -1:
		center = Vector2(250, s.y - 250)
		knob = center
		alpha = 0.35
	var off := knob - center
	if off.length() > STICK_RADIUS:
		off = off.normalized() * STICK_RADIUS
	o.draw_circle(center, STICK_RADIUS + 14, Color(0, 0, 0, 0.18 * alpha))
	o.draw_arc(center, STICK_RADIUS + 10, 0, TAU, 64, Color(1, 1, 1, 0.45 * alpha), 5.0, true)
	o.draw_circle(center + off + Vector2(0, 6), 62, Color(0, 0, 0, 0.25 * alpha))
	o.draw_circle(center + off, 62, Color(0.95, 0.95, 1.0, 0.75 * alpha))
	o.draw_circle(center + off - Vector2(14, 16), 26, Color(1, 1, 1, 0.5 * alpha))
