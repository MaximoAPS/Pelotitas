extends Node
## Integration probes for duel wiring.

const DueloPorVidaScript = preload("res://scripts/modes/duelo_por_vida.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Roster aparte: los tests no tocan la partida guardada de verdad.
	Progression.roster_path = "user://test_roster.cfg"
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	var mode = DueloPorVidaScript.new()
	Game.start_duel(mode)
	var arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(arena)
	await get_tree().process_frame
	await get_tree().physics_frame

	var players_node: Node = arena.get_node("Players")
	var p1: Player = players_node.get_node("Player1")
	var dummy: Player = players_node.get_node("Player2Dummy")

	TouchInput.start_ability_aim(0, Vector2.ZERO, 0)
	TouchInput.update_ability_aim(Vector2(80, 0))
	TouchInput.fire_ability()
	await get_tree().process_frame

	p1.global_position = Vector2(960, 540)
	dummy.global_position = Vector2(980, 540)
	p1.velocity = Vector2(200, 0)
	dummy.velocity = Vector2(-200, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# Pausa offline: el reloj de juego y las pelotitas se congelan; al reanudar siguen.
	var failures := 0
	var pause: PauseMenu = arena.get_node("PauseMenu")
	p1.velocity = Vector2(300, 0)
	await get_tree().physics_frame
	# Palanca apretada al pausar: la pausa la tiene que soltar.
	TouchInput.start_virtual_joystick(Vector2(200, 800), 3)
	TouchInput.update_virtual_joystick(Vector2(300, 800))
	pause.open()
	if TouchInput.virtual_joystick_active or TouchInput.move_direction != Vector2.ZERO:
		failures += 1
		push_error("[DuelIntegration] FALLA: la palanca quedó apretada después de pausar")
	var clock0 := Game.clock
	var pos0 := p1.global_position
	for i in 20:
		await get_tree().physics_frame
	if not get_tree().paused or Game.clock != clock0 or p1.global_position != pos0:
		failures += 1
		push_error("[DuelIntegration] FALLA: la pausa no congeló el duelo (%s %s %s %s %s)" % [get_tree().paused, Game.clock, clock0, p1.global_position, pos0])
	pause.close()
	for i in 5:
		await get_tree().physics_frame
	if get_tree().paused or Game.clock <= clock0:
		failures += 1
		push_error("[DuelIntegration] FALLA: el duelo no siguió al reanudar")
	print("[DuelIntegration] Pausa: %s" % ("ok" if failures == 0 else "FALLA"))

	dummy.take_damage(999, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(1 if failures > 0 else 0)
