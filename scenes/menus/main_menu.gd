extends Control
## Menú principal: título animado, pelotitas rebotando de fondo, tu pelotita activa,
## y accesos a jugar, duelo online con amigos, colección y ajustes. Todo armado en código.

var label_lan_status: Label
var waiting_for_players: bool = false

var _menu: VBoxContainer
var _overlay: Control
var _host_code_label: Label
var _host_hint_label: Label
var _host_waiting_label: Label
var _btn_start_duel: Button
var _join_code_label: Label
var _code_buffer: String = ""
var _name_edit: LineEdit
var _portrait: BallPortrait


func _ready() -> void:
	Game.change_state(Game.GameState.MAIN_MENU)
	Net.peer_connected.connect(_on_peer_connected)
	Net.connection_succeeded.connect(_on_connection_succeeded)
	Net.connection_failed.connect(_on_connection_failed)
	Net.room_created.connect(_on_room_created)
	Net.peer_disconnected.connect(_on_peer_left_lobby)
	_build()
	Sfx.music("menu")
	if not UserPrefs.named:
		_show_name_prompt(true)


# --- Construcción -------------------------------------------------------------

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackdrop.new())

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(Ui.INK, 0.35)
	add_child(shade)

	# Título y subtítulo (izquierda arriba).
	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	title_box.position = Vector2(70, 70)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_theme_constant_override("separation", 0)
	add_child(title_box)
	title_box.add_child(TitleLogo.new())
	var sub := Ui.label("Duelos elementales de bolsillo", 40, Ui.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(sub)

	# Tarjeta de tu pelotita (izquierda abajo).
	add_child(_build_profile_card())

	# Botones (derecha).
	var col := MarginContainer.new()
	col.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	col.offset_left = -640
	col.offset_right = -80
	col.offset_top = 70
	col.offset_bottom = -60
	add_child(col)
	_menu = VBoxContainer.new()
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 18)
	col.add_child(_menu)
	_menu.add_child(Ui.button("JUGAR", _on_play_pressed, "PrimaryButton", 150, 64))
	_menu.add_child(Ui.button("Duelo con amigos (online)", _on_friends_pressed, "", 104, 36))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_menu.add_child(row)
	var b_pel := Ui.button("Pelotitas", _on_pelotitas_pressed, "", 96, 32)
	b_pel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b_pel)
	var b_hab := Ui.button("Habilidades", _on_habilidades_pressed, "", 96, 32)
	b_hab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b_hab)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 18)
	_menu.add_child(row2)
	var b_set := Ui.button("Ajustes", _show_settings, "GhostButton", 84, 30)
	b_set.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(b_set)
	if not OS.has_feature("web") and not OS.has_feature("ios"):
		var b_exit := Ui.button("Salir", _on_exit_pressed, "GhostButton", 84, 30)
		b_exit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b_exit.set_meta("back", true)
		row2.add_child(b_exit)
	label_lan_status = Ui.label("", 26, Ui.TEXT_DIM)
	label_lan_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_lan_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu.add_child(label_lan_status)
	for i in _menu.get_child_count():
		Ui.pop_in(_menu.get_child(i), 0.05 * i)

	var ver := Ui.label("v%s" % ProjectSettings.get_setting("application/config/version", "1.0"), 22, Color(Ui.TEXT_DIM, 0.6))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_left = -30
	ver.offset_right = -30
	ver.offset_top = -20
	ver.offset_bottom = -20
	add_child(ver)


func _build_profile_card() -> Control:
	var data: Dictionary = Progression.selected_pelotita()
	var el := Progression.selected_element()
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_left = 70
	card.offset_right = 770
	card.offset_top = -60
	card.offset_bottom = -60
	card.custom_minimum_size = Vector2(700, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	card.add_child(row)
	_portrait = BallPortrait.new().setup(el, 70.0)
	row.add_child(_portrait)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)
	var name_row := HBoxContainer.new()
	info.add_child(name_row)
	var name_label := Ui.label(UserPrefs.nickname, 44, Ui.TEXT, true)
	name_label.name = "NameLabel"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_row.add_child(name_label)
	var edit := Ui.button("Cambiar", _show_name_prompt.bind(false), "ChipButton", 58, 24)
	name_row.add_child(edit)
	var level: int = int(data.get("level", 1))
	var sub := Ui.label(tr("%s · Nivel %d · %s") % [Progression.display_name_of(data), level, GameRules.element_label(el)], 30, GameRules.element_palette(el)[1])
	info.add_child(sub)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 30)
	bar.show_percentage = false
	var need := Progression.xp_required_for_level(level + 1)
	bar.max_value = maxi(1, need)
	bar.value = int(data.get("experience", 0))
	info.add_child(bar)
	var xp := Ui.label("%d / %d XP" % [int(bar.value), need], 22, Ui.TEXT_DIM)
	if level >= GameRules.LEVEL_CAP_TIER_1:
		xp.text = "Nivel máximo"
		bar.value = bar.max_value
	info.add_child(xp)
	Ui.pop_in(card, 0.2)
	return card


