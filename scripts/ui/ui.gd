extends Node
## Autoload Ui: tema visual del juego, sonido de botones, transiciones y helpers
## para armar pantallas en código. Todo el arte es propio (StyleBoxFlat + Inter, OFL).

const FONT_TITLE := preload("res://assets/fonts/Inter-Black.otf")
const FONT_BODY := preload("res://assets/fonts/Inter-Bold.otf")

const INK := Color(0.07, 0.08, 0.16)
const TEXT := Color(0.97, 0.97, 1.0)
const TEXT_DIM := Color(0.72, 0.76, 0.9)
const PANEL := Color(0.11, 0.13, 0.24, 0.97)
const PANEL_EDGE := Color(0.34, 0.41, 0.72)
const BTN := Color(0.25, 0.31, 0.55)
const BTN_EDGE := Color(0.13, 0.16, 0.32)
const PRIMARY := Color(1.0, 0.66, 0.16)
const PRIMARY_EDGE := Color(0.78, 0.36, 0.05)
const DANGER := Color(0.9, 0.27, 0.3)
const DANGER_EDGE := Color(0.55, 0.12, 0.16)
const GOOD := Color(0.35, 0.85, 0.5)

var theme: Theme
var _fade: ColorRect
var _fade_layer: CanvasLayer
var _busy: bool = false


func _ready() -> void:
	# Los fundidos tienen que correr aunque el juego esté en pausa (salir desde la pausa).
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = build_theme()
	get_tree().root.theme = theme
	get_tree().node_added.connect(_on_node_added)
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 120
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(INK, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade)
	UserPrefs.apply()


## Cambia de escena con un fundido corto. Ignora pedidos mientras hay uno en curso.
func go(scene_path: String) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.16)
	await tw.finished
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, 0.22)
	await back.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


## Botón Atrás de Android (y Esc en PC) fuera del duelo: aprieta el "Volver" de la pantalla,
## cierra el diálogo abierto del menú o, en el menú principal, sale del juego.
## En el duelo lo maneja el menú de pausa.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _has_pause_menu():
		get_viewport().set_input_as_handled()
		go_back()


func _has_pause_menu() -> bool:
	var scene := get_tree().current_scene
	if scene == null or not scene.has_node("PauseMenu"):
		return false
	var pm := scene.get_node("PauseMenu")
	return not pm.has_method("is_enabled") or bool(pm.call("is_enabled"))


func go_back() -> void:
	var scene := get_tree().current_scene
	if scene == null or _busy or _has_pause_menu():
		return
	if scene.has_method("handle_back") and scene.call("handle_back"):
		return
	# El último en el árbol es el del diálogo de más arriba.
	var buttons := scene.find_children("*", "BaseButton", true, false)
	buttons.reverse()
	for b in buttons:
		if b.has_meta("back") and (b as BaseButton).is_visible_in_tree():
			(b as BaseButton).pressed.emit()
			return
	if scene.scene_file_path.ends_with("main_menu.tscn"):
		get_tree().quit()


func _on_node_added(node: Node) -> void:
	# Los Control colgados de un CanvasLayer no heredan el tema de la ventana: se lo damos.
	if node is Control and node.get_parent() is CanvasLayer and (node as Control).theme == null:
		(node as Control).theme = theme
	if node is BaseButton and not node.has_meta("silent"):
		var b: BaseButton = node
		if not b.pressed.is_connected(_click.bind(b)):
			b.pressed.connect(_click.bind(b))


func _click(b: BaseButton) -> void:
	Sfx.play("back" if b.has_meta("back") else "click", 0.7, 0.04)
	Sfx.buzz(12)


# --- Helpers para construir pantallas en código -------------------------------

