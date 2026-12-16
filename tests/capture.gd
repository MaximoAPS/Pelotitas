extends Node
## Captura de pantalla para revisar arte: godot --path . res://tests/capture.tscn -- <scene> <out.png> [frames]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/menus/main_menu.tscn"
	var out: String = args[1] if args.size() > 1 else "user://capture.png"
	var frames: int = int(args[2]) if args.size() > 2 else 60
	var demo := args.size() > 3 and args[3] == "demo"
	var p1_kit := -1
	for a in args.slice(3):
		if a.begins_with("lang:"):
			# lang:en  → captura con el juego en inglés.
			TranslationServer.set_locale(a.substr(5))
		if a.begins_with("campaign:"):
			# campaign:N  → pelea contra el rival N del torneo; en demo, P1 usa el kit del rival N+1.
			var n := int(a.substr(9))
			Game.match_config = Campaign.match_config(n, Progression.selected_pelotita())
			Game.start_duel(DueloPorVida.new())
			p1_kit = (n + 1) % Campaign.count()
	var inst: Node = load(scene_path).instantiate()
	get_tree().root.add_child.call_deferred(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	if demo and inst.has_node("Players/Player1"):
		# Modo demo: las dos pelotitas las maneja la IA, para ver combate real en la captura.
		var p1 = inst.get_node("Players/Player1")
		p1.set_meta("is_dummy", true)
		p1.set_meta("show_as_local", true)
		p1.brain = BotBrain.new(0.8, "brawler")
		if p1_kit >= 0:
			inst._setup_loadout(p1, int(Campaign.rival(p1_kit).element), {"kit": Campaign.rival_kit(p1_kit), "level": 4})
			var hud = inst.get_node_or_null("MobileHUD")
			if hud != null:
				hud.set_player_info(0, p1.pelotita_id, p1.elemento)
	for a in args.slice(3):
		if a.begins_with("call:"):
			# call:metodo  → llama un método de la escena (p. ej. abrir un diálogo) antes de capturar.
			for i in 20:
				await get_tree().process_frame
			var parts := a.substr(5).split(":")
			# call:Hijo/metodo llama el método de un nodo hijo (p. ej. PauseMenu/open).
			var target: Node = inst
			var method: String = parts[0]
			if "/" in method:
				target = inst.get_node(method.get_base_dir())
				method = method.get_file()
			if parts.size() > 1:
				target.call(method, int(parts[1]))
			else:
				target.call(method)
	for a in args.slice(3):
		if a.begins_with("elapsed:") and Game.active_mode != null:
			# elapsed:N  → adelanta el reloj del partido N segundos (para ver la arena achicada).
			Game.active_mode.match_elapsed = float(a.substr(8))
	var fire_slots: Array = []
	for a in args.slice(3):
		if a.begins_with("fire:"):
			# fire:1,2  → a mitad de la captura, ambas pelotitas usan esos botones (para ver los efectos).
			for t in a.substr(5).split(","):
				fire_slots.append(int(t))
	for i in frames:
		if not fire_slots.is_empty() and i == frames - 28 and inst.has_node("Players"):
			Game.controls_locked = false
			for p in inst.get_node("Players").get_children():
				if p is Player and p.loadout:
					for sl in fire_slots:
						var ab = p.loadout.usable_abilities[sl]
						if ab:
							ab.last_use_time = -999.0
						p.loadout.use_ability(sl, p.auto_aim())
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("[Capture] saved ", out)
	get_tree().quit()
