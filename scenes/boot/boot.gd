extends Control
## Escena de inicio: splash corto con una pelotita que rebota y pasa al menú.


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
	await get_tree().create_timer(1.3).timeout
	Game.change_state(Game.GameState.MAIN_MENU)
	Ui.go("res://scenes/menus/main_menu.tscn")