func label(text: String, size: int = 30, color: Color = TEXT, title: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", FONT_TITLE)
		l.add_theme_constant_override("outline_size", maxi(6, size / 9))
		l.add_theme_color_override("font_outline_color", INK)
	return l


## variant: "" normal, "PrimaryButton", "DangerButton", "GhostButton".
## En la web con pantalla táctil el teclado del celular no se abre al tocar un
## LineEdit: el navegador solo lo deja abrir dentro del toque y Godot lo pide un
## instante después. Ahí usamos la caja de texto del navegador (prompt), que no
## depende del toque. En PC y en Android nativo no hace nada.
func touch_text_prompt(edit: LineEdit, title: String) -> void:
	if not OS.has_feature("web") or not DisplayServer.is_touchscreen_available():
		return
	edit.focus_mode = Control.FOCUS_NONE
	edit.gui_input.connect(func(e: InputEvent) -> void:
		var released := false
		var st := e as InputEventScreenTouch
		var mb := e as InputEventMouseButton
		if st and not st.pressed:
			released = true
		elif mb and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			released = true
		if not released:
			return
		edit.accept_event()
		var now := Time.get_ticks_msec()
		if now - int(edit.get_meta("_prompt_ms", 0)) < 600:
			return
		var js := "(function(){var r = window.prompt(%s, %s); return r === null ? '' : r;})()" % [
			JSON.stringify(title), JSON.stringify(edit.text)]
		var res = JavaScriptBridge.eval(js, true)
		edit.set_meta("_prompt_ms", Time.get_ticks_msec())
		if typeof(res) != TYPE_STRING:
			return
		var txt := String(res).strip_edges()
		if txt.is_empty():
			return
		if edit.max_length > 0:
			txt = txt.substr(0, edit.max_length)
		edit.text = txt
		edit.text_changed.emit(txt)
	)


func button(text: String, callback: Callable, variant: String = "", height: float = 92.0, font_size: int = 34) -> Button:
	var b := Button.new()
	b.text = text
	if not variant.is_empty():
		b.theme_type_variation = variant
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", font_size)
	if callback.is_valid():
		b.pressed.connect(callback)
	return b


func panel(min_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	return p


## Velo oscuro de pantalla completa que bloquea toques detrás de un diálogo.
func veil(alpha: float = 0.72) -> ColorRect:
	var v := ColorRect.new()
	v.color = Color(INK, alpha)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	return v


## Arma una pantalla de menú: fondo con pelotitas, velo, barra con Volver y título.
## Devuelve el contenedor vertical donde va el contenido.
func screen(host: Control, title: String, back: Callable, balls: int = 3) -> VBoxContainer:
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := MenuBackdrop.new()
	bg.ball_count = balls
	host.add_child(bg)
	var shade := veil(0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(shade)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 48
	root.offset_top = 32
	root.offset_right = -48
	root.offset_bottom = -32
	root.add_theme_constant_override("separation", 20)
	host.add_child(root)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	root.add_child(top)
	var b := button("‹ Volver", back, "GhostButton", 84, 32)
	b.custom_minimum_size.x = 220
	b.set_meta("back", true)
	top.add_child(b)
	var t := label(title, 64, TEXT, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(t)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(220, 0)
	top.add_child(spacer)
	return root


## Animación de aparición con rebote para diálogos y títulos.
func pop_in(c: CanvasItem, delay: float = 0.0) -> void:
	if c is Control:
		var ctl: Control = c
		ctl.pivot_offset = ctl.size * 0.5
	c.scale = Vector2(0.6, 0.6)
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.32).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.18).set_delay(delay)


# --- Tema ---------------------------------------------------------------------

func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT_BODY
	t.default_font_size = 30

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_y", "Label", 3)
	t.set_constant("shadow_offset_x", "Label", 0)

	_button_styles(t, "Button", BTN, BTN_EDGE, TEXT)
	t.set_type_variation("PrimaryButton", "Button")
	_button_styles(t, "PrimaryButton", PRIMARY, PRIMARY_EDGE, INK)
	t.set_type_variation("DangerButton", "Button")
	_button_styles(t, "DangerButton", DANGER, DANGER_EDGE, TEXT)
	t.set_type_variation("GhostButton", "Button")
	_button_styles(t, "GhostButton", Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.04), TEXT_DIM)
	t.set_type_variation("ChipButton", "Button")
	_button_styles(t, "ChipButton", Color(0.18, 0.22, 0.4), Color(0.1, 0.12, 0.25), TEXT, 18, 4)
	# Pestaña elegida (toggle): borde dorado para que se vea cuál está activa.
	var chip_on := (t.get_stylebox("pressed", "ChipButton") as StyleBoxFlat).duplicate() as StyleBoxFlat
	chip_on.bg_color = Color(0.26, 0.31, 0.56)
	chip_on.set_border_width_all(4)
	chip_on.border_color = PRIMARY
	t.set_stylebox("pressed", "ChipButton", chip_on)
	t.set_stylebox("hover_pressed", "ChipButton", chip_on)

	var p := _box(PANEL, 30)
	p.set_border_width_all(4)
	p.border_color = PANEL_EDGE
	p.shadow_color = Color(0, 0, 0, 0.45)
	p.shadow_size = 24
	p.shadow_offset = Vector2(0, 10)
	p.set_content_margin_all(34)
	t.set_stylebox("panel", "PanelContainer", p)
	t.set_stylebox("panel", "Panel", p)
	t.set_type_variation("CardPanel", "PanelContainer")
	var card := _box(Color(0.15, 0.18, 0.32, 0.92), 24)
	card.set_border_width_all(3)
	card.border_color = Color(0.28, 0.34, 0.6)
	card.set_content_margin_all(20)
	t.set_stylebox("panel", "CardPanel", card)

	var le := _box(Color(0.06, 0.07, 0.14), 18)
	le.set_border_width_all(3)
	le.border_color = PANEL_EDGE
	le.content_margin_left = 22
	le.content_margin_right = 22
	le.content_margin_top = 12
	le.content_margin_bottom = 12
	t.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate() as StyleBoxFlat
	lef.border_color = PRIMARY
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", Color(TEXT_DIM, 0.5))
	t.set_font_size("font_size", "LineEdit", 40)

	var bar_bg := _box(Color(0.05, 0.06, 0.12), 14)
	var bar_fill := _box(GOOD, 14)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", TEXT)
	t.set_font_size("font_size", "ProgressBar", 22)

	var slider := _box(Color(0.05, 0.06, 0.12), 10)
	slider.content_margin_top = 10
	slider.content_margin_bottom = 10
	t.set_stylebox("slider", "HSlider", slider)
	var area := _box(PRIMARY, 10)
	area.content_margin_top = 10
	area.content_margin_bottom = 10
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	var knob := _knob_texture(44, PRIMARY)
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob)

	var grab := _box(Color(1, 1, 1, 0.25), 10)
	grab.content_margin_left = 10
	grab.content_margin_right = 10
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	var track := _box(Color(0, 0, 0, 0.2), 10)
	track.content_margin_left = 10
	track.content_margin_right = 10
	t.set_stylebox("scroll", "VScrollBar", track)

	t.set_stylebox("separator", "HSeparator", _line(Color(1, 1, 1, 0.12)))
	t.set_constant("separation", "HSeparator", 18)
	t.set_constant("separation", "VBoxContainer", 16)
	t.set_constant("separation", "HBoxContainer", 16)
	return t


func _button_styles(t: Theme, type: String, color: Color, edge: Color, font: Color, radius: int = 26, depth: int = 8) -> void:
	var normal := _box(color, radius)
	normal.border_width_bottom = depth
	normal.border_color = edge
	normal.content_margin_left = 28
	normal.content_margin_right = 28
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10 + depth
	normal.shadow_color = Color(0, 0, 0, 0.3)
	normal.shadow_size = 8
	normal.shadow_offset = Vector2(0, 5)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.08)
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 10 + depth - 2
	pressed.content_margin_bottom = 12
	pressed.shadow_size = 2
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(color.darkened(0.45), 0.7)
	disabled.border_color = Color(edge.darkened(0.4), 0.7)
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, hover)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		t.set_color(c, type, font)
	t.set_color("font_disabled_color", type, Color(font, 0.4))


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s


func _line(color: Color) -> StyleBoxLine:
	var s := StyleBoxLine.new()
	s.color = color
	s.thickness = 3
	return s


func _knob_texture(size: int, color: Color) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(size * 0.5 - d, 0.0, 1.0)
			var col := color if d < size * 0.5 - 5.0 else Color.WHITE
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)
