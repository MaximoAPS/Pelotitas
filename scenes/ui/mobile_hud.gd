extends CanvasLayer
## HUD del duelo (móvil, apaisado):
## - Palanca flotante: tocá en cualquier lugar de la mitad izquierda y arrastrá.
## - 3 botones redondos a la derecha y la Embestida en su propio botón, entre el 2 y el 3:
##   tocar = tiro automático al rival; mantener y arrastrar = apuntar.
## - Arriba: tu vida (izquierda) y la del rival (derecha). Al centro, el reloj: siempre visible, más grande en los últimos 30 s.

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
var _dirty: bool = true
var _last_sec: int = -1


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
	for i in 4:
		var b := AbilityButton.new()
		b.name = "Ability%d" % (i + 1) if i < 3 else "Dash"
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
	# Botón 1 grande; el 2 a la izquierda, el 3 arriba y la Embestida en diagonal entre los dos.
	var centers := [main_c, main_c + Vector2(-265, 55), main_c + Vector2(-25, -265), main_c + Vector2(-215, -175)]
	var radii := [105.0, 74.0, 74.0, 62.0]
	for i in 4:
		_buttons[i].radius = radii[i]
		_buttons[i].setup(_buttons[i].slot, _buttons[i].icon, _buttons[i].tint, _buttons[i].label_text, radii[i])
		_buttons[i].position = centers[i] - Vector2.ONE * radii[i]
	_overlay.queue_redraw()


## Muestra solo los botones de slots con habilidad equipada.
func sync_ability_buttons(loadout) -> void:
	for i in 4:
		var ab = loadout.usable_abilities[i] if loadout != null else null
		_buttons[i].visible = ab != null
		if ab != null:
			var tint := GameRules.element_palette(int(ab.element))[0] if ab.ui_icon != "dash" else Color(0.55, 0.5, 0.75)
			_buttons[i].setup(i, ab.ui_icon, tint, ab.ability_name, _buttons[i].radius)


func update_cooldowns(loadout) -> void:
	if loadout == null:
		return
	for i in 4:
		var ab = loadout.usable_abilities[i]
		if ab != null:
			_buttons[i].set_cooldown(ab.get_cooldown_remaining(), ab.effective_cooldown())


func set_player_info(side: int, nick: String, element: int) -> void:
	_names[side] = nick
	_colors[side] = GameRules.element_palette(element)[0]
	_dirty = true


func update_health(current: int, maximum: int) -> void:
	_set_hp(0, current, maximum)


func update_rival_health(current: int, maximum: int) -> void:
	_set_hp(1, current, maximum)


func _set_hp(side: int, current: int, maximum: int) -> void:
	var f := clampf(float(current) / maxf(float(maximum), 1.0), 0.0, 1.0)
	if f < _hp[side]:
		_hit_flash[side] = 1.0
	_hp[side] = f
	var txt := "%d / %d" % [current, maximum]
	if txt != _hp_text[side]:
		_hp_text[side] = txt
		_dirty = true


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
	var banner_on := _banner_t > 0.0
	_banner_t = maxf(0.0, _banner_t - delta)
	# Solo se redibuja si algo se mueve: golpe, barra fantasma, cartel, palanca,
	# vida baja (late), reloj que cambia de segundo o últimos 10 s.
	var sec := int(ceil(_time_left))
	var busy: bool = banner_on or _stick_touch != -1 or _time_left <= 10.0 or sec != _last_sec
	for i in 2:
		busy = busy or _hit_flash[i] > 0.0 or _hp_ghost[i] != _hp[i] or _hp[i] <= 0.3
	if busy or _dirty:
		_last_sec = sec
		_dirty = false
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
			_dirty = true
			TouchInput.end_virtual_joystick()
	elif event is InputEventScreenDrag and event.index == _stick_touch:
		_stick_pos = event.position + _move_zone.position
		TouchInput.update_virtual_joystick(_stick_pos)


## La pausa suelta la palanca (el dedo que se levante bajo el velo no llega acá).
func release_touches() -> void:
	_stick_touch = -1
	_dirty = true


# ---------------------------------------------------------------- dibujo

