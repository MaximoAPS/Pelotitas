extends Node
## Carga todos los scripts y escenas del proyecto para detectar errores de parseo/compilación.
## Uso: godot --headless --path . res://tests/parse_check.tscn


func _ready() -> void:
	var failures := 0
	var files: Array[String] = []
	_collect("res://", files)
	for path in files:
		var res = load(path)
		if res == null:
			failures += 1
			print("[ParseCheck] FAIL ", path)
		elif res is GDScript and not res.can_instantiate():
			failures += 1
			print("[ParseCheck] FAIL (no compila) ", path)
	print("[ParseCheck] %d archivos, fallas: %d" % [files.size(), failures])
	get_tree().quit(1 if failures > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		if d.begins_with(".") or d == "addons":
			continue
		_collect(dir_path.path_join(d), out)
