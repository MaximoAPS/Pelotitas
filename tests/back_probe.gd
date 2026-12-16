extends Node
## Botón Atrás fuera del duelo: cierra el diálogo abierto y, sin diálogo, vuelve al menú.

func _ready() -> void:
	Progression.roster_path = "user://test_roster.cfg"
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	var fails := 0
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/menus/collection_screen.tscn")
	for i in 5:
		await get_tree().process_frame
	var scene := get_tree().current_scene
	scene.call("_create_dialog")
	await get_tree().process_frame
	var before := scene.find_children("*", "LineEdit", true, false).size()
	Ui.go_back()
	await get_tree().process_frame
	await get_tree().process_frame
	var after := scene.find_children("*", "LineEdit", true, false).size()
	if before == 0 or after != 0:
		fails += 1
		print("[BackProbe] FALLA: el diálogo no se cerró (%d -> %d)" % [before, after])
	Ui.go_back()
	for i in 30:
		await get_tree().process_frame
	var now := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	if not now.ends_with("main_menu.tscn"):
		fails += 1
		print("[BackProbe] FALLA: Atrás no volvió al menú (%s)" % now)
	print("[BackProbe] %s" % ("ok" if fails == 0 else "FALLA"))
	get_tree().quit(1 if fails else 0)
