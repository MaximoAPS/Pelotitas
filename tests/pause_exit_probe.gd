extends Node
## Salir desde la pausa deja el duelo congelado durante el fundido, y en resultados
## el botón Atrás vuelve a funcionar. godot --headless --path . res://tests/pause_exit_probe.tscn

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Progression.roster_path = "user://test_roster.cfg"
	Progression.ensure_roster()
	var fails := 0
	Game.start_duel(DueloPorVida.new())
	var arena: Node = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	get_tree().root.add_child.call_deferred(arena)
	await get_tree().process_frame
	get_tree().current_scene = arena
	await get_tree().physics_frame
	var pause: PauseMenu = arena.get_node("PauseMenu")
	# Durante el duelo, Atrás lo maneja la pausa.
	if not Ui._has_pause_menu():
		fails += 1
		push_error("[PauseExit] FALLA: en duelo Ui no ve la pausa")
	# En resultados (pausa apagada) Atrás vuelve a manejarlo Ui.
	pause.set_enabled(false)
	if Ui._has_pause_menu():
		fails += 1
		push_error("[PauseExit] FALLA: con la pausa apagada Ui sigue bloqueando Atrás")
	pause.set_enabled(true)
	pause.open()
	var clock0 := Game.clock
	pause._exit()
	for i in 5:
		await get_tree().physics_frame
	if not get_tree().paused or Game.clock != clock0:
		fails += 1
		push_error("[PauseExit] FALLA: el duelo siguió durante el fundido de salida")
	for i in 40:
		await get_tree().process_frame
	var cur := get_tree().current_scene
	if get_tree().paused or cur == null or not cur.scene_file_path.ends_with("main_menu.tscn"):
		fails += 1
		push_error("[PauseExit] FALLA: no llegó al menú despausado (%s, %s)" % [get_tree().paused, cur])
	print("[PauseExit] %s" % ("ok" if fails == 0 else "FALLA"))
	get_tree().quit(1 if fails else 0)
