extends Node
## Duelos IA contra IA (sin pantalla) para comparar extras de vida y masa.
## Mismo elemento, stats, estilo y nivel de juego en los dos lados; solo cambia el extra.
## Cada partida alterna de qué lado va cada configuración.
## Uso: godot --headless --path . --fixed-fps 60 res://tests/stat_duel.tscn -- N skill hpA,masaA hpB,masaB [especialA especialB]
## Con especiales, los dos son de Aire con disparo + Embestida + esa activa (por ejemplo rafaga vendaval).

var matches_total: int = 40
var skill: float = 0.7
var cfg_a := Vector2.ZERO  # x = vida extra, y = masa extra
var cfg_b := Vector2.ZERO
var _match_index: int = 0
var _arena: Node = null
var _elapsed: float = 0.0
var _ended: bool = false
var _winner: int = -2
var _a_side: int = 0
var wins_a: int = 0
var wins_b: int = 0
var draws: int = 0
var total_t: float = 0.0
## Por lado (0 = A, 1 = B): daño de pared recibido, choques con daño, suma de velocidades, daño total recibido.
var wall_dmg := [0, 0]
var wall_hits := [0, 0]
var wall_speed := [0.0, 0.0]
var dmg_total := [0, 0]
var _ps: Array[Player] = []
var special_a: String = ""
var special_b: String = ""
var dmg_by_source := [{}, {}]


func _parse(s: String) -> Vector2:
	var parts := s.split(",")
	return Vector2(float(parts[0]), float(parts[1]))


func _ready() -> void:
	Progression.roster_path = "user://test_roster_stat.cfg"
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	# Por defecto, las reglas del juego; STAT_PUSH_MASS=0 o STAT_SHOT_MASS=0 las apagan.
	GameRules.push_scales_with_mass = OS.get_environment("STAT_PUSH_MASS") != "0"
	GameRules.shot_mass_scales_with_owner = OS.get_environment("STAT_SHOT_MASS") != "0"
	var args := OS.get_cmdline_user_args()
	matches_total = int(args[0])
	skill = float(args[1])
	cfg_a = _parse(args[2])
	cfg_b = _parse(args[3])
	if args.size() >= 6:
		special_a = args[4]
		special_b = args[5]
	Game.duel_ended.connect(func(w): _ended = true; _winner = w)
	_start_match()


func _apply(p: Player, c: Vector2) -> void:
	if OS.has_environment("STAT_BASE_MASA"):
		p.masa = float(OS.get_environment("STAT_BASE_MASA"))
	if OS.has_environment("STAT_ATK"):
		p.ataque = int(OS.get_environment("STAT_ATK"))
		p.defensa = int(OS.get_environment("STAT_DEF"))
		p.velocidad = float(OS.get_environment("STAT_VEL"))
	p.max_health += int(c.x)
	p.current_health = p.max_health
	p.masa += c.y


func _start_match() -> void:
	_ended = false
	_winner = -2
	_elapsed = 0.0
	Game.current_state = Game.GameState.MAIN_MENU
	var el := (_match_index / 2) % 4
	if not special_a.is_empty():
		el = SkillCatalog.element_of(special_a)
	_a_side = _match_index % 2
	Game.match_config = {"bot_skill": skill, "bot_style": "balanced", "bot_element": el, "bot_name": "B"}
	Game.start_duel(DueloPorVida.new())
	_arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(_arena)
	var p1: Player = _arena.get_node("Players/Player1")
	p1.set_meta("is_dummy", true)
	p1.brain = BotBrain.new(skill, "balanced")
	_arena._setup_loadout(p1, el, {})
	var ps: Array[Player] = []
	for p in _arena.get_node("Players").get_children():
		if p is Player:
			ps.append(p)
	if not special_a.is_empty():
		for i in 2:
			var sp := special_a if i == _a_side else special_b
			_arena._setup_loadout(ps[i], el, {"kit": {"loadout": [SkillCatalog.shot_id(el), SkillCatalog.DASH_ID, sp]}})
	_apply(ps[_a_side], cfg_a)
	_apply(ps[1 - _a_side], cfg_b)
	_ps = [ps[_a_side], ps[1 - _a_side]]


func _physics_process(delta: float) -> void:
	if _arena == null:
		return
	_elapsed += delta
	if _ended or _elapsed > GameRules.MATCH_DURATION + 10.0:
		total_t += _elapsed
		for i in 2:
			var p: Player = _ps[i]
			wall_dmg[i] += int(p.damage_taken_by.get("wall", 0))
			wall_hits[i] += p.wall_hits
			wall_speed[i] += p.wall_speed_sum
			for k in p.damage_taken_by:
				dmg_total[i] += int(p.damage_taken_by[k])
				dmg_by_source[i][k] = int(dmg_by_source[i].get(k, 0)) + int(p.damage_taken_by[k])
		if not _ended or _winner < 0:
			draws += 1
		elif _winner == _a_side:
			wins_a += 1
		else:
			wins_b += 1
		_arena.queue_free()
		_arena = null
		_match_index += 1
		if _match_index >= matches_total:
			print("[StatDuel] RESULT A=%s B=%s n=%d winsA=%d winsB=%d draws=%d avg_t=%.1f" % [cfg_a, cfg_b, matches_total, wins_a, wins_b, draws, total_t / matches_total])
			for i in 2:
				print("[StatDuel] SIDE %s wall_dmg=%d wall_hits=%d avg_wall_speed=%.1f dmg_taken=%d" % ["AB"[i], wall_dmg[i], wall_hits[i], wall_speed[i] / maxf(wall_hits[i], 1), dmg_total[i]])
				print("[StatDuel] SIDE %s dmg_by_source=%s" % ["AB"[i], dmg_by_source[i]])
			get_tree().quit(0)
		else:
			call_deferred("_start_match")
