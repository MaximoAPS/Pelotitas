extends Node
## Simula duelos completos IA contra IA (sin pantalla) para verificar que el combate termina,
## que los 3 ataques se usan y que nadie queda trabado.
## Uso: godot --headless --path . --fixed-fps 60 res://tests/bot_match.tscn -- [partidas]

var matches_total: int = 4
var skill: float = 0.7
var results: Array = []
var _match_index: int = 0
var _arena: Node = null
var _elapsed: float = 0.0
var _ended: bool = false
var _winner: int = -2
var _uses := [0, 0, 0, 0]
var _seen: Dictionary = {}
## Con "kits" como 3er argumento, cada partida usa los kits de los rivales del torneo.
var use_kits: bool = false
## Con "mirror": mismas stats, mismo estilo y kit inicial; recorre los 12 cruces de elementos
## (cada uno de los dos lados) y al final muestra victorias por elemento. Sirve para balance.
var mirror: bool = false
var _wins_by_el := [0, 0, 0, 0]
var _games_by_el := [0, 0, 0, 0]
var _el_pair := [0, 0]
var _by_skill: Dictionary = {}


func _ready() -> void:
	# Roster aparte: los tests no tocan la partida guardada de verdad.
	Progression.roster_path = "user://test_roster.cfg"
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		matches_total = int(args[0])
	if args.size() > 1:
		skill = float(args[1])
	if args.size() > 2:
		use_kits = args[2] == "kits"
		mirror = args[2] == "mirror"
	Game.duel_ended.connect(func(w): _ended = true; _winner = w)
	_start_match()


func _start_match() -> void:
	_ended = false
	_winner = -2
	_elapsed = 0.0
	Game.current_state = Game.GameState.MAIN_MENU
	var el_a := _match_index % 4
	var el_b := (_match_index + 1 + _match_index / 4) % 4
	Game.match_config = {"bot_skill": skill, "bot_style": ["balanced", "brawler", "sniper"][_match_index % 3], "bot_element": el_b, "bot_name": "B"}
	var kit_a := {}
	if mirror:
		var pairs := []
		for a in 4:
			for b in 4:
				if a != b:
					pairs.append([a, b])
		var pr: Array = pairs[_match_index % pairs.size()]
		el_a = pr[0]
		el_b = pr[1]
		Game.match_config.bot_element = el_b
		Game.match_config.bot_style = "balanced"
	_el_pair = [el_a, el_b]
	if use_kits:
		var ia := (_match_index * 2) % Campaign.count()
		var ib := (_match_index * 2 + 1) % Campaign.count()
		el_a = int(Campaign.rival(ia).element)
		el_b = int(Campaign.rival(ib).element)
		kit_a = Campaign.rival_kit(ia)
		Game.match_config.bot_element = el_b
		Game.match_config.bot_kit = Campaign.rival_kit(ib)
		Game.match_config.bot_stats = Campaign.rival_stats(ib)
	Game.start_duel(DueloPorVida.new())
	_arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(_arena)
	var p1: Player = _arena.get_node("Players/Player1")
	p1.set_meta("is_dummy", true)
	p1.brain = BotBrain.new(skill, "balanced" if mirror else ["sniper", "balanced", "brawler"][_match_index % 3])
	_arena._setup_loadout(p1, el_a, {"kit": kit_a} if use_kits else {})
	print("[BotMatch] Partida %d: %s vs %s" % [_match_index + 1, GameRules.element_label(el_a), GameRules.element_label(el_b)])


func _physics_process(delta: float) -> void:
	if _arena == null:
		return
	_elapsed += delta
	for p in _arena.get_node("Players").get_children():
		if p is Player and p.loadout:
			for i in p.loadout.usable_abilities.size():
				var ab = p.loadout.usable_abilities[i]
				if ab and ab.last_use_time > 0.0 and _seen.get(ab.get_instance_id(), -1.0) != ab.last_use_time:
					_seen[ab.get_instance_id()] = ab.last_use_time
					_uses[i] += 1
					_by_skill[ab.ability_id] = int(_by_skill.get(ab.ability_id, 0)) + 1
	if _ended or _elapsed > GameRules.MATCH_DURATION + 10.0:
		var hp := []
		for p in _arena.get_node("Players").get_children():
			if p is Player:
				hp.append(p.current_health)
		print("[BotMatch]   fin a los %.1fs, ganador=%d, vida final=%s" % [_elapsed, _winner, hp])
		results.append({"t": _elapsed, "winner": _winner, "ended": _ended})
		_games_by_el[_el_pair[0]] += 1
		_games_by_el[_el_pair[1]] += 1
		if _winner == 0:
			_wins_by_el[_el_pair[0]] += 1
		elif _winner == 1:
			_wins_by_el[_el_pair[1]] += 1
		_arena.queue_free()
		_arena = null
		_match_index += 1
		if _match_index >= matches_total:
			_finish()
		else:
			call_deferred("_start_match")


func _finish() -> void:
	var failures := 0
	for r in results:
		if not r.ended:
			failures += 1
	print("[BotMatch] Daño por fuente: %s" % [Player.damage_stats])
	var total_t := 0.0
	for r in results:
		total_t += r.t
	print("[BotMatch] Duración media: %.1fs" % (total_t / maxf(results.size(), 1)))
	print("[BotMatch] Usos por botón (1, 2, 3, Embestida): %s" % [_uses])
	print("[BotMatch] Usos por habilidad: %s" % [_by_skill])
	for el in 4:
		print("[BotMatch] %s: %d de %d ganadas" % [GameRules.element_label(el), _wins_by_el[el], _games_by_el[el]])
	# El botón 3 empieza vacío en los kits iniciales; se exige el 1, el 2 y la Embestida.
	if _uses[0] == 0 or _uses[1] == 0 or _uses[3] == 0:
		failures += 1
		print("[BotMatch] FAIL: algún botón nunca se usó")
	print("[BotMatch] Done. %d partidas, fallas: %d" % [results.size(), failures])
	get_tree().quit(1 if failures > 0 else 0)