const PORTRAIT_R := 50.0
const BAR_Y := 64.0

var _sb_cache := {}


func _sb(key: String, col: Color, radius: int, border: int = 0, border_col: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb: StyleBoxFlat = _sb_cache.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.anti_aliasing = true
		_sb_cache[key] = sb
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border)
	sb.border_color = border_col
	return sb


func _box(key: String, rect: Rect2, col: Color, radius: int, border: int = 0, border_col: Color = Color.TRANSPARENT) -> void:
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	_sb(key, col, mini(radius, int(minf(rect.size.x, rect.size.y) * 0.5)), border, border_col).draw(_overlay.get_canvas_item(), rect)


func _text(font: Font, pos: Vector2, txt: String, fs: int, col: Color, outline: int = 0, outline_col: Color = Color(0, 0, 0, 0.8)) -> void:
	if outline > 0:
		_overlay.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, outline_col)
	_overlay.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_overlay() -> void:
	var s := _screen()
	_draw_bar(0, false)
	_draw_bar(1, true)
	_draw_timer(s)
	_draw_stick(s)
	if _banner_t > 0.0 and not _banner.is_empty():
		_draw_banner(s)


func _draw_banner(s: Vector2) -> void:
	var font: Font = Ui.FONT_TITLE
	var k := _banner_t / _banner_max
	var pop := 1.0 + 0.45 * pow(maxf(0.0, k - 0.72) / 0.28, 2.0)
	var a := clampf(k * 3.0, 0.0, 1.0)
	var fs := 150 if _banner.length() <= 4 else 78
	var w := font.get_string_size(_banner, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var c := s * Vector2(0.5, 0.4)
	# Franja detrás del texto, que se abre de golpe.
	var open := clampf((1.0 - k) * 8.0, 0.0, 1.0) if k > 0.5 else 1.0
	var band_h := fs * 1.05
	var band_w := s.x * open
	_overlay.draw_rect(Rect2(c.x - band_w * 0.5, c.y - band_h * 0.5, band_w, band_h), Color(0.03, 0.02, 0.08, 0.55 * a))
	_overlay.draw_rect(Rect2(c.x - band_w * 0.5, c.y - band_h * 0.5, band_w, 4), Color(_banner_color, 0.7 * a))
	_overlay.draw_rect(Rect2(c.x - band_w * 0.5, c.y + band_h * 0.5 - 4, band_w, 4), Color(_banner_color, 0.7 * a))
	_overlay.draw_set_transform(c, 0.0, Vector2.ONE * pop)
	var base := Vector2(-w * 0.5, fs * 0.36)
	_text(font, base + Vector2(0, 8), _banner, fs, Color(0, 0, 0, 0.45 * a), 0)
	_text(font, base, _banner, fs, Color(_banner_color, a), 16, Color(0.06, 0.03, 0.12, a))
	_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_portrait(c: Vector2, col: Color, side: int, mirrored: bool) -> void:
	var o := _overlay
	var r := PORTRAIT_R
	var flash: float = _hit_flash[side]
	var shake := Vector2(sin(flash * 40.0), 0) * 6.0 * flash
	c += shake
	o.draw_circle(c + Vector2(0, 6), r + 7, Color(0, 0, 0, 0.35))
	o.draw_circle(c, r + 7, Color(0.06, 0.05, 0.12, 0.95))
	o.draw_arc(c, r + 5, 0, TAU, 64, col.lightened(0.35), 4.0, true)
	# Pelotita con degradé: capas concéntricas, más claras hacia la luz.
	for i in 8:
		var t := float(i) / 7.0
		var rr := r * (1.0 - t * 0.55)
		var off := Vector2(-0.22, -0.28) * r * t
		o.draw_circle(c + off, rr, col.darkened(0.35).lerp(col.lightened(0.3), t))
	o.draw_circle(c + Vector2(-0.3, -0.38) * r, r * 0.16, Color(1, 1, 1, 0.55))
	if flash > 0.0:
		o.draw_circle(c, r, Color(1, 1, 1, flash * 0.6))
	# Cara: mira hacia el centro de la pantalla.
	var look := Vector2(-1 if mirrored else 1, 0) * r * 0.08
	var hurt := float(_hp[side]) <= 0.3
	for ex: float in [-0.3, 0.3]:
		var ep := c + Vector2(ex * r, -0.05 * r) + look
		o.draw_circle(ep, r * 0.17, Color.WHITE)
		o.draw_circle(ep + look * 0.9, r * 0.09, Color(0.08, 0.06, 0.12))
		if hurt:
			var inner := signf(-ex)
			o.draw_line(ep + Vector2(-inner * r * 0.2, -r * 0.3), ep + Vector2(inner * r * 0.2, -r * 0.2), Color(0.08, 0.06, 0.12), 4.0, true)
	var mouth_y := c.y + r * 0.35
	if hurt:
		o.draw_arc(Vector2(c.x, mouth_y + r * 0.12) + look, r * 0.16, PI * 1.15, PI * 1.85, 12, Color(0.08, 0.06, 0.12), 4.0, true)
	else:
		o.draw_arc(Vector2(c.x, mouth_y - r * 0.08) + look, r * 0.16, PI * 0.15, PI * 0.85, 12, Color(0.08, 0.06, 0.12), 4.0, true)


func _draw_bar(side: int, mirrored: bool) -> void:
	var s := _screen()
	var col: Color = _colors[side]
	var hp: float = _hp[side]
	var pc := Vector2(40 + PORTRAIT_R + 8, BAR_Y + 14)
	if mirrored:
		pc.x = s.x - pc.x
	var bar_x := pc.x + PORTRAIT_R + 18 if not mirrored else pc.x - PORTRAIT_R - 18 - BAR_W
	var pos := Vector2(bar_x, BAR_Y)
	var outer := Rect2(pos - Vector2(6, 6), Vector2(BAR_W + 12, BAR_H + 12))
	_box("frame", outer, Color(0.05, 0.04, 0.11, 0.9), 14, 2, Color(1, 1, 1, 0.16))
	_box("back", Rect2(pos, Vector2(BAR_W, BAR_H)), Color(0.16, 0.13, 0.24), 10)
	var ghost_w := BAR_W * float(_hp_ghost[side])
	var fill_w := BAR_W * hp
	var gx := pos.x + (BAR_W - ghost_w if mirrored else 0.0)
	var fx := pos.x + (BAR_W - fill_w if mirrored else 0.0)
	_box("ghost", Rect2(Vector2(gx, pos.y), Vector2(ghost_w, BAR_H)), Color(1, 0.96, 0.86, 0.9), 10)
	var low := hp <= 0.3
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012) if low else 0.0
	var fill_col := col.lerp(Color(1, 0.2, 0.18), clampf(1.0 - hp * 3.0, 0.0, 0.85))
	fill_col = fill_col.lerp(Color.WHITE, maxf(float(_hit_flash[side]) * 0.7, pulse * 0.18))
	var fill := Rect2(Vector2(fx, pos.y), Vector2(fill_w, BAR_H))
	_box("fill", fill, fill_col.darkened(0.25), 10)
	_box("fill_hi", Rect2(fill.position, Vector2(fill_w, BAR_H * 0.62)), fill_col, 10)
	_box("gloss", Rect2(fill.position + Vector2(6, 4), Vector2(maxf(fill_w - 12, 0), BAR_H * 0.2)), Color(1, 1, 1, 0.32), 6)
	# Marcas cada 10 %: se lee de un vistazo cuánto falta.
	for i in range(1, 10):
		var x := pos.x + BAR_W * float(i) / 10.0
		_overlay.draw_line(Vector2(x, pos.y + 4), Vector2(x, pos.y + BAR_H - 4), Color(0, 0, 0, 0.22 if i != 5 else 0.38), 2.0)
	if low:
		_box("danger", outer, Color.TRANSPARENT, 14, 3, Color(1, 0.3, 0.25, 0.35 + 0.5 * pulse))
	_draw_portrait(pc, col, side, mirrored)
	# Nombre arriba de la barra y vida adentro.
	var name_txt: String = _names[side]
	var fb: Font = Ui.FONT_TITLE
	var fs := 28
	var name_w := fb.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var npos := Vector2(pos.x + (BAR_W - name_w - 4 if mirrored else 4.0), pos.y - 14)
	_text(fb, npos, name_txt, fs, Color.WHITE, 8, Color(0.04, 0.03, 0.1, 0.9))
	var hp_txt: String = _hp_text[side]
	var fh: Font = Ui.FONT_BODY
	var hfs := 22
	var hw := fh.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs).x
	var hpos := Vector2(pos.x + (BAR_W - hw - 14.0 if not mirrored else 14.0), pos.y + BAR_H * 0.5 + 8)
	_text(fh, hpos, hp_txt, hfs, Color.WHITE, 6, Color(0, 0, 0, 0.75))


