extends Control
class_name CollectionScreen
## Colección: pestaña Pelotitas (hasta 3, elegir, crear, renombrar, borrar)
## y pestaña Habilidades (árbol por elemento, subir rangos y armar los 3 botones + pasiva).

static var start_tab: int = 0

var _tab: int = 0
var _body: VBoxContainer
var _content: Control
var _tab_buttons: Array[Button] = []
var _overlay: Control
var _sel_skill: String = ""
var _badges: Dictionary = {}
var _detail: VBoxContainer
var _slots_box: HBoxContainer
var _points_box: HBoxContainer


func _ready() -> void:
	_tab = start_tab
	Progression.ensure_roster()
	_body = Ui.screen(self, "Colección", _go_menu, 3)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 16)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(tabs)
	for i in 2:
		var b := Ui.button(["Pelotitas", "Habilidades"][i], _show_tab.bind(i), "ChipButton", 72, 30)
		b.custom_minimum_size.x = 300
		b.toggle_mode = true
		tabs.add_child(b)
		_tab_buttons.append(b)
	_show_tab(_tab)


func _show_tab(tab: int) -> void:
	_tab = tab
	start_tab = tab
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab)
	if _content and is_instance_valid(_content):
		_content.queue_free()
	if tab == 0:
		_content = _build_roster()
	else:
		_content = _build_tree()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_content)


func _go_menu() -> void:
	Ui.go("res://scenes/menus/main_menu.tscn")


# --- Pelotitas ----------------------------------------------------------------

func _build_roster() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ids: Array = Progression.pelotitas_data.keys()
	for i in Progression.ROSTER_CAP:
		var card: Control
		if i < ids.size():
			card = _pelotita_card(str(ids[i]))
		else:
			card = _empty_card()
		row.add_child(card)
		Ui.pop_in(card, 0.05 * i)
	return row


func _pelotita_card(pid: String) -> Control:
	var data: Dictionary = Progression.pelotitas_data[pid]
	var el := int(data.get("dominant_element", 0))
	var selected := pid == Progression.selected_id
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	card.custom_minimum_size = Vector2(540, 0)
	if selected:
		card.self_modulate = Color(1.15, 1.1, 0.9)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var por := BallPortrait.new().setup(el, 70.0, "win" if selected else "")
	por.bob = selected
	por.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(por)
	var name_l := Ui.label(Progression.display_name_of(data), 48, Ui.TEXT, true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_l)
	var pal := GameRules.element_palette(el)
	var sub := Ui.label(tr("Nivel %d · %s") % [int(data.get("level", 1)), GameRules.element_label(el)], 32, pal[1])
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var hp := GameRules.max_health_from_bonus(int(GameRules.combat_stats_from(data).bonus_hp))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for pair in [["Ataque", int(data.get("ataque", 0))], ["Defensa", int(data.get("defensa", 0))],
			["Velocidad", int(data.get("velocidad", 0))], ["Vida", hp],
			["Masa", "%.2f" % float(data.get("masa", 1.0))], ["Victorias", "%d / %d" % [int(data.get("wins", 0)), int(data.get("wins", 0)) + int(data.get("losses", 0))]]]:
		grid.add_child(Ui.label(str(pair[0]), 26, Ui.TEXT_DIM))
		grid.add_child(Ui.label(str(pair[1]), 26, Ui.TEXT))
	var camp := Ui.label(tr("Torneo: %d de %d") % [mini(Campaign.beaten(data), Campaign.count()), Campaign.count()], 26, Ui.TEXT_DIM)
	camp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(camp)
	if selected:
		var tag := Ui.label("En uso", 30, Ui.PRIMARY, true)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(tag)
	else:
		box.add_child(Ui.button("Usar esta", func() -> void:
			Progression.select_pelotita(pid)
			_show_tab(0), "PrimaryButton", 84, 32))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	var ren := Ui.button("Renombrar", _rename_dialog.bind(pid), "", 72, 26)
	ren.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(ren)
	if Progression.pelotitas_data.size() > 1:
		var del := Ui.button("Borrar", _delete_dialog.bind(pid), "DangerButton", 72, 26)
		del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(del)
	return card


