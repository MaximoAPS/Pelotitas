extends Node
## Prueba sin pantalla de las habilidades nuevas (16/12): Corriente, Rebote, Remolino y Charco.
## Uso: godot --headless --path . --fixed-fps 60 res://tests/ability_probe.tscn

class Idle:
	func think(_me, _d) -> Dictionary:
		return {"move": Vector2.ZERO, "fire": []}

var _arena: Node = null
var failures: Array = []


func _ready() -> void:
	Progression.roster_path = "user://test_roster_ability.cfg"
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	Game.current_state = Game.GameState.MAIN_MENU
	Game.match_config = {"bot_skill": 0.5, "bot_style": "balanced", "bot_element": 1, "bot_name": "B"}
	Game.start_duel(DueloPorVida.new())
	_arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(_arena)
	await _wait(6.0)
	await _run()
	for f in failures:
		print("  FAIL: " + f)
	print("[AbilityProbe] Done. Failures: %d" % failures.size())
	get_tree().quit(1 if failures.size() > 0 else 0)


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, true).timeout


func _players() -> Array:
	var out := []
	for p in _arena.get_node("Players").get_children():
		if p is Player:
			out.append(p)
	out.sort_custom(func(a, b): return a.name == "Player1")
	return out


func _reset(a: Vector2, b: Vector2) -> void:
	for p in _players():
		p.set_meta("is_dummy", true)
		p.brain = Idle.new()
		p.velocity = Vector2.ZERO
		p.current_health = p.max_health
		p.puddle_t = 0.0
	_players()[0].global_position = a
	_players()[1].global_position = b
	for pr in get_tree().get_nodes_in_group("projectiles"):
		pr.queue_free()


func _own_projectiles(owner) -> Array:
	var out := []
	for pr in get_tree().get_nodes_in_group("projectiles"):
		if pr.source_player == owner and not pr.is_queued_for_deletion():
			out.append(pr)
	return out


func _run() -> void:
	var c := GameRules.arena_center()
	var rect := GameRules.arena_rect_at(0)
	var p1: Player = _players()[0]
	var p2: Player = _players()[1]

	# Corriente: lenta al salir, rápida después.
	_reset(c + Vector2(-500, 0), c + Vector2(300, -300))
	await _wait(0.2)
	var cur = SkillCatalog.load_ability("corriente")
	print("[AbilityProbe] usar Corriente: ", cur.try_use(p1, Vector2.RIGHT))
	await _wait(0.15)
	var prs := _own_projectiles(p1)
	if prs.is_empty():
		failures.append("Corriente: no salió el tiro")
	else:
		var pr: Projectile = prs[0]
		var slow := pr.speed
		await _wait(0.75)
		var fast := pr.speed if is_instance_valid(pr) else 0.0
		print("[AbilityProbe] Corriente: %.0f px/s al salir, %.0f px/s después" % [slow, fast])
		if not (fast > slow * 6.0):
			failures.append("Corriente: no aceleró (%.0f → %.0f)" % [slow, fast])

	# Rebote: tirado contra la pared izquierda, vuelve.
	_reset(Vector2(rect.position.x + 160, c.y), c + Vector2(300, -250))
	await _wait(0.2)
	var reb = SkillCatalog.load_ability("rebote")
	reb.try_use(p1, Vector2.LEFT)
	await _wait(0.6)
	prs = _own_projectiles(p1)
	if prs.is_empty():
		failures.append("Rebote: se rompió contra la pared")
	else:
		var pr: Projectile = prs[0]
		print("[AbilityProbe] Rebote: dirección después de la pared %s, rebotes que quedan %d" % [pr.direction, pr.bounces_left])
		if pr.direction.x <= 0.0 or pr.bounces_left != 2:
			failures.append("Rebote: no rebotó (%s, %d)" % [pr.direction, pr.bounces_left])

	# Remolino: atrae al rival y se traga su tiro.
	_reset(c + Vector2(-350, 0), c + Vector2(150, 0))
	await _wait(0.2)
	var vor = SkillCatalog.load_ability("remolino")
	vor.try_use(p1, Vector2.RIGHT)
	var start := p2.global_position
	await _wait(0.6)
	var center := c + Vector2(-50, 0)
	var moved := start.distance_to(center) - p2.global_position.distance_to(center)
	print("[AbilityProbe] Remolino: el rival se acercó %.0f px al centro" % moved)
	if moved < 15.0:
		failures.append("Remolino: no atrajo al rival (%.0f px)" % moved)
	p2.global_position = c + Vector2(300, 0)
	p2.velocity = Vector2.ZERO
	var hp := p1.current_health
	var shot = SkillCatalog.load_ability(SkillCatalog.shot_id(int(p2.elemento)))
	shot.try_use(p2, Vector2.LEFT)
	await _wait(1.2)
	print("[AbilityProbe] Remolino: vida del dueño %d → %d, tiros rivales vivos %d" % [hp, p1.current_health, _own_projectiles(p2).size()])
	if p1.current_health < hp:
		failures.append("Remolino: el tiro rival lo atravesó")

	# Estallido: tres minas en zigzag hacia el rival que explotan solas y le pegan.
	_reset(c + Vector2(-480, 0), c + Vector2(80, 0))
	await _wait(0.2)
	var hp2 := p2.current_health
	var est = SkillCatalog.load_ability("estallido")
	print("[AbilityProbe] usar Estallido: ", est.try_use(p1, Vector2.RIGHT))
	var mines := 0
	var seen := {}
	for k in 180:
		await get_tree().physics_frame
		for pr in _own_projectiles(p1):
			if pr.field == "mine" and not seen.has(pr.get_instance_id()):
				seen[pr.get_instance_id()] = true
				mines += 1
				print("[AbilityProbe] Estallido: mina en %s" % pr.global_position)
	await _wait(1.5)
	print("[AbilityProbe] Estallido: %d minas, vida del rival %d → %d, quedan %d tiros" % [mines, hp2, p2.current_health, _own_projectiles(p1).size()])
	if mines != 3 or p2.current_health >= hp2 or not _own_projectiles(p1).is_empty():
		failures.append("Estallido: %d minas, vida %d → %d" % [mines, hp2, p2.current_health])

	# Charco: el rival resbala y los golpes lo empujan más.
	_reset(c + Vector2(-230, 0), c + Vector2(0, 0))
	await _wait(0.2)
	p2.take_damage(1, -1, Vector2(300, 0), "probe")
	var dry := p2.velocity.length()
	p2.velocity = Vector2.ZERO
	var pud = SkillCatalog.load_ability("charco")
	pud.try_use(p1, Vector2.RIGHT)
	await _wait(0.2)
	p2.velocity = Vector2.ZERO
	p2.take_damage(1, -1, Vector2(300, 0), "probe")
	var wet := p2.velocity.length()
	print("[AbilityProbe] Charco: resbalando=%s, golpe seco %.0f px/s, golpe en el charco %.0f px/s" % [p2.puddle_t > 0.0, dry, wet])
	if p2.puddle_t <= 0.0 or wet < dry * 1.3:
		failures.append("Charco: no hizo efecto (%s, %.0f vs %.0f)" % [p2.puddle_t, dry, wet])
	await _wait(5.5)
	if not _own_projectiles(p1).is_empty():
		failures.append("Charco: no se fue al terminar")
