extends Node
## Vista previa de la pantalla de resultados con una subida de nivel (para capturas).

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.22, 0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var rs: CanvasLayer = load("res://scenes/ui/results_screen.tscn").instantiate()
	add_child(rs)
	var lv := int(Progression.selected_pelotita().get("level", 1))
	var need := Progression.xp_required_for_level(lv + 1)
	var xp := {
		"xp_gained": 40, "level_ups": [lv + 1], "capped": false,
		"before_level": lv, "before_xp": maxi(0, need - 15), "points": {0: 1},
	}
	# campaign:N → como si fuera la pelea N del torneo (muestra Siguiente o Reintentar).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("campaign:"):
			xp["campaign_index"] = int(a.substr(9))
	rs.show_results(1 if "lose" in OS.get_cmdline_user_args() else 0, 0, xp)
