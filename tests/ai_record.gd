extends Node
## Graba partidas IA contra IA, sin ventana, para revisar qué hace la IA.
## Uso: godot --headless --path . --fixed-fps 60 res://tests/ai_record.tscn -- <carpeta> <rival> <nivel> <skill_jugador> <N> [semilla]
## skill_jugador = -1 usa el mismo nivel de juego que el rival.
## Cada partida queda en <carpeta>/r<rival>_<i>.json con:
##   meta: quién peleó, campo y kits
##   frames: a 30 por segundo, posición, velocidad, vida y decisión de cada pelotita, tiros y obstáculos
##   events: momentos raros (choques contra pared, tiros fáciles que no esquivó, quedarse quieta) y defensas
##   stats: resumen por pelotita
## PROBE_PLAYER_AI=legacy usa la IA anterior del lado del jugador.

const SAMPLE_EVERY := 2           # 60 cuadros por segundo → guarda 30 por segundo
const EASY_SHOT_AGE := 0.9        # un tiro que viajó más que esto antes de pegar se podía esquivar
const STILL_SPEED := 40.0
const STILL_TIME := 1.5
const NEAR_WALL := 90.0
const CAUSE_WINDOW := 0.6

var out_dir := "user://replays"
var rival := 0
var level := 1
var pskill := -1.0
var n := 1
var seed_base := 0
var _i := 0
var _arena: Node = null
var _t := 0.0
var _frame := 0
var _ended := false
var _winner := -2
var _rec: Dictionary = {}
var _players: Array = []
var _prev_dmg: Array = []
var _proj_born: Dictionary = {}     # instance id → [tiempo en que apareció, dueño]
var _prev_proj: Dictionary = {}     # instance id → [x, y, dueño] del cuadro anterior
var _still_t: Array = [0.0, 0.0]
var _still_flagged: Array = [false, false]
var _last_hit_by_foe: Array = [-99.0, -99.0]
var _last_charge: Array = [-99.0, -99.0]
var _last_dodge: Array = [-99.0, -99.0]
var _stats: Array = []


func _ready() -> void:
	Progression.roster_path = "user://test_roster_record.cfg"
	var a := OS.get_cmdline_user_args()
	out_dir = a[0]
	rival = int(a[1]); level = int(a[2]); pskill = float(a[3]); n = int(a[4])
	seed_base = int(a[5]) if a.size() > 5 else 1
	if pskill < 0.0:
		pskill = float(Campaign.rival(rival).skill)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.duel_ended.connect(func(w): _ended = true; _winner = w)
	_start()


func _make_player() -> Dictionary:
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	var d := Progression.create_pelotita("probe")
	Progression.selected_id = "probe"
	for k in level - 1:
		Progression._level_up("probe")
	var el := int(d.dominant_element)
	var shot := SkillCatalog.shot_id(el)
	var sp: String = SkillCatalog.STARTER_SPECIAL[el]
	var pas := SkillCatalog.passive_for(sp)
	for id in [shot, sp, pas, shot, sp]:
		Progression.upgrade_skill("probe", id)
	d.kit = {"loadout": [shot, sp, ""], "passive": pas if Progression.skill_rank(d, pas) > 0 else ""}
	d["campaign"] = {"beaten": rival}
	return d


func _start() -> void:
	seed(seed_base * 1000 + _i)
	_ended = false
	_winner = -2
	_t = 0.0
	_frame = 0
	_proj_born = {}
	_prev_proj = {}
	_still_t = [0.0, 0.0]
	_still_flagged = [false, false]
	_last_hit_by_foe = [-99.0, -99.0]
	_last_charge = [-99.0, -99.0]
	_last_dodge = [-99.0, -99.0]
	var d := _make_player()
	Game.current_state = Game.GameState.MAIN_MENU
	Game.match_config = Campaign.match_config(rival, d)
	Game.start_duel(DueloPorVida.new())
	_arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(_arena)
	var p1: Player = _arena.get_node("Players/Player1")
	p1.set_meta("is_dummy", true)
	var r := Campaign.rival(rival)
	if OS.get_environment("PROBE_PLAYER_AI") == "legacy":
		p1.brain = LegacyBotBrain.new(pskill, "balanced")
	else:
		p1.brain = BotBrain.new(pskill, "balanced")
	_players = [p1]
	for p in _arena.get_node("Players").get_children():
		if p != p1 and p is Player:
			p.brain = BotBrain.new(float(r.skill), str(r.style))
			_players.append(p)
	_prev_dmg = [{}, {}]
	_stats = []
	for k in 2:
		_stats.append({"near_wall_s": 0.0, "dist_sum": 0.0, "samples": 0, "fired": 0, "defends": 0,
			"dash_dodges": 0, "charges": 0, "wall_self": 0, "wall_dodge": 0, "wall_charge": 0, "wall_pushed": 0,
			"easy_shots_taken": 0, "shots_taken": 0, "still_spells": 0, "dmg_by": {}})
	var kits := []
	for p in _players:
		var ids := []
		if p.loadout:
			for ab in p.loadout.usable_abilities:
				ids.append(str(ab.ui_icon) if ab else "")
		kits.append(ids)
	_rec = {
		"meta": {"rival": rival, "rival_name": str(r.name), "rival_skill": float(r.skill), "rival_style": str(r.style),
			"player_level": level, "player_skill": pskill, "player_ai": "legacy" if OS.get_environment("PROBE_PLAYER_AI") == "legacy" else "nueva",
			"field": str(Game.match_config.get("field", "")), "elements": [int(_players[0].elemento), int(_players[1].elemento)],
			"kits": kits, "dt": float(SAMPLE_EVERY) / 60.0, "hot": _arena._hot_flags() if _arena.has_method("_hot_flags") else []},
		"frames": [], "events": [],
	}


