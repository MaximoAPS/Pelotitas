extends Control
## Torneo: dos copas de rivales en orden (10 y 8). Elegís uno desbloqueado, ves su kit y su campo, y peleás.

var _data: Dictionary
var _sel: int = 0
var _cards: Array[Button] = []
var _detail: VBoxContainer
var _cup: int = 1
var _grid: GridContainer
var _head: Label
var _tabs: Array[Button] = []


func _ready() -> void:
	Game.change_state(Game.GameState.MAIN_MENU)
	_data = Progression.selected_pelotita()
	_sel = Campaign.next_index(_data)
	var body := Ui.screen(self, "Torneo", _back, 4)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 28)
	body.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 16)
	row.add_child(left)
	_cup = Campaign.cup_of(_sel)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 14)
	left.add_child(tabs)
	for cup in [1, 2]:
		var open: bool = cup == 1 or Campaign.is_complete(_data)
		var tb := Ui.button("Primer torneo" if cup == 1 else ("Segundo torneo" if open else "Segundo torneo (bloqueado)"), _show_cup.bind(cup), "", 64, 28)
		tb.toggle_mode = true
		tb.disabled = not open
		tabs.add_child(tb)
		_tabs.append(tb)
	_head = Ui.label("", 30, Ui.TEXT_DIM)
	left.add_child(_head)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_grid)

	var detail_panel := PanelContainer.new()
	detail_panel.theme_type_variation = "CardPanel"
	detail_panel.custom_minimum_size = Vector2(600, 0)
	row.add_child(detail_panel)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 14)
	detail_panel.add_child(_detail)
	_show_cup(_cup)
	Sfx.music("menu")


## Muestra los rivales de una copa en la grilla.
func _show_cup(cup: int) -> void:
	_cup = cup
	for k in _tabs.size():
		_tabs[k].set_pressed_no_signal(k + 1 == cup)
	for c in _grid.get_children():
		c.queue_free()
	_cards.clear()
	var a := Campaign.cup_start(cup)
	var b := Campaign.cup_end(cup)
	var won_here := clampi(Campaign.beaten(_data) - a, 0, b - a)
	_head.text = tr("%s · %d de %d rivales vencidos") % [Progression.display_name_of(_data), won_here, b - a]
	for i in range(a, b):
		var card := _rival_card(i)
		_grid.add_child(card)
		_cards.append(card)
		Ui.pop_in(card, 0.03 * (i - a))
	_select(_sel if Campaign.cup_of(_sel) == cup else a)


