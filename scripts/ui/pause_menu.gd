extends CanvasLayer
class_name PauseMenu
## Botón de pausa del duelo y su menú (GDD §12).
## - Contra la IA (offline): pausa de verdad, con Reanudar, Reiniciar y Salir.
## - En red: no hay pausa; el menú pregunta si querés abandonar (cuenta como derrota).
## También lo abre la tecla Esc y el botón Atrás de Android.

signal forfeit_requested

var _button: Button
var _veil: ColorRect
var _open: bool = false
var _enabled: bool = true


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_button = Button.new()
	_button.name = "PauseButton"
	_button.text = "II"
	_button.theme_type_variation = "GhostButton"
	_button.add_theme_font_size_override("font_size", 28)
	_button.custom_minimum_size = Vector2(80, 58)
	_button.pressed.connect(open)
	add_child(_button)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	# Debajo de la placa del reloj, que ocupa el centro de arriba.
	_button.position = Vector2(s.x * 0.5 - 40, 128)
	_button.size = Vector2(80, 58)


## Se desactiva al terminar el duelo para no tapar la pantalla de resultados.
func set_enabled(on: bool) -> void:
	_enabled = on
	_button.visible = on
	if not on:
		close()


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		toggle()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		toggle()


func toggle() -> void:
	if _open:
		close()
	else:
		open()


func open() -> void:
	if _open or not _enabled:
		return
	_open = true
	_release_touches()
	var offline := Net.is_offline()
	if offline:
		get_tree().paused = true
		Sfx.music_pause(true)
	_veil = Ui.veil(0.7)
	_veil.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.add_child(center)
	var p := Ui.panel(Vector2(760, 0))
	center.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	p.add_child(box)
	var title := Ui.label("Pausa" if offline else "¿Abandonar el duelo?", 58, Ui.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	if offline:
		box.add_child(Ui.button("Reanudar", close, "PrimaryButton", 104, 40))
		box.add_child(Ui.button("Reiniciar", _restart, "", 92, 34))
		var exit_text := "Volver al torneo" if int(Game.match_config.get("campaign_index", -1)) >= 0 else "Salir al menú"
		box.add_child(Ui.button(exit_text, _exit, "GhostButton", 92, 34))
	else:
		var msg := Ui.label("En duelos en red no hay pausa. Si abandonás, cuenta como derrota y gana tu rival.", 30, Ui.TEXT_DIM)
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(msg)
		box.add_child(Ui.button("Seguir jugando", close, "PrimaryButton", 104, 40))
		box.add_child(Ui.button("Abandonar", _forfeit, "DangerButton", 92, 34))
	Ui.pop_in(p)


## El velo tapa el HUD: un dedo que se levante con la pausa abierta no llegaría a la palanca
## ni a los botones, y la pelotita seguiría andando al reanudar. Se sueltan todos los toques.
func _release_touches() -> void:
	TouchInput.end_virtual_joystick()
	TouchInput.cancel_ability_aim()
	get_tree().call_group("touch_owners", "release_touches")


func is_enabled() -> bool:
	return _enabled


func close() -> void:
	if not _open:
		return
	_open = false
	if _veil and is_instance_valid(_veil):
		_veil.queue_free()
	_veil = null
	get_tree().paused = false
	Sfx.music_pause(false)


## Reiniciar y Salir dejan el juego en pausa durante el fundido (la arena lo despausa al salir),
## así el duelo no puede terminar después de que el jugador eligió irse.
func _leave() -> void:
	_enabled = false
	_button.visible = false
	Sfx.music_pause(false)


func _restart() -> void:
	_leave()
	var mode = ModeRegistry.create_mode("duelo_por_vida")
	if mode == null:
		mode = DueloPorVida.new()
	Game.start_duel(mode)
	Ui.go("res://scenes/duel/arena_duelo.tscn")


func _exit() -> void:
	var camp := int(Game.match_config.get("campaign_index", -1)) >= 0
	_leave()
	Game.change_state(Game.GameState.MAIN_MENU)
	Ui.go("res://scenes/menus/campaign_screen.tscn" if camp else "res://scenes/menus/main_menu.tscn")


func _forfeit() -> void:
	close()
	forfeit_requested.emit()