func _event(who: int, type: String, detail: Dictionary) -> void:
	var e := {"t": snappedf(_t, 0.01), "who": who, "type": type}
	e.merge(detail)
	_rec.events.append(e)


func _physics_process(delta: float) -> void:
	if _arena == null:
		return
	_t += delta
	_frame += 1
	if _ended or _t >= GameRules.MATCH_DURATION + 10.0:
		_finish()
		return
	if Game.controls_locked:
		return
	var shrink: int = Game.active_mode.shrink_steps if Game.active_mode else 0
	var rect := GameRules.arena_rect_at(shrink).grow(-GameRules.WALL_THICKNESS - GameRules.PLAYER_COLLISION_RADIUS)
	# Proyectiles vivos ahora.
	var now_proj := {}
	for node in get_tree().get_nodes_in_group("projectiles"):
		if not node is Projectile or node.is_queued_for_deletion():
			continue
		var pr: Projectile = node
		var id := pr.get_instance_id()
		var owner := _players.find(pr.source_player)
		if not _proj_born.has(id):
			_proj_born[id] = [_t, owner]
		now_proj[id] = [pr.global_position.x, pr.global_position.y, owner, pr]
	for k in _players.size():
		var p: Player = _players[k]
		var foe: Player = _players[1 - k]
		var st: Dictionary = _stats[k]
		var b = p.brain
		var act: String = b.last_action if b and "last_action" in b else ""
		if act != "":
			if act.begins_with("attack"):
				st.fired += 1
			elif act == "defend":
				st.defends += 1
				_event(k, "defensa", {"x": p.global_position.x, "y": p.global_position.y})
			elif act == "dash_dodge":
				st.dash_dodges += 1
				_last_dodge[k] = _t
				_event(k, "esquive_embestida", {})
			elif act == "dash_charge":
				st.charges += 1
				_last_charge[k] = _t
		# Daño nuevo, por fuente.
		var cur: Dictionary = p.damage_taken_by
		for src in cur:
			var add := int(cur[src]) - int(_prev_dmg[k].get(src, 0))
			if add <= 0:
				continue
			st.dmg_by[src] = int(st.dmg_by.get(src, 0)) + add
			if src == "wall":
				var cause := "sola"
				if _t - _last_dodge[k] < CAUSE_WINDOW:
					cause = "esquive"
				elif _t - _last_charge[k] < CAUSE_WINDOW:
					cause = "su_embestida"
				elif _t - _last_hit_by_foe[k] < CAUSE_WINDOW:
					cause = "empujada"
				st["wall_" + {"sola": "self", "esquive": "dodge", "su_embestida": "charge", "empujada": "pushed"}[cause]] += 1
				# Contra el borde o contra un obstáculo.
				var against := "borde"
				var pp0 := p.global_position
				var bd := minf(minf(pp0.x - rect.position.x, rect.end.x - pp0.x), minf(pp0.y - rect.position.y, rect.end.y - pp0.y))
				if _arena.has_method("obstacles"):
					for c in _arena.obstacles():
						if pp0.distance_to(Vector2(c.x, c.y)) - c.z - GameRules.PLAYER_COLLISION_RADIUS < bd:
							against = "obstaculo"
				_event(k, "pared", {"cause": cause, "against": against, "dmg": add, "speed": snappedf(p.last_wall_collision_speed if p.last_wall_collision_speed > 0.0 else p.velocity.length(), 1.0),
					"x": p.global_position.x, "y": p.global_position.y})
			else:
				_last_hit_by_foe[k] = _t
				if src.begins_with("shot") or src.begins_with("fireball") or src.begins_with("wave"):
					st.shots_taken += 1
					# El tiro que le pegó: el del rival más cercano en el cuadro anterior.
					var best_id := -1
					var best_d := 180.0
					for id in _prev_proj:
						var q: Array = _prev_proj[id]
						if int(q[2]) != 1 - k:
							continue
						var dd := p.global_position.distance_to(Vector2(q[0], q[1]))
						if dd < best_d:
							best_d = dd
							best_id = id
					if best_id >= 0:
						var age: float = _t - float(_proj_born[best_id][0])
						if age >= EASY_SHOT_AGE:
							st.easy_shots_taken += 1
							_event(k, "tiro_facil", {"age": snappedf(age, 0.01), "src": src, "dmg": add, "saw_hard": b.saw_hard if b and "saw_hard" in b else false,
								"x": p.global_position.x, "y": p.global_position.y})
		_prev_dmg[k] = cur.duplicate()
		# Quieta mucho tiempo.
		if p.velocity.length() < STILL_SPEED:
			_still_t[k] += delta
			if _still_t[k] >= STILL_TIME and not _still_flagged[k]:
				_still_flagged[k] = true
				st.still_spells += 1
				_event(k, "quieta", {"x": p.global_position.x, "y": p.global_position.y})
		else:
			_still_t[k] = 0.0
			_still_flagged[k] = false
		# Pegada a la pared.
		var pp := p.global_position
		var wd := minf(minf(pp.x - rect.position.x, rect.end.x - pp.x), minf(pp.y - rect.position.y, rect.end.y - pp.y))
		if wd < NEAR_WALL:
			st.near_wall_s += delta
		st.dist_sum += pp.distance_to(foe.global_position)
		st.samples += 1
	_prev_proj = {}
	for id in now_proj:
		_prev_proj[id] = now_proj[id]
	# Cuadro grabado.
	if _frame % SAMPLE_EVERY == 0:
		var fp := []
		for p in _players:
			var b = p.brain
			fp.append([snappedf(p.global_position.x, 0.1), snappedf(p.global_position.y, 0.1),
				snappedf(p.velocity.x, 1.0), snappedf(p.velocity.y, 1.0), p.current_health, p.max_health,
				b.last_action if b and "last_action" in b else "", b.saw_hard if b and "saw_hard" in b else false])
		var fr := []
		for id in now_proj:
			var pr: Projectile = now_proj[id][3]
			var tag: String = pr.look if pr.look != "" else (pr.field if pr.field != "" else ["shot", "fireball", "wave"][pr.kind])
			fr.append([id % 100000, int(now_proj[id][2]), snappedf(pr.global_position.x, 0.1), snappedf(pr.global_position.y, 0.1),
				tag, snappedf(pr.size_mult, 0.01), snappedf(pr.field_radius if pr.field != "" else pr.aoe_radius, 1.0), int(pr.shot_element)])
		var ob := []
		if _arena.has_method("obstacles"):
			for c in _arena.obstacles():
				ob.append([snappedf(c.x, 0.1), snappedf(c.y, 0.1), c.z])
		_rec.frames.append({"t": snappedf(_t, 0.01), "s": shrink, "p": fp, "pr": fr, "ob": ob})


