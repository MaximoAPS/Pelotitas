extends CanvasLayer
## Pantalla de resultados: título grande, tu pelotita festejando (o mareada),
## XP ganada con la barra que se llena y aviso de subida de nivel. Revancha o menú.

var _root: Control
var _bar: ProgressBar
var _xp_label: Label
var _level_label: Label
var _extra: Label
var _shown := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	for c in get_children():
		c.queue_free()
	hide()


## xp: resultado de Progression.award_xp_for_match más "before_level",
## "before_xp" y "points" ({elemento: cantidad} ganados al subir de nivel).
func show_results(winner_id: int, local_player_id: int = 1, xp: Dictionary = {}) -> void:
	if _shown:
		return
	_shown = true
	var won := winner_id == local_player_id
	var tie := winner_id == -1
	var el := Progression.selected_element()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var veil := Ui.veil(0.0)
	_root.add_child(veil)
	veil.create_tween().tween_property(veil, "color:a", 0.7, 0.35)
	if won:
		var rays := Celebration.new()
		rays.confetti = false
		_root.add_child(rays)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := Ui.panel(Vector2(980, 0))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title_text := "¡EMPATE!" if tie else ("¡GANASTE!" if won else "PERDISTE")
	var title_color := Ui.TEXT if tie else (Ui.PRIMARY if won else Color(0.75, 0.8, 1.0))
	var title := Ui.label(title_text, 120, title_color, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub_text := _subtitle(won, tie)
	var ci := int(xp.get("campaign_index", -1))
	if won and ci >= 0 and Campaign.is_cup_final(ci) and int(xp.get("bonus", 0)) > 0:
		sub_text = "¡Ganaste el torneo! Se abre el segundo torneo." if Campaign.cup_of(ci) == 1 else "¡Ganaste el segundo torneo! Los rivales ahora suben con vos."
	var sub := Ui.label(sub_text, 34, Ui.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var ball := BallPortrait.new().setup(el, 64.0, "win" if won else ("" if tie else "dizzy"))
	ball.bob = won
	ball.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ball)

	if not xp.is_empty():
		var xp_box := VBoxContainer.new()
		xp_box.add_theme_constant_override("separation", 6)
		box.add_child(xp_box)
		var head := HBoxContainer.new()
		xp_box.add_child(head)
		_level_label = Ui.label(tr("Nivel %d") % int(xp.get("before_level", 1)), 34)
		_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(_level_label)
		_xp_label = Ui.label("+0 XP", 34, Ui.GOOD)
		head.add_child(_xp_label)
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.custom_minimum_size = Vector2(0, 36)
		xp_box.add_child(_bar)
		_extra = Ui.label("", 32, Ui.PRIMARY)
		_extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		xp_box.add_child(_extra)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	box.add_child(buttons)
	var camp := int(xp.get("campaign_index", -1))
	if camp >= 0:
		var next := camp + 1 if won else camp
		if won and int(xp.get("bonus", 0)) > 0:
			var bonus_lbl := Ui.label(tr("Primera victoria contra %s: +%d XP extra") % [tr(Campaign.rival(camp).name), int(xp.bonus)], 30, Ui.PRIMARY)
			bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(bonus_lbl)
			box.move_child(bonus_lbl, box.get_child_count() - 2)
		if next < Campaign.count():
			var label := tr("Siguiente: %s") % tr(Campaign.rival(next).name) if won else "Reintentar"
			var go_btn := Ui.button(label, _on_campaign_pressed.bind(next), "PrimaryButton", 104, 40)
			go_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buttons.add_child(go_btn)
		# Si hay puntos para gastar, el camino a gastarlos está acá mismo y vuelve a la pelea.
		var pts := Progression.points_total(Progression.selected_pelotita())
		if pts > 0 and next < Campaign.count():
			var sk := Ui.button(tr("Mejorar habilidades (%d)") % pts, _on_skills_pressed.bind(next), "", 104, 40)
			sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buttons.add_child(sk)
		var ladder := Ui.button("Torneo", _on_ladder_pressed, "", 104, 40)
		ladder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(ladder)
	elif not Net.is_networked():
		var again := Ui.button("Revancha", _on_restart_pressed, "PrimaryButton", 104, 40)
		again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(again)
	var menu := Ui.button("Menú", _on_main_menu_pressed, "", 104, 40)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(menu)

	if won:
		# Papelitos delante del panel; los rayos quedaron detrás.
		var party := Celebration.new()
		party.rays = false
		_root.add_child(party)
		party.burst_confetti(110)
	show()
	Ui.pop_in(panel, 0.15)
	Ui.pop_in(title, 0.3)
	if not xp.is_empty():
		_animate_xp(xp)


func _subtitle(won: bool, tie: bool) -> String:
	if tie:
		return "Se terminó el tiempo con la misma vida."
	return "Tu pelotita es la última en pie." if won else "La próxima es tuya."


func _animate_xp(xp: Dictionary) -> void:
	var level: int = int(xp.get("before_level", 1))
	var cur: float = float(xp.get("before_xp", 0))
	var gained: int = int(xp.get("xp_gained", 0))
	var ups: Array = xp.get("level_ups", [])
	_set_bar(level, cur)
	await get_tree().create_timer(0.7, true, false, true).timeout
	var shown_gain := 0
	var left := gained
	while left > 0 and is_inside_tree():
		var need := float(Progression.xp_required_for_level(level + 1))
		if level >= GameRules.LEVEL_CAP_TIER_1:
			break
		var room := int(need - cur)
		var step := mini(left, maxi(room, 0))
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void:
			_bar.value = v
			_xp_label.text = "+%d XP" % (shown_gain + int(v - cur)), cur, cur + step, 0.25 + step / 80.0)
		await tw.finished
		shown_gain += step
		left -= step
		cur += step
		if cur >= need and level + 1 in ups:
			level += 1
			cur = 0.0
			_level_up_fx(level)
			await get_tree().create_timer(0.5, true, false, true).timeout
			_set_bar(level, 0.0)
	_xp_label.text = "+%d XP" % gained
	var points: Dictionary = xp.get("points", {})
	if not points.is_empty():
		var parts: PackedStringArray = []
		for e in points:
			parts.append(tr("+%d punto de %s") % [int(points[e]), GameRules.element_label(int(e))])
		_extra.text = tr("¡Subiste a nivel %d!  %s") % [level, ", ".join(parts)]
	elif bool(xp.get("capped", false)):
		_extra.text = "Nivel máximo de esta etapa."


