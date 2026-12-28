extends Node
## Torneo IA contra IA: tu pelotita (nivel dado, puntos gastados en su elemento) contra un rival del torneo.
## Uso: godot --headless --path . --fixed-fps 60 res://tests/campaign_probe.tscn -- N rival nivel skill_jugador
## skill_jugador = -1 usa el mismo nivel de juego que el rival.
## PROBE_PLAYER_AI=legacy y PROBE_RIVAL_AI=legacy usan la IA anterior en cada lado.

var n := 20
var rival := 0
var level := 1
var pskill := -1.0
var _i := 0
var _arena: Node = null
var _t := 0.0
var _ended := false
var _winner := -2
var wins := 0
var losses := 0
var draws := 0
var hp_left := 0


func _ready() -> void:
	if OS.get_environment("PROBE_ACCEL_TIME") != "":
		GameRules.ACCEL_TIME_TO_MAX = float(OS.get_environment("PROBE_ACCEL_TIME"))
	Progression.roster_path = "user://test_roster_campaign.cfg"
	var a := OS.get_cmdline_user_args()
	n = int(a[0]); rival = int(a[1]); level = int(a[2]); pskill = float(a[3])
	if pskill < 0.0:
		pskill = float(Campaign.rival(rival).skill)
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
	var plan := [shot, sp, pas, shot, sp]
	for id in plan:
		Progression.upgrade_skill("probe", id)
	d.kit = {"loadout": [shot, sp, ""], "passive": pas if Progression.skill_rank(d, pas) > 0 else ""}
	if OS.get_environment("PROBE_PLAYER_2SP") == "1":
		var other := ""
		for id in SkillCatalog.tree(el):
			if SkillCatalog.type_of(id) == "usable" and id != sp:
				other = id
				break
		d.ranks[other] = 1
		d.kit.loadout[1] = other
	d["campaign"] = {"beaten": rival}
	return d


func _start() -> void:
	_ended = false
	_winner = -2
	_t = 0.0
	var d := _make_player()
	Game.current_state = Game.GameState.MAIN_MENU
	Game.match_config = Campaign.match_config(rival, d)
	if OS.get_environment("PROBE_RIVAL_EASE") != "":
		Game.match_config.bot_skill = float(Game.match_config.bot_skill) * float(OS.get_environment("PROBE_RIVAL_EASE"))
	var mc: Dictionary = Game.match_config
	if OS.has_environment("PROBE_RANK"):
		for id in mc.bot_kit.ranks:
			mc.bot_kit.ranks[id] = int(OS.get_environment("PROBE_RANK"))
	if OS.has_environment("PROBE_FIELD"):
		mc.field = OS.get_environment("PROBE_FIELD")
	if OS.get_environment("PROBE_NOPASSIVE") == "1":
		mc.bot_kit.passive = ""
	if OS.has_environment("PROBE_HP_FRAC"):
		mc.bot_stats.bonus_hp = int(mc.bot_stats.bonus_hp * float(OS.get_environment("PROBE_HP_FRAC")))
	Game.start_duel(DueloPorVida.new())
	_arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(_arena)
	var p1: Player = _arena.get_node("Players/Player1")
	p1.set_meta("is_dummy", true)
	# PROBE_PLAYER_AI / PROBE_RIVAL_AI = legacy usa la IA anterior (para comparar la dificultad).
	p1.brain = _brain(OS.get_environment("PROBE_PLAYER_AI"), pskill, "balanced")
	for p in _arena.get_node("Players").get_children():
		if p != p1 and p is Player:
			var r := Campaign.rival(rival)
			p.brain = _brain(OS.get_environment("PROBE_RIVAL_AI"), float(r.skill), str(r.style))


func _brain(kind: String, skill: float, style: String):
	if kind == "legacy":
		return LegacyBotBrain.new(skill, style)
	return BotBrain.new(skill, style)


func _physics_process(delta: float) -> void:
	if _arena == null:
		return
	_t += delta
	if not _ended and _t < GameRules.MATCH_DURATION + 10.0:
		return
	var p1: Player = _arena.get_node("Players/Player1")
	if not _ended or _winner < 0:
		draws += 1
	elif _winner == p1.get_combat_id():
		wins += 1
		hp_left += p1.current_health
	else:
		losses += 1
	_arena.queue_free()
	_arena = null
	_i += 1
	if _i >= n:
		print("[CampProbe] RESULT rival=%d nivel=%d skill=%.2f n=%d wins=%d losses=%d draws=%d" % [rival, level, pskill, n, wins, losses, draws])
		get_tree().quit(0)
	else:
		call_deferred("_start")
