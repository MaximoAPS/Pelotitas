extends Node
## Prepara un guardado con algo de XP para capturas: godot ... res://tests/cg_prep.tscn -- <xp>

func _ready() -> void:
	Progression.ensure_roster()
	var args := OS.get_cmdline_user_args()
	var xp := int(args[0]) if args.size() > 0 else 400
	Progression.grant_experience(Progression.selected_id, xp)
	Progression._save_roster()
	print("[CgPrep] nivel ", Progression.selected_pelotita().level, " puntos ", Progression.points_total(Progression.selected_pelotita()))
	get_tree().quit()