func _set_bar(level: int, cur: float) -> void:
	_level_label.text = tr("Nivel %d") % level
	_bar.max_value = maxi(1, Progression.xp_required_for_level(level + 1))
	_bar.value = cur


func _level_up_fx(level: int) -> void:
	Sfx.play("levelup", 0.9, 0.0)
	Sfx.buzz(60)
	_level_label.text = tr("Nivel %d") % level
	_level_label.pivot_offset = _level_label.size * 0.5
	var tw := _level_label.create_tween()
	tw.tween_property(_level_label, "scale", Vector2(1.35, 1.35), 0.12)
	tw.tween_property(_level_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	_level_label.add_theme_color_override("font_color", Ui.PRIMARY)


func _on_restart_pressed() -> void:
	var mode = ModeRegistry.create_mode("duelo_por_vida")
	if mode == null:
		mode = DueloPorVida.new()
	Game.start_duel(mode)
	Ui.go("res://scenes/duel/arena_duelo.tscn")


func _on_campaign_pressed(index: int) -> void:
	Game.match_config = Campaign.match_config(index, Progression.selected_pelotita())
	_on_restart_pressed()


func _on_skills_pressed(next: int) -> void:
	Game.change_state(Game.GameState.MAIN_MENU)
	CollectionScreen.start_tab = 1
	CollectionScreen.return_to_fight = next
	Ui.go("res://scenes/menus/collection_screen.tscn")


func _on_ladder_pressed() -> void:
	Game.change_state(Game.GameState.MAIN_MENU)
	Ui.go("res://scenes/menus/campaign_screen.tscn")


func _on_main_menu_pressed() -> void:
	if Net.is_networked():
		Net.disconnect_peer()
	Game.change_state(Game.GameState.MAIN_MENU)
	Ui.go("res://scenes/menus/main_menu.tscn")