# --- Overlays -----------------------------------------------------------------

func _open_overlay(content: Control, closable: bool = true) -> void:
	_close_overlay()
	_overlay = Ui.veil()
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	center.add_child(content)
	Ui.pop_in(content)
	if closable:
		_overlay.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventScreenTouch and e.pressed:
				_close_overlay())


## Atrás de Android: primero cierra el diálogo abierto (el de bienvenida no se cierra).
func handle_back() -> bool:
	if _overlay and is_instance_valid(_overlay):
		var backs := _overlay.find_children("*", "BaseButton", true, false).filter(func(b: Node) -> bool: return b.has_meta("back"))
		if not backs.is_empty():
			(backs[-1] as BaseButton).pressed.emit()
		elif UserPrefs.named:
			_close_overlay()
		return true
	return false


func _close_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null


func _dialog(title: String, width: float = 900.0) -> Array:
	var p := Ui.panel(Vector2(width, 0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	p.add_child(box)
	var t := Ui.label(title, 54, Ui.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	return [p, box]


func _show_name_prompt(first_time: bool) -> void:
	var d := _dialog("¡Hola!" if first_time else "Tu nombre")
	var box: VBoxContainer = d[1]
	var msg := Ui.label("¿Cómo te llamamos en la arena?", 32, Ui.TEXT_DIM)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(msg)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 14
	_name_edit.text = UserPrefs.nickname if UserPrefs.named else ""
	_name_edit.placeholder_text = UserPrefs.nickname
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.custom_minimum_size = Vector2(0, 90)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _save_name())
	box.add_child(_name_edit)
	Ui.touch_text_prompt(_name_edit, "¿Cómo te llamamos en la arena?")
	box.add_child(Ui.button("¡Listo!", _save_name, "PrimaryButton", 100, 40))
	_open_overlay(d[0], not first_time)


func _save_name() -> void:
	var raw := _name_edit.text if _name_edit and not _name_edit.text.strip_edges().is_empty() else UserPrefs.nickname
	UserPrefs.set_nickname(raw)
	var nl := find_child("NameLabel", true, false) as Label
	if nl:
		nl.text = UserPrefs.nickname
	_close_overlay()


func _show_settings() -> void:
	var d := _dialog("Ajustes", 980)
	var box: VBoxContainer = d[1]
	box.add_child(_slider_row("Efectos", UserPrefs.sfx_volume, func(v: float) -> void:
		UserPrefs.sfx_volume = v
		UserPrefs.apply()
		Sfx.play("click", 0.8, 0.0)))
	box.add_child(_slider_row("Música", UserPrefs.music_volume, func(v: float) -> void:
		UserPrefs.music_volume = v
		UserPrefs.apply()))
	box.add_child(_toggle_row("Temblor de cámara", UserPrefs.screen_shake, func(on: bool) -> void:
		UserPrefs.screen_shake = on))
	box.add_child(_toggle_row("Vibración", UserPrefs.vibration, func(on: bool) -> void:
		UserPrefs.vibration = on
		Sfx.buzz(40)))
	box.add_child(_language_row())
	var close := Ui.button("Listo", _close_overlay, "PrimaryButton", 96, 36)
	box.add_child(close)
	_open_overlay(d[0])
	_overlay.tree_exiting.connect(UserPrefs.save_prefs)


func _slider_row(text: String, value: float, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	var l := Ui.label(text, 34)
	l.custom_minimum_size = Vector2(330, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(0, 64)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(on_change)
	row.add_child(s)
	return row


func _toggle_row(text: String, on: bool, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	var l := Ui.label(text, 34)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := Ui.button("Sí" if on else "No", Callable(), "PrimaryButton" if on else "", 72, 30)
	b.custom_minimum_size.x = 170
	b.toggle_mode = true
	b.button_pressed = on
	b.toggled.connect(func(v: bool) -> void:
		b.text = "Sí" if v else "No"
		b.theme_type_variation = "PrimaryButton" if v else ""
		on_change.call(v))
	row.add_child(b)
	return row


## Idioma: Español / English. Al cambiar se rearma el menú en el idioma nuevo.
func _language_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Ui.label("Idioma", 34)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var current := UserPrefs.effective_language()
	for opt in [["es", "Español"], ["en", "English"]]:
		var code: String = opt[0]
		var b := Ui.button(opt[1], func() -> void:
			if UserPrefs.effective_language() == code:
				return
			UserPrefs.set_language(code)
			Ui.go("res://scenes/menus/main_menu.tscn"),
			"PrimaryButton" if code == current else "", 72, 30)
		# Los nombres de idioma se muestran siempre en su propio idioma.
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size.x = 190
		row.add_child(b)
	return row


# --- Jugar --------------------------------------------------------------------

func _on_play_pressed() -> void:
	Ui.go("res://scenes/menus/campaign_screen.tscn")


## Duelo local contra la IA.
func _start_test_duel() -> void:
	var mode = ModeRegistry.create_mode("duelo_por_vida")
	if mode == null:
		mode = DueloPorVida.new()
	Game.start_duel(mode)
	Ui.go("res://scenes/duel/arena_duelo.tscn")


func _on_local_test_pressed() -> void:
	_start_test_duel()


func _on_pelotitas_pressed() -> void:
	CollectionScreen.start_tab = 0
	Ui.go("res://scenes/menus/collection_screen.tscn")


func _on_habilidades_pressed() -> void:
	CollectionScreen.start_tab = 1
	Ui.go("res://scenes/menus/collection_screen.tscn")


func _on_exit_pressed() -> void:
	get_tree().quit()


# --- Duelo online con amigos -------------------------------------------------

func _on_friends_pressed() -> void:
	var d := _dialog("Duelo con amigos", 900)
	var box: VBoxContainer = d[1]
	var text := "Uno crea una sala y le pasa el código al otro. Hace falta internet en los dos."
	if not Net.online_available():
		text = "Esta versión no trae el juego online. Probá la versión web."
	var msg := Ui.label(text, 30, Ui.TEXT_DIM)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(msg)
	if Net.online_available():
		box.add_child(Ui.button("Crear sala", _on_host_game_pressed, "PrimaryButton", 100, 38))
		box.add_child(Ui.button("Unirme con un código", _on_join_game_pressed, "", 100, 38))
	var back := Ui.button("Volver", _close_overlay, "GhostButton", 80, 30)
	back.set_meta("back", true)
	box.add_child(back)
	_open_overlay(d[0])


func _on_host_game_pressed() -> void:
	var error = Net.create_room()
	if error != OK:
		_close_overlay()
		label_lan_status.text = Net.last_error_text
		return
	var d := _dialog("Sala nueva", 900)
	var box: VBoxContainer = d[1]
	_host_hint_label = Ui.label("Creando la sala...", 30, Ui.TEXT_DIM)
	_host_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_host_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_host_hint_label)
	_host_code_label = Ui.label("· · · · ·", 96, Ui.PRIMARY, true)
	_host_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_host_code_label)
	_host_waiting_label = Ui.label("", 32)
	_host_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_host_waiting_label)
	_btn_start_duel = Ui.button("¡A pelear!", _on_start_duel_pressed, "PrimaryButton", 100, 40)
	_btn_start_duel.disabled = true
	box.add_child(_btn_start_duel)
	var cancel := Ui.button("Cancelar", _on_host_cancel, "GhostButton", 80, 30)
	cancel.set_meta("back", true)
	box.add_child(cancel)
	waiting_for_players = true
	label_lan_status.text = ""
	_open_overlay(d[0], false)


func _on_room_created(code: String) -> void:
	if _host_code_label and is_instance_valid(_host_code_label):
		_host_code_label.text = code
	if _host_hint_label and is_instance_valid(_host_hint_label):
		_host_hint_label.text = "Pasale este código a tu amigo:"
	if _host_waiting_label and is_instance_valid(_host_waiting_label):
		_host_waiting_label.text = "Esperando a tu rival..."


func _on_host_cancel() -> void:
	waiting_for_players = false
	Net.disconnect_peer()
	label_lan_status.text = ""
	_close_overlay()


func _on_join_game_pressed() -> void:
	_code_buffer = ""
	var d := _dialog("Unirse", 1000)
	var box: VBoxContainer = d[1]
	var hint := Ui.label("Escribí el código que te pasó tu amigo:", 30, Ui.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	_join_code_label = Ui.label("", 80, Ui.PRIMARY, true)
	_join_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_code_label.custom_minimum_size = Vector2(0, 100)
	box.add_child(_join_code_label)
	_refresh_join_code_label()
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	box.add_child(grid)
	for k in keys:
		grid.add_child(_key(k, _append_join_code.bind(k), 84))
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var cancel := _key("Cancelar", _on_join_cancel_pressed, 90, "GhostButton")
	cancel.set_meta("back", true)
	actions.add_child(cancel)
	actions.add_child(_key("Borrar", _backspace_join_code, 90))
	actions.add_child(_key("Unirse", _on_join_dialog_confirmed, 90, "PrimaryButton"))
	_open_overlay(d[0], false)


func _key(text: String, callback: Callable, h: float, variant: String = "ChipButton") -> Button:
	var b := Ui.button(text, callback, variant, h, 34)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _on_join_cancel_pressed() -> void:
	_close_overlay()


func _append_join_code(digit: String) -> void:
	if _code_buffer.length() >= GameRules.ROOM_CODE_LEN:
		return
	_code_buffer += digit
	_refresh_join_code_label()


func _backspace_join_code() -> void:
	if _code_buffer.is_empty():
		return
	_code_buffer = _code_buffer.substr(0, _code_buffer.length() - 1)
	_refresh_join_code_label()


func _refresh_join_code_label() -> void:
	if _join_code_label == null or not is_instance_valid(_join_code_label):
		return
	var shown := _code_buffer
	while shown.length() < GameRules.ROOM_CODE_LEN:
		shown += "_"
	_join_code_label.text = " ".join(shown.split(""))


func _on_join_dialog_confirmed() -> void:
	if not Net.is_valid_code(_code_buffer):
		_join_code_label.text = tr("Faltan números")
		return
	var error = Net.join_room(_code_buffer)
	if error != OK:
		label_lan_status.text = Net.last_error_text
		return
	label_lan_status.text = tr("Buscando la sala %s...") % _code_buffer
	_close_overlay()


func _on_start_duel_pressed() -> void:
	waiting_for_players = false
	_close_overlay()
	Game.rpc_load_arena.rpc()


func _on_peer_connected(_peer_id: int) -> void:
	if waiting_for_players and Net.is_server:
		var connected_count = Net.connected_peers.size() - 1
		if _host_waiting_label and is_instance_valid(_host_waiting_label):
			_host_waiting_label.text = "¡Tu rival llegó!" if connected_count >= 1 else "Esperando a tu rival..."
		if _btn_start_duel and is_instance_valid(_btn_start_duel):
			_btn_start_duel.disabled = connected_count < 1
		if connected_count >= 1:
			Sfx.play("ready", 0.8, 0.0)


func _on_peer_left_lobby(_peer_id: int) -> void:
	if not (waiting_for_players and Net.is_server):
		return
	# La sala era de dos y ya se cerró en el servidor: hay que abrir otra.
	waiting_for_players = false
	Net.disconnect_peer()
	_close_overlay()
	label_lan_status.text = "Tu rival se fue. Creá otra sala."


func _on_connection_succeeded() -> void:
	_close_overlay()
	label_lan_status.text = "Conectado. Esperá a que tu amigo empiece el duelo."


func _on_connection_failed() -> void:
	if waiting_for_players:
		waiting_for_players = false
		_close_overlay()
	if Net.last_error_text.is_empty():
		label_lan_status.text = "No se pudo conectar. Probá de nuevo."
	else:
		label_lan_status.text = Net.last_error_text
