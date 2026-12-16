extends Node
## Prueba: un congelado (hitstop) durante la cámara lenta no la convierte en pausa,
## y el tiempo vuelve a 1 al final o con reset_time().

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var n := Node2D.new()
	add_child(n)
	var fails := 0
	Fx.hitstop(n, 0.07)
	Fx.slowmo(n, 0.3, 0.5)
	if not is_equal_approx(Engine.time_scale, 0.05):
		fails += 1
		print("[TimeWarp] FAIL al inicio: ", Engine.time_scale)
	await get_tree().create_timer(0.2, true, false, true).timeout
	if not is_equal_approx(Engine.time_scale, 0.3):
		fails += 1
		print("[TimeWarp] FAIL tras el congelado: ", Engine.time_scale)
	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_equal_approx(Engine.time_scale, 1.0):
		fails += 1
		print("[TimeWarp] FAIL al final: ", Engine.time_scale)
	Fx.slowmo(n, 0.3, 0.3)
	Fx.reset_time()
	Fx.slowmo(n, 0.5, 0.6)
	await get_tree().create_timer(0.4, true, false, true).timeout
	if not is_equal_approx(Engine.time_scale, 0.5):
		fails += 1
		print("[TimeWarp] FAIL: un temporizador viejo cortó el efecto nuevo: ", Engine.time_scale)
	await get_tree().create_timer(0.3, true, false, true).timeout
	if not is_equal_approx(Engine.time_scale, 1.0):
		fails += 1
	print("[TimeWarp] ", "ok" if fails == 0 else "fallas: %d" % fails)
	get_tree().quit(fails)
