extends Node2D
## Repite una partida grabada con tests/ai_record, tal cual pasó, en una vista de análisis.
## Uso (con ventana):  godot --path . res://tests/ai_replay.tscn -- <partida.json>
##   Espacio pausa, ← → salta 1 s, N va al próximo momento raro, +/- cambia la velocidad.
## Capturas sin jugar: godot --path . res://tests/ai_replay.tscn -- <partida.json> events <prefijo> [máx por tipo]
##                     godot --path . res://tests/ai_replay.tscn -- <partida.json> at:12.5,40 <prefijo>
## En cada captura se ve el último segundo y medio de recorrido de cada pelotita, su velocidad,
## los tiros en vuelo y lo que decidió la IA.

const TRAIL_S := 1.5
const EL_COLORS := [Color(1.0, 0.42, 0.2), Color(0.3, 0.62, 1.0), Color(0.72, 0.5, 0.28), Color(0.72, 0.95, 0.9)]
const EL_NAMES := ["Fuego", "Agua", "Tierra", "Aire"]
const NOTABLE := ["pared", "tiro_facil", "quieta", "defensa", "esquive_embestida"]

var rec: Dictionary = {}
var frames: Array = []
var events: Array = []
var idx := 0
var playing := true
var speed := 1.0
var focus: Dictionary = {}
var _acc := 0.0
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var a := OS.get_cmdline_user_args()
	var f := FileAccess.open(a[0], FileAccess.READ)
	rec = JSON.parse_string(f.get_as_text())
	frames = rec.frames
	events = rec.events
	if a.size() > 1:
		var prefix: String = a[2] if a.size() > 2 else "user://replay"
		var per_type := int(a[3]) if a.size() > 3 else 3
		await _capture_mode(a[1], prefix, per_type)
		get_tree().quit()


func _capture_mode(mode: String, prefix: String, per_type: int) -> void:
	var picks: Array = []
	if mode.begins_with("at:"):
		for s in mode.substr(3).split(","):
			var pick := {"t": float(s), "who": -1, "type": ""}
			for e in events:
				if str(e.type) in NOTABLE and absf(float(e.t) - float(s)) < 0.05:
					pick = e
					break
			picks.append(pick)
	else:
		var seen := {}
		for e in events:
			var key := "%d_%s" % [int(e.who), str(e.type)]
			if int(seen.get(key, 0)) >= per_type:
				continue
			seen[key] = int(seen.get(key, 0)) + 1
			picks.append(e)
	var lines := []
	for i in picks.size():
		var e: Dictionary = picks[i]
		focus = e
		idx = _frame_at(float(e.t))
		queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		var path := "%s_%02d_%s.png" % [prefix, i, str(e.type) if str(e.type) != "" else "t%d" % int(float(e.t))]
		get_viewport().get_texture().get_image().save_png(path)
		lines.append("%s\t%s" % [path.get_file(), _describe(e)])
		print("[AiReplay] ", path, "  ", _describe(e))
	var idxf := FileAccess.open(prefix + "_indice.txt", FileAccess.WRITE)
	idxf.store_string("\n".join(lines) + "\n")
	idxf.close()


func _frame_at(t: float) -> int:
	var lo := 0
	var hi := frames.size() - 1
	while lo < hi:
		var mid := (lo + hi) / 2
		if float(frames[mid].t) < t:
			lo = mid + 1
		else:
			hi = mid
	return clampi(lo, 0, frames.size() - 1)


func _process(delta: float) -> void:
	if not OS.get_cmdline_user_args().size() == 1:
		return
	if playing:
		_acc += delta * speed
		var dt: float = rec.meta.dt
		while _acc >= dt and idx < frames.size() - 1:
			_acc -= dt
			idx += 1
		focus = {}
		var t := float(frames[idx].t)
		for e in events:
			if str(e.type) in NOTABLE and absf(float(e.t) - t) < 0.8:
				focus = e
		queue_redraw()


