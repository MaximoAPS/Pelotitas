extends Control
## Escena de inicio: splash corto y directo a la próxima pelea del torneo.


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Ui.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(box)
	var ball := BallPortrait.new().setup(randi() % 4, 70.0, "win")
	ball.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(ball)
	var logo := TitleLogo.new()
	logo.font_size = 96
	logo.outline = 18
	box.add_child(logo)
	Ui.pop_in(box)
	await get_tree().create_timer(0.8).timeout
	# Versión para portales: se entra directo a pelear contra el próximo rival del torneo.
	# El menú queda a mano desde la pausa y desde la pantalla de resultados.
	Progression.ensure_roster()
	var data := Progression.selected_pelotita()
	Game.match_config = Campaign.match_config(Campaign.next_index(data), data)
	var mode = ModeRegistry.create_mode("duelo_por_vida")
	if mode == null:
		mode = DueloPorVida.new()
	Game.start_duel(mode)
	Ui.go("res://scenes/duel/arena_duelo.tscn")