func _rival_card(i: int) -> Button:
	var r := Campaign.rival(i)
	var unlocked := Campaign.is_unlocked(_data, i)
	var won := i < Campaign.beaten(_data)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 330)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.toggle_mode = true
	b.pressed.connect(_select.bind(i))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	b.add_child(box)
	var num := Ui.label("%d" % (i - Campaign.cup_start(Campaign.cup_of(i)) + 1), 26, Ui.TEXT_DIM)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(num)
	var por: Control = BallPortrait.new().setup(int(r.element), 46.0, "win" if won else "") if unlocked else _silhouette(46.0)
	if por is BallPortrait:
		por.bob = not won
	por.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(por)
	var name_l := Ui.label(r.name if unlocked else "???", 30, Ui.TEXT if unlocked else Ui.TEXT_DIM, true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	box.add_child(name_l)
	var st := Ui.label("Vencido" if won else (tr("Nv %d") % int(r.level) if unlocked else "Bloqueado"), 24, Ui.GOOD if won else Ui.TEXT_DIM)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(st)
	return b


func _select(i: int) -> void:
	_sel = i
	var a := Campaign.cup_start(_cup)
	for k in _cards.size():
		_cards[k].set_pressed_no_signal(k + a == i)
		_mark_card(_cards[k], k + a == i)
	for c in _detail.get_children():
		c.queue_free()
	var r := Campaign.rival(i)
	var unlocked := Campaign.is_unlocked(_data, i)
	var won := i < Campaign.beaten(_data)
	var pal := GameRules.element_palette(int(r.element))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	_detail.add_child(top)
	var por: Control = BallPortrait.new().setup(int(r.element), 64.0, "") if unlocked else _silhouette(64.0)
	top.add_child(por)
	var tb := VBoxContainer.new()
	tb.alignment = BoxContainer.ALIGNMENT_CENTER
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tb)
	tb.add_child(Ui.label(r.name if unlocked else tr("Rival %d") % (i + 1), 52, Ui.TEXT, true))
	var stats := Campaign.rival_stats(i, int(_data.get("level", 1)), Campaign.cup_complete(_data, Campaign.cup_of(i)))
	var el_text := GameRules.element_label(int(r.element))
	if r.has("element2"):
		el_text = tr("%s y %s") % [el_text, GameRules.element_label(int(r.element2))]
	tb.add_child(Ui.label(tr("%s · Nivel %d") % [el_text, int(stats.level)], 30, pal[1]))
	if not unlocked:
		var lock := Ui.label(tr("Ganale a %s para desbloquearlo.") % tr(Campaign.rival(i - 1).name) if i > 0 else "", 30, Ui.TEXT_DIM)
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(lock)
		return
	var blurb := Ui.label(r.blurb, 30, Ui.TEXT)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(blurb)
	_detail.add_child(Ui.label("Su kit", 28, Ui.TEXT_DIM))
	var kit := HBoxContainer.new()
	kit.add_theme_constant_override("separation", 16)
	_detail.add_child(kit)
	for id in r.kit:
		if str(id) != "":
			kit.add_child(_kit_item(id, int(r.rank)))
	kit.add_child(_kit_item(SkillCatalog.DASH_ID, int(r.rank)))
	if not str(r.passive).is_empty():
		kit.add_child(_kit_item(r.passive, 1))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(spacer)
	var reward := tr("Primera victoria: +%d XP extra") % Campaign.first_win_bonus(i) if not won else "Ya lo venciste. Ganar sigue dando XP."
	var rw := Ui.label(reward, 28, Ui.PRIMARY if not won else Ui.TEXT_DIM)
	rw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(rw)
	var field := Campaign.field_of(i)
	var fl := Ui.label(tr("Campo: %s. %s") % [tr(ArenaLayout.display_name(field)), tr(ArenaLayout.description(field))], 26, Ui.TEXT_DIM)
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(fl)
	_detail.add_child(Ui.button("PELEAR", _fight, "PrimaryButton", 130, 52))


## Pelotita misteriosa para rivales bloqueados.
func _silhouette(radius: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(radius * 2.6, radius * 2.6)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var center := c.size * 0.5
		c.draw_circle(center + Vector2(0, radius * 0.9), radius * 0.9, Color(0, 0, 0, 0.25))
		c.draw_circle(center, radius, Color(0.13, 0.14, 0.22))
		c.draw_arc(center, radius, 0.0, TAU, 40, Color(0.32, 0.34, 0.48), 4.0, true)
		var f := Ui.FONT_TITLE
		var fs := int(radius * 1.1)
		var w := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, center + Vector2(-w * 0.5, fs * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.42, 0.45, 0.62)))
	return c


func _kit_item(id: String, rank: int) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var badge := SkillBadge.new().setup(id, 92.0, rank, "owned")
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(badge)
	var l := Ui.label(SkillCatalog.display_name(id), 20, Ui.TEXT_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(110, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return v


func _fight() -> void:
	if not Campaign.is_unlocked(_data, _sel):
		return
	Game.match_config = Campaign.match_config(_sel, _data)
	var mode = ModeRegistry.create_mode("duelo_por_vida")
	if mode == null:
		mode = DueloPorVida.new()
	Game.start_duel(mode)
	Ui.go("res://scenes/duel/arena_duelo.tscn")


func _back() -> void:
	Ui.go("res://scenes/menus/main_menu.tscn")


## La tarjeta elegida lleva borde dorado en todos sus estados; las demás, el estilo del tema.
func _mark_card(b: Button, on: bool) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.remove_theme_stylebox_override(st)
	if not on:
		return
	var base := b.get_theme_stylebox("normal") as StyleBoxFlat
	if base == null:
		return
	var box := base.duplicate() as StyleBoxFlat
	box.bg_color = box.bg_color.lightened(0.1)
	box.set_border_width_all(5)
	box.border_color = Ui.PRIMARY
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, box)