func _draw_timer(s: Vector2) -> void:
	var font: Font = Ui.FONT_TITLE
	var t := maxf(_time_left, 0.0)
	var secs := int(ceil(t))
	var txt := "%d:%02d" % [secs / 60, secs % 60]
	var urgent := t <= 10.0
	var shown := t <= GameRules.TIMER_UI_THRESHOLD
	var c := Vector2(s.x * 0.5, BAR_Y + 18)
	# Placa central chica todo el partido; en los últimos 30 s crece y en los últimos 10 late en rojo.
	var plate := Rect2(c - Vector2(78, 34), Vector2(156, 68))
	_box("plate", plate, Color(0.05, 0.04, 0.11, 0.9), 18, 3, (Color(1, 0.3, 0.25) if urgent else Ui.PRIMARY) if shown else Color(1, 1, 1, 0.2))
	var fs := 40
	if shown:
		fs = 46 if not urgent else 46 + int(8.0 * absf(sin(t * PI)))
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var col := Color(1, 0.35, 0.3) if urgent else (Color.WHITE if shown else Color(1, 1, 1, 0.75))
	_text(font, Vector2(c.x - w * 0.5, c.y + fs * 0.36), txt, fs, col, 8, Color(0.04, 0.03, 0.1, 0.9))


func _draw_stick(s: Vector2) -> void:
	var o := _overlay
	var center := _stick_center
	var knob := _stick_pos
	var alpha := 0.95
	if _stick_touch == -1:
		center = Vector2(250, s.y - 250)
		knob = center
		alpha = 0.4
	var off := knob - center
	if off.length() > STICK_RADIUS:
		off = off.normalized() * STICK_RADIUS
	o.draw_circle(center, STICK_RADIUS + 16, Color(0.03, 0.02, 0.08, 0.32 * alpha))
	o.draw_arc(center, STICK_RADIUS + 12, 0, TAU, 72, Color(1, 1, 1, 0.5 * alpha), 4.0, true)
	o.draw_arc(center, STICK_RADIUS - 6, 0, TAU, 72, Color(1, 1, 1, 0.12 * alpha), 2.0, true)
	# Cuatro marcas de dirección.
	for i in 4:
		var d := Vector2.RIGHT.rotated(PI * 0.5 * i)
		var tip := center + d * (STICK_RADIUS - 18)
		o.draw_colored_polygon(PackedVector2Array([tip + d * 12, tip - d.orthogonal() * 10, tip + d.orthogonal() * 10]), Color(1, 1, 1, 0.35 * alpha))
	if off.length() > 4.0 and _stick_touch != -1:
		o.draw_arc(center, STICK_RADIUS + 12, off.angle() - 0.45, off.angle() + 0.45, 16, Color(Ui.PRIMARY, alpha * clampf(off.length() / STICK_RADIUS, 0.0, 1.0)), 8.0, true)
	var k := center + off
	o.draw_circle(k + Vector2(0, 8), 62, Color(0, 0, 0, 0.3 * alpha))
	o.draw_circle(k, 62, Color(0.72, 0.74, 0.88, 0.85 * alpha))
	o.draw_circle(k - Vector2(0, 4), 56, Color(0.95, 0.96, 1.0, 0.85 * alpha))
	o.draw_circle(k - Vector2(16, 18), 22, Color(1, 1, 1, 0.6 * alpha))