func _unhandled_input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed:
		return
	var t := float(frames[idx].t)
	match ev.keycode:
		KEY_SPACE:
			playing = not playing
		KEY_RIGHT:
			idx = _frame_at(t + 1.0)
		KEY_LEFT:
			idx = _frame_at(t - 1.0)
		KEY_N:
			for e in events:
				if str(e.type) in NOTABLE and float(e.t) > t + 0.1:
					idx = _frame_at(float(e.t) - 1.0)
					break
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			speed = minf(speed * 2.0, 8.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			speed = maxf(speed * 0.5, 0.125)
	queue_redraw()


func _who(k: int) -> String:
	if k == 0:
		return "Tu lado (IA de prueba)"
	return "Rival %s" % str(rec.meta.rival_name)


func _describe(e: Dictionary) -> String:
	var who := _who(int(e.who)) if int(e.who) >= 0 else ""
	match str(e.type):
		"pared":
			var wall := "un obstáculo" if str(e.get("against", "")) == "obstaculo" else "la pared"
			match str(e.cause):
				"esquive":
					return "%s: esquivó con la Embestida y se estrelló contra %s (-%d de vida)" % [who, wall, int(e.dmg)]
				"su_embestida":
					return "%s: te embistió, falló y se estrelló contra %s (-%d de vida)" % [who, wall, int(e.dmg)]
				"empujada":
					return "%s: la empujaron contra %s (-%d de vida)" % [who, wall, int(e.dmg)]
				_:
					return "%s: se chocó sola contra %s (-%d de vida)" % [who, wall, int(e.dmg)]
		"tiro_facil":
			return "%s: le pegó un tiro que venía hace %.1f s y no lo esquivó (-%d de vida)" % [who, float(e.age), int(e.dmg)]
		"quieta":
			return "%s: quedó casi quieta más de 1,5 s" % who
		"defensa":
			return "%s: chocó un tiro que no llegaba a esquivar con uno suyo" % who
		"esquive_embestida":
			return "%s: esquivó un tiro con la Embestida" % who
	return "Segundo %.1f" % float(e.t)


func _draw() -> void:
	if frames.is_empty():
		return
	var fr: Dictionary = frames[idx]
	var t := float(fr.t)
	draw_rect(Rect2(Vector2.ZERO, GameRules.VIEWPORT_SIZE), Color(0.07, 0.08, 0.13))
	var rect := GameRules.arena_rect_at(int(fr.s))
	draw_rect(rect, Color(0.12, 0.14, 0.22))
	draw_rect(rect, Color(0.75, 0.8, 0.95), false, GameRules.WALL_THICKNESS * 0.5)
	var hot: Array = rec.meta.get("hot", [])
	for i in fr.ob.size():
		var c: Array = fr.ob[i]
		var is_hot: bool = i < hot.size() and bool(hot[i])
		draw_circle(Vector2(c[0], c[1]), float(c[2]), Color(0.85, 0.35, 0.2) if is_hot else Color(0.42, 0.45, 0.55))
	var els: Array = rec.meta.elements
	# Recorrido de los últimos segundos.
	var start := _frame_at(t - TRAIL_S)
	for k in 2:
		var pts := PackedVector2Array()
		for j in range(start, idx + 1):
			pts.append(Vector2(frames[j].p[k][0], frames[j].p[k][1]))
		if pts.size() > 1:
			var col: Color = EL_COLORS[int(els[k])]
			col.a = 0.55
			draw_polyline(pts, col, 4.0, true)
			for j in range(0, pts.size(), 6):
				draw_circle(pts[j], 3.0, col)
	# Tiros y campos.
	for q in fr.pr:
		var pos := Vector2(q[2], q[3])
		var col: Color = EL_COLORS[clampi(int(q[7]), 0, 3)]
		var r := 9.0 * float(q[5])
		if float(q[6]) > 0.0 and str(q[4]) in ["mine", "vortex", "puddle"]:
			var ring := col
			ring.a = 0.35
			draw_arc(pos, float(q[6]), 0, TAU, 40, ring, 2.0)
		draw_circle(pos, maxf(r, 5.0), col)
		draw_arc(pos, maxf(r, 5.0) + 3.0, 0, TAU, 20, Color(1, 1, 1, 0.8) if int(q[1]) == 1 else Color(1, 0.9, 0.3, 0.8), 2.0)
	# Pelotitas.
	for k in 2:
		var p: Array = fr.p[k]
		var pos := Vector2(p[0], p[1])
		var vel := Vector2(p[2], p[3])
		var col: Color = EL_COLORS[int(els[k])]
		draw_circle(pos, GameRules.PLAYER_COLLISION_RADIUS, col)
		draw_arc(pos, GameRules.PLAYER_COLLISION_RADIUS + 3.0, 0, TAU, 32, Color(1, 0.9, 0.3) if k == 0 else Color(1, 1, 1), 3.0)
		if vel.length() > 5.0:
			_arrow(pos, pos + vel * 0.35, Color(1, 1, 1, 0.85))
		var label := ("TU LADO" if k == 0 else str(rec.meta.rival_name).to_upper()) + "  %d/%d" % [int(p[4]), int(p[5])]
		_text(pos + Vector2(-60, -46), label, 20, Color(1, 1, 1))
		# Lo que decidió en el último medio segundo.
		var act := ""
		for j in range(_frame_at(t - 0.5), idx + 1):
			if str(frames[j].p[k][6]) != "":
				act = str(frames[j].p[k][6])
		if act != "":
			_text(pos + Vector2(-60, 56), _act_name(act), 18, Color(1, 0.85, 0.4))
		if bool(p[7]):
			_text(pos + Vector2(-60, 78), "ve un tiro difícil", 16, Color(1, 0.5, 0.5))
	# Momento marcado.
	if not focus.is_empty() and int(focus.get("who", -1)) >= 0:
		var k := int(focus.who)
		var pos := Vector2(fr.p[k][0], fr.p[k][1])
		draw_arc(pos, 62.0, 0, TAU, 48, Color(1, 0.25, 0.25), 5.0)
	# Encabezado.
	var m: Dictionary = rec.meta
	_text(Vector2(30, 40), "%s (%s, nivel de juego %.2f, %s)  contra  tu lado (%s, %.2f)   campo: %s" % [m.rival_name, EL_NAMES[int(els[1])], float(m.rival_skill), m.rival_style, EL_NAMES[int(els[0])], float(m.player_skill), m.field], 22, Color(0.9, 0.92, 1))
	_text(Vector2(30, 70), "Segundo %.1f de %.0f" % [t, float(m.get("duration", 0.0))], 20, Color(0.75, 0.8, 0.95))
	if not focus.is_empty():
		_text(Vector2(30, GameRules.VIEWPORT_SIZE.y - 30), _describe(focus), 26, Color(1, 0.55, 0.5))


func _act_name(a: String) -> String:
	if a.begins_with("attack:"):
		return "dispara " + a.substr(7)
	return {"defend": "choca tu tiro", "dash_dodge": "esquiva con Embestida", "dash_charge": "te embiste"}.get(a, a)


func _arrow(a: Vector2, b: Vector2, c: Color) -> void:
	draw_line(a, b, c, 3.0, true)
	var d := (b - a).normalized()
	draw_line(b, b - d.rotated(0.5) * 14.0, c, 3.0, true)
	draw_line(b, b - d.rotated(-0.5) * 14.0, c, 3.0, true)


func _text(p: Vector2, s: String, size: int, c: Color) -> void:
	draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