func _empty_card() -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.self_modulate = Color(1, 1, 1, 0.45)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	card.add_child(box)
	var l := Ui.label("Lugar libre", 40, Ui.TEXT_DIM, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var d := Ui.label("Cada pelotita nace con un elemento y stats al azar.", 28, Ui.TEXT_DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(d)
	box.add_child(Ui.button("+ Nueva pelotita", _create_dialog, "PrimaryButton", 96, 34))
	return card


# --- Diálogos -----------------------------------------------------------------

func _open_dialog(title: String) -> VBoxContainer:
	_close_dialog()
	_overlay = Ui.veil()
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	var panel := Ui.panel(Vector2(900, 0))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)
	var t := Ui.label(title, 52, Ui.TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	Ui.pop_in(panel)
	return box


func _close_dialog() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null


func _name_field(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = Progression.NAME_MAX
	e.custom_minimum_size = Vector2(0, 96)
	e.add_theme_font_size_override("font_size", 40)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	Ui.touch_text_prompt(e, "Nombre")
	return e


func _dialog_buttons(box: VBoxContainer, ok_text: String, ok: Callable, variant: String = "PrimaryButton") -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var cancel := Ui.button("Cancelar", _close_dialog, "GhostButton", 90, 32)
	cancel.set_meta("back", true)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cancel)
	var b := Ui.button(ok_text, ok, variant, 90, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	return b


func _create_dialog() -> void:
	var box := _open_dialog("Nueva pelotita")
	var e := _name_field("")
	e.placeholder_text = "Nombre"
	box.add_child(e)
	_dialog_buttons(box, "Crear", func() -> void:
		var pid := Progression.create_named(e.text)
		_close_dialog()
		if not pid.is_empty():
			_show_tab(0))
	e.grab_focus()


func _rename_dialog(pid: String) -> void:
	var box := _open_dialog("Renombrar")
	var e := _name_field(Progression.display_name_of(Progression.pelotitas_data[pid]))
	box.add_child(e)
	_dialog_buttons(box, "Guardar", func() -> void:
		Progression.rename_pelotita(pid, e.text)
		_close_dialog()
		_show_tab(0))


## Borrar pide escribir el nombre: no se puede deshacer (GDD 4).
func _delete_dialog(pid: String) -> void:
	var name_text := Progression.display_name_of(Progression.pelotitas_data[pid])
	var box := _open_dialog(tr("¿Borrar a %s?") % name_text)
	var warn := Ui.label("Se pierden su nivel, sus habilidades y su avance en el torneo. No se puede deshacer. Para confirmar, escribí su nombre.", 30, Ui.TEXT_DIM)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(warn)
	var e := _name_field("")
	e.placeholder_text = name_text
	box.add_child(e)
	var ok := _dialog_buttons(box, "Borrar para siempre", func() -> void:
		Progression.delete_pelotita(pid)
		_close_dialog()
		_show_tab(0), "DangerButton")
	ok.disabled = true
	e.text_changed.connect(func(t: String) -> void:
		ok.disabled = t.strip_edges() != name_text)


# --- Habilidades --------------------------------------------------------------

func _build_tree() -> Control:
	var data := Progression.selected_pelotita()
	_badges.clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	_points_box = HBoxContainer.new()
	_points_box.add_theme_constant_override("separation", 22)
	left.add_child(_points_box)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(cols)
	for el in 4:
		cols.add_child(_element_column(el))
	var neutral := HBoxContainer.new()
	neutral.add_theme_constant_override("separation", 16)
	left.add_child(neutral)
	neutral.add_child(_badge(SkillCatalog.DASH_ID, 96.0))
	var nl := Ui.label("Embestida (neutral): tiene su propio botón y se sube con puntos de tu elemento.", 24, Ui.TEXT_DIM)
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	neutral.add_child(nl)

	var right := PanelContainer.new()
	right.theme_type_variation = "CardPanel"
	right.custom_minimum_size = Vector2(440, 0)
	row.add_child(right)
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 12)
	right.add_child(rbox)
	rbox.add_child(Ui.label("Tus botones", 34, Ui.TEXT, true))
	_slots_box = HBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 10)
	rbox.add_child(_slots_box)
	var sep := HSeparator.new()
	rbox.add_child(sep)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 10)
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rbox.add_child(_detail)
	if _sel_skill.is_empty() or not SkillCatalog.has(_sel_skill):
		_sel_skill = str(Progression.kit_of(data).loadout[0])
	_refresh_tree()
	return row