func _finish() -> void:
	var p1: Player = _players[0]
	var who := "empate"
	if _ended and _winner >= 0:
		who = "jugador" if _winner == p1.get_combat_id() else "rival"
	_rec.meta["winner"] = who
	_rec.meta["duration"] = snappedf(_t, 0.1)
	_rec.meta["hp_end"] = [_players[0].current_health, _players[1].current_health]
	for st in _stats:
		st["mean_dist"] = snappedf(st.dist_sum / maxf(float(st.samples), 1.0), 1.0)
		st["near_wall_pct"] = snappedf(100.0 * st.near_wall_s / maxf(_t, 0.01), 0.1)
		st.erase("dist_sum")
		st.erase("samples")
		st.near_wall_s = snappedf(st.near_wall_s, 0.1)
	_rec["stats"] = _stats
	var path := "%s/r%d_%d.json" % [out_dir, rival, _i]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(_rec))
	f.close()
	var counts := {}
	for e in _rec.events:
		var key := "%s:%s" % ["J" if int(e.who) == 0 else "R", e.type]
		counts[key] = int(counts.get(key, 0)) + 1
	print("[AiRecord] %s ganó=%s t=%.0fs eventos=%s" % [path, who, _t, counts])
	_arena.queue_free()
	_arena = null
	_i += 1
	if _i >= n:
		get_tree().quit(0)
	else:
		call_deferred("_start")
