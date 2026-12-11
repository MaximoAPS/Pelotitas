extends Node
## Captura de pantalla para revisar arte: godot --path . res://tests/capture.tscn -- <scene> <out.png> [frames]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/menus/main_menu.tscn"
	var out: String = args[1] if args.size() > 1 else "user://capture.png"
	var frames: int = int(args[2]) if args.size() > 2 else 60
	var demo := args.size() > 3 and args[3] == "demo"
	var inst: Node = load(scene_path).instantiate()
	get_tree().root.add_child.call_deferred(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	if demo and inst.has_node("Players/Player1"):
		# Modo demo: las dos pelotitas las maneja la IA, para ver combate real en la captura.
		var p1 = inst.get_node("Players/Player1")
		p1.set_meta("is_dummy", true)
		p1.brain = BotBrain.new(0.8, "brawler")
	for a in args.slice(3):
		if a.begins_with("call:"):
			# call:metodo  → llama un método de la escena (p. ej. abrir un diálogo) antes de capturar.
			for i in 20:
				await get_tree().process_frame
			inst.call(a.substr(5))
	for i in frames:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("[Capture] saved ", out)
	get_tree().quit()