func _element_column(el: int) -> Control:
	var pal := GameRules.element_palette(el)
	var col := PanelContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.self_modulate = Color(pal[0].darkened(0.2), 0.55)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(v)
	var t := Ui.label(GameRules.element_label(el), 32, pal[1], true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var shot := SkillCatalog.shot_id(el)
	var shot_box := CenterContainer.new()
	shot_box.add_child(_badge(shot, 96.0))
	v.add_child(shot_box)
	var usables := HBoxContainer.new()
	usables.alignment = BoxContainer.ALIGNMENT_CENTER
	usables.add_theme_constant_override("separation", 6)
	v.add_child(usables)
	var passives := HBoxContainer.new()
	passives.alignment = BoxContainer.ALIGNMENT_CENTER
	passives.add_theme_constant_override("separation", 6)
	v.add_child(passives)
	for id in SkillCatalog.tree(el):
		if SkillCatalog.type_of(id) != "usable":
			continue
		usables.add_child(_badge(id, 84.0))
		var pid := SkillCatalog.passive_for(id)
		if not pid.is_empty():
			passives.add_child(_badge(pid, 70.0, 84.0))
	return col


func _badge(id: String, d: float, slot_w: float = 0.0) -> Control:
	var b := SkillBadge.new().setup(id, d).make_clickable()
	b.tapped.connect(_on_skill_tapped)
	_badges[id] = b
	if slot_w > d:
		var c := CenterContainer.new()
		c.custom_minimum_size = Vector2(slot_w, d)
		c.add_child(b)
		return c
	return b


func _skill_state(data: Dictionary, id: String) -> String:
	if Progression.skill_rank(data, id) > 0:
		return "owned"
	return "available" if Progression.upgrade_block_reason(data, id).is_empty() else "locked"


func _refresh_tree() -> void:
	var data := Progression.selected_pelotita()
	var kit := Progression.kit_of(data)
	var tags := {}
	for i in 3:
		if str(kit.loadout[i]) != "":
			tags[str(kit.loadout[i])] = str(i + 1)
	tags[SkillCatalog.DASH_ID] = "E"
	if not str(kit.passive).is_empty():
		tags[str(kit.passive)] = "P"
	for id in _badges:
		var b: SkillBadge = _badges[id]
		b.refresh(Progression.skill_rank(data, id), _skill_state(data, id), id == _sel_skill, tags.get(id, ""))
	# Puntos por elemento.
	for c in _points_box.get_children():
		c.queue_free()
	_points_box.add_child(Ui.label("Puntos:", 30, Ui.TEXT_DIM))
	var pts: Dictionary = data.get("skill_points", {})
	for el in 4:
		var n := int(pts.get(el, 0))
		var chip := Ui.label("%s %d" % [GameRules.element_label(el), n], 30, GameRules.element_palette(el)[1] if n > 0 else Color(Ui.TEXT_DIM, 0.6))
		_points_box.add_child(chip)
	# Botones equipados.
	for c in _slots_box.get_children():
		c.queue_free()
	# En pantalla: Botón 1, Botón 2, Embestida (botón propio), Botón 3 y Pasiva.
	var slot_ids := [kit.loadout[0], kit.loadout[1], SkillCatalog.DASH_ID, kit.loadout[2], kit.passive]
	for i in 5:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slots_box.add_child(v)
		var id := str(slot_ids[i])
		if id.is_empty():
			var empty := Ui.label("—", 60, Ui.TEXT_DIM)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.custom_minimum_size = Vector2(0, 100)
			v.add_child(empty)
		else:
			var b := SkillBadge.new().setup(id, 92.0, Progression.skill_rank(data, id)).make_clickable()
			b.tapped.connect(_on_skill_tapped)
			b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(b)
		var l := Ui.label(["Botón 1", "Botón 2", "Embestida", "Botón 3", "Pasiva"][i], 22, Ui.TEXT_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_fill_detail(data, kit)


func _on_skill_tapped(id: String) -> void:
	_sel_skill = id
	_refresh_tree()


func _fill_detail(data: Dictionary, kit: Dictionary) -> void:
	for c in _detail.get_children():
		c.queue_free()
	var id := _sel_skill
	var info := SkillCatalog.info(id)
	var t := SkillCatalog.type_of(id)
	var rank := Progression.skill_rank(data, id)
	var max_rank := Progression.skill_max_rank(id)
	var el := SkillCatalog.element_of(id)
	var color: Color = GameRules.element_palette(el)[1] if el >= 0 else Color(0.8, 0.78, 1.0)
	_detail.add_child(Ui.label(SkillCatalog.display_name(id), 42, Ui.TEXT, true))
	var kind: String = {"shot": "Disparo", "usable": "Activable", "passive": "Pasiva"}.get(t, "")
	var rank_txt := "" if rank == 0 else (tr(" · Nivel %d de %d") % [rank, max_rank] if max_rank > 1 else tr(" · Aprendida"))
	_detail.add_child(Ui.label(tr(kind) + rank_txt, 26, color))
	var desc := Ui.label(str(info.get("desc", "")), 28, Ui.TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(desc)
	if t == "usable" and max_rank > 1:
		var hint := Ui.label("Cada nivel: +20% de fuerza y 10% menos de recarga.", 22, Ui.TEXT_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(hint)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(spacer)
	# Subir de nivel / aprender.
	if rank < max_rank:
		var reason := Progression.upgrade_block_reason(data, id)
		var cost_el := Progression.skill_cost_element(data, id)
		var label := (tr("Aprender") if rank == 0 else tr("Subir a nivel %d") % (rank + 1)) + tr(" · 1 punto de %s") % GameRules.element_label(cost_el)
		if reason.is_empty():
			_detail.add_child(Ui.button(label, _upgrade.bind(id), "PrimaryButton", 92, 30))
		else:
			var r := Ui.label(reason, 26, Ui.TEXT_DIM)
			r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detail.add_child(r)
	# Equipar.
	if rank > 0:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_detail.add_child(row)
		if id == SkillCatalog.DASH_ID:
			var own := Ui.label("Tiene su propio botón, entre el 2 y el 3.", 24, Ui.TEXT_DIM)
			own.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			own.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(own)
			return
		match t:
			"shot", "usable":
				for slot in 3:
					if kit.loadout[slot] != id:
						row.add_child(_equip_btn(tr("Botón %d") % (slot + 1), id, slot))
			"passive":
				row.add_child(_equip_btn("Quitar pasiva" if kit.passive == id else "Equipar pasiva", id, 3))


func _equip_btn(text: String, id: String, slot: int) -> Button:
	var b := Ui.button(text, func() -> void:
		Progression.equip_skill(Progression.selected_id, id, slot)
		_refresh_tree(), "", 84, 26)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _upgrade(id: String) -> void:
	if Progression.upgrade_skill(Progression.selected_id, id):
		Sfx.play("levelup", 0.7, 0.05)
		if _badges.has(id):
			var b: SkillBadge = _badges[id]
			b.pivot_offset = b.size * 0.5
			var tw := b.create_tween()
			tw.tween_property(b, "scale", Vector2(1.25, 1.25), 0.1)
			tw.tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	_refresh_tree()
