extends Node
## Headless logic tests. Run:
## Godot --headless --path C:\dev\Pelotitas res://tests/logic_tests.tscn

const DueloPorVidaScript = preload("res://scripts/modes/duelo_por_vida.gd")
const PelotitaDataScript = preload("res://scripts/progression/pelotita_data.gd")
const LoadoutScript = preload("res://scripts/abilities/loadout.gd")
const BallBodyScript = preload("res://scripts/combat/ball_body.gd")


func _ready() -> void:
	# Roster aparte: los tests no tocan la partida guardada de verdad.
	Progression.roster_path = "user://test_roster.cfg"
	Progression.pelotitas_data = {}
	Progression.selected_id = ""
	Progression.ensure_roster()
	print("[LogicTests] Starting...")
	var failures: Array[String] = []
	_test_damage_formula(failures)
	_test_xp_formula(failures)
	_test_win_xp(failures)
	_test_spawn_positions(failures)
	_test_affinity_and_create(failures)
	_test_pelotita_data_shape(failures)
	_test_loadout_slots(failures)
	_test_press_buffer(failures)
	_test_wave_geometry(failures)
	_test_geometric_mean(failures)
	_test_mode_registry_autoload(failures)
	_test_element_enums(failures)
	_test_level_up_xp(failures)
	_test_accel_time(failures)
	_test_speed_friction(failures)
	_test_room_code(failures)
	_test_wall_and_shots(failures)
	_test_ranks(failures)
	_test_skill_tree_and_kit(failures)
	_test_campaign(failures)
	_test_fields(failures)
	_test_stat_passive(failures)
	_test_i18n(failures)
	print("[LogicTests] Done. Failures: %d" % failures.size())
	for f in failures:
		print("  FAIL: %s" % f)
	get_tree().quit(1 if failures.size() > 0 else 0)


func _test_damage_formula(failures: Array[String]) -> void:
	var cases := [
		{"atk": 10, "def": 5, "expected": 8},
		{"atk": 15, "def": 8, "expected": 11},
		{"atk": 1, "def": 100, "expected": 1},
		{"atk": 60, "def": 40, "expected": 40},
	]
	for c in cases:
		var got = GameRules.compute_combat_damage(c.atk, c.def)
		if got != c.expected:
			failures.append("damage atk=%s def=%s got=%s expected=%s" % [c.atk, c.def, got, c.expected])


func _test_xp_formula(failures: Array[String]) -> void:
	for level in range(1, 11):
		var implemented = Progression._calculate_exp_for_level(level)
		var expected = GameRules.xp_required_for_level(level)
		if implemented != expected:
			failures.append("xp level %s implemented=%s expected=%s" % [level, implemented, expected])


func _test_win_xp(failures: Array[String]) -> void:
	if not Progression.has_method("calculate_win_xp"):
		failures.append("Progression.calculate_win_xp missing")
		return
	if Progression.calculate_win_xp(5, 5) != 25:
		failures.append("win xp same level")
	if Progression.calculate_win_xp(5, 6) != 30:
		failures.append("win xp +1 level")
	if Progression.calculate_win_xp(5, 13) != 65:
		failures.append("win xp cap")
	if Progression.calculate_win_xp(5, 1) != 5:
		failures.append("win xp min")


func _test_spawn_positions(failures: Array[String]) -> void:
	var mode = DueloPorVidaScript.new()
	var spawns = mode.get_spawn_positions()
	var expected = GameRules.duel_spawn_positions()
	if spawns[0] != expected[0] or spawns[1] != expected[1]:
		failures.append("spawn positions mode=%s,%s expected=%s,%s" % [spawns[0], spawns[1], expected[0], expected[1]])
	var rect := GameRules.arena_rect()
	if not rect.has_point(spawns[0]) or not rect.has_point(spawns[1]):
		failures.append("spawn outside arena rect")
	if not is_equal_approx(GameRules.ARENA_SCALE, 0.75):
		failures.append("ARENA_SCALE should be 0.75 (25 percent smaller)")
	if not is_equal_approx(GameRules.arena_size().x, 1440.0):
		failures.append("arena width should be 1440")


func _test_affinity_and_create(failures: Array[String]) -> void:
	seed(1)
	var bad_sum := 0
	var missing_stats := false
	for i in range(40):
		var data = Progression.create_pelotita("t_%d" % i)
		var total := 0
		for w in data.affinity_weights.values():
			total += int(w)
		if total != 100:
			bad_sum += 1
		if not data.has("ataque") or not data.has("defensa") or not data.has("velocidad"):
			missing_stats = true
		var hp_hit := int(data.get("bonus_hp", 0)) == GameRules.LEVELUP_HP
		var masa_hit := is_equal_approx(float(data.masa), GameRules.DEFAULT_MASA + GameRules.LEVELUP_MASA)
		if hp_hit == masa_hit:
			failures.append("create vitality should pick HP xor masa")
			break
		for key in ["ataque", "defensa", "velocidad"]:
			var v := float(data.get(key, 0))
			if v < 50.0 or v > 60.0:
				failures.append("create_pelotita %s out of 50-60: %s" % [key, v])
				break
	if missing_stats:
		failures.append("create_pelotita missing combate stats (ataque/defensa/velocidad)")
	if bad_sum > 0:
		failures.append("affinity sum != 100 in %d/40 rolls" % bad_sum)


func _test_pelotita_data_shape(failures: Array[String]) -> void:
	var typed = PelotitaDataScript.create_new("typed_1")
	var roundtrip = PelotitaDataScript.from_dict(typed.to_dict())
	if typed.pelotita_id != roundtrip.pelotita_id:
		failures.append("PelotitaData roundtrip id mismatch")


func _test_loadout_slots(failures: Array[String]) -> void:
	var loadout = LoadoutScript.new()
	if LoadoutScript.MAX_USABLE_ABILITIES != 4 or LoadoutScript.DASH_SLOT != 3 or LoadoutScript.MAX_PASSIVE_ABILITIES != 1:
		failures.append("loadout slot constants drifted")
	if SkillCatalog.DASH_SLOT != LoadoutScript.DASH_SLOT:
		failures.append("dash slot differs between catalog and loadout")
	if loadout.usable_abilities.size() != 4:
		failures.append("loadout usable array size %d" % loadout.usable_abilities.size())
	if loadout.equip_usable(null, 4):
		failures.append("loadout accepted invalid slot 4")


## Habilidad de mentira: solo cuenta cuántas veces salió y hacia dónde.
class CountingAbility extends UsableAbility:
	var fired: int = 0
	var last_aim: Vector2 = Vector2.ZERO

	func execute(_caster, aim_direction: Vector2) -> void:
		fired += 1
		last_aim = aim_direction


## Botón anticipado: el toque de último momento sale una vez; el temprano se pierde.
func _test_press_buffer(failures: Array[String]) -> void:
	var real_clock := Game.clock
	var real_lock := Game.controls_locked
	Game.controls_locked = false
	Game.clock = 100.0
	var p := Player.new()
	var loadout = LoadoutScript.new()
	var shot := CountingAbility.new()
	shot.cooldown = 1.0
	var dash := CountingAbility.new()
	dash.cooldown = 3.0
	loadout.equip_usable(shot, 0)
	loadout.equip_usable(dash, LoadoutScript.DASH_SLOT)
	p.set_loadout(loadout)

	if not p.press_ability(0, Vector2.RIGHT) or shot.fired != 1:
		failures.append("press buffer: a ready ability must fire at once")
	# Demasiado temprano (faltan 0,5 s): se pierde, como antes.
	Game.clock = 100.5
	p.press_ability(0, Vector2.UP)
	Game.clock = 101.01
	p._fire_pending_press()
	if shot.fired != 1:
		failures.append("press buffer: an early press must be dropped")
	# A tiempo (faltan 0,05 s): espera, y sale una sola vez con su dirección.
	p.press_ability(0, Vector2.RIGHT)
	Game.clock = 101.96
	p.press_ability(0, Vector2.DOWN)
	p.press_ability(0, Vector2.DOWN)
	p._fire_pending_press()
	if shot.fired != 2:
		failures.append("press buffer: fired before the cooldown ended")
	Game.clock = 102.02
	p._fire_pending_press()
	p._fire_pending_press()
	if shot.fired != 3 or shot.last_aim != Vector2.DOWN:
		failures.append("press buffer: expected one shot down, got %d %s" % [shot.fired, shot.last_aim])
	Game.clock = 103.5
	p._fire_pending_press()
	if shot.fired != 3:
		failures.append("press buffer: the kept press fired twice")
	# Un toque nuevo que sale de una no deja el guardado para después.
	p.press_ability(0, Vector2.RIGHT)
	Game.clock = 104.45
	p.press_ability(0, Vector2.UP)
	Game.clock = 104.51
	p.press_ability(0, Vector2.LEFT)
	Game.clock = 105.6
	p._fire_pending_press()
	if shot.fired != 5 or shot.last_aim != Vector2.LEFT:
		failures.append("press buffer: a direct press must replace the kept one")
	# Pausa y bloqueo (fin de duelo, sin vida) lo olvidan.
	p.press_ability(0, Vector2.RIGHT)
	Game.clock = 106.55
	p.press_ability(0, Vector2.RIGHT)
	p.notification(Node.NOTIFICATION_PAUSED)
	Game.clock = 106.7
	p._fire_pending_press()
	if shot.fired != 6:
		failures.append("press buffer: a pause must drop the kept press")
	p.press_ability(0, Vector2.RIGHT)
	Game.clock = 107.65
	p.press_ability(0, Vector2.RIGHT)
	Game.controls_locked = true
	p._handle_input(0.0)
	Game.controls_locked = false
	Game.clock = 107.8
	p._fire_pending_press()
	if shot.fired != 7:
		failures.append("press buffer: locked controls must drop the kept press")
	# La IA usa el loadout directo: para ella un toque temprano se sigue perdiendo.
	loadout.use_ability(LoadoutScript.DASH_SLOT, Vector2.RIGHT)
	Game.clock = 110.75
	loadout.use_ability(LoadoutScript.DASH_SLOT, Vector2.RIGHT)
	Game.clock = 111.0
	p._fire_pending_press()
	if dash.fired != 1:
		failures.append("press buffer: use_ability() must not keep presses")
	Game.clock = real_clock
	Game.controls_locked = real_lock
	loadout.free()
	p.free()


func _test_geometric_mean(failures: Array[String]) -> void:
	var g = pow(1.5 * 0.75, 0.5)
	if abs((1.5 / g) / (0.75 / g) - 2.0) > 0.001:
		failures.append("geometric mean ratio not 2.0")
	# GDD: SPD 60 vs 50 → ~1.095 / 0.913 m/s → ~219 / 183 px/s
	var gdd_g = GameRules.geometric_mean([60.0, 50.0])
	var a_ms = GameRules.speed_m_s_from_stat(60.0, gdd_g)
	var b_ms = GameRules.speed_m_s_from_stat(50.0, gdd_g)
	if abs(a_ms - 1.095445) > 0.001:
		failures.append("GDD SPD 60 m/s got=%s" % a_ms)
	if abs(b_ms - 0.912871) > 0.001:
		failures.append("GDD SPD 50 m/s got=%s" % b_ms)
	if abs(a_ms * GameRules.PIXELS_PER_METER - 219.089) > 0.5:
		failures.append("GDD SPD 60 px/s got=%s" % (a_ms * GameRules.PIXELS_PER_METER))
	if abs(b_ms * GameRules.PIXELS_PER_METER - 182.574) > 0.5:
		failures.append("GDD SPD 50 px/s got=%s" % (b_ms * GameRules.PIXELS_PER_METER))


func _test_mode_registry_autoload(failures: Array[String]) -> void:
	if get_tree().root.get_node_or_null("ModeRegistry") == null:
		failures.append("ModeRegistry is not an autoload")


func _test_element_enums(failures: Array[String]) -> void:
	var same := (
		int(Progression.Element.FUEGO) == 0
		and int(BallBodyScript.Elemento.FUEGO) == 0
		and int(PelotitaDataScript.Elemento.FUEGO) == 0
		and int(Progression.Element.AIRE) == int(BallBodyScript.Elemento.AIRE)
	)
	if not same:
		failures.append("Element enums drifted across types")


func _test_level_up_xp(failures: Array[String]) -> void:
	var id := "level_probe"
	var data = Progression.create_pelotita(id)
	var before_hp := int(data.get("bonus_hp", 0))
	var before_masa := float(data.masa)
	var need = Progression.xp_required_for_level(data.level + 1)
	Progression.grant_experience(id, need)
	var after = Progression.pelotitas_data[id]
	if after.level != 2:
		failures.append("grant_experience did not level 1->2")
	if after.experience != 0:
		failures.append("level-up did not consume XP threshold")
	var hp_up := int(after.get("bonus_hp", 0)) == before_hp + GameRules.LEVELUP_HP
	var masa_up := is_equal_approx(float(after.masa), before_masa + GameRules.LEVELUP_MASA)
	if hp_up == masa_up:
		failures.append("level-up vitality should pick HP xor masa")
	Progression.reset_pelotita(id)
	var reset = Progression.pelotitas_data[id]
	if int(reset.level) != 1:
		failures.append("reset_pelotita should return to level 1")
	if int(reset.get("experience", -1)) != 0:
		failures.append("reset_pelotita should clear XP")
	if reset.get("learned_skills", []).size() != 1:
		failures.append("reset_pelotita should leave 1 dominant shot")
	if Progression.pelotitas_data.size() > Progression.ROSTER_CAP:
		failures.append("roster cap: reset should keep at most ROSTER_CAP pelotitas")


func _test_accel_time(failures: Array[String]) -> void:
	if not is_equal_approx(GameRules.ACCEL_TIME_TO_MAX, 0.6):
		failures.append("ACCEL_TIME_TO_MAX should be 0.6s")
	if not is_equal_approx(GameRules.acceleration_for(300.0), 500.0):
		failures.append("acceleration_for(300) should be 500 px/s^2")
	if not is_equal_approx(GameRules.OVERSPEED_SLOWDOWN_TIME, 1.5):
		failures.append("OVERSPEED_SLOWDOWN_TIME should be 1.5s")
	if not is_equal_approx(GameRules.overspeed_decel(300.0), 200.0):
		failures.append("overspeed_decel(300) should be 200 px/s^2")
	if not is_equal_approx(GameRules.ELASTIC_RESTITUTION, 1.0):
		failures.append("ELASTIC_RESTITUTION should be 1.0 (no energy gain)")


func _test_speed_friction(failures: Array[String]) -> void:
	var a_pad := 200.0
	var vmax := 300.0
	if not is_equal_approx(GameRules.speed_friction(150.0, vmax, a_pad), 0.0):
		failures.append("friction at 50% vmax should be 0")
	if not is_equal_approx(GameRules.speed_friction(vmax, vmax, a_pad), 0.0):
		failures.append("friction at vmax should be 0")
	if not is_equal_approx(GameRules.speed_friction(600.0, vmax, a_pad), 400.0):
		failures.append("friction at 2x vmax should be 2*pad_accel")
	var half := GameRules.compose_drive_accel(Vector2(150, 0), Vector2.RIGHT, vmax, a_pad)
	if not half.is_equal_approx(Vector2(a_pad, 0)):
		failures.append("below vmax: a should be pad only, got %s" % half)
	var over_forward := GameRules.compose_drive_accel(Vector2(400, 0), Vector2.RIGHT, vmax, a_pad)
	if over_forward.x > 0.001:
		failures.append("v>vmax pad along v: parallel must be 0, got %s" % over_forward)
	var double_forward := GameRules.compose_drive_accel(Vector2(600, 0), Vector2.RIGHT, vmax, a_pad)
	if not is_equal_approx(double_forward.x, -a_pad):
		failures.append("2x vmax pad along v: net should be -a_pad, got %s" % double_forward.x)
	var double_side := GameRules.compose_drive_accel(Vector2(600, 0), Vector2(0, 1), vmax, a_pad)
	if not is_equal_approx(double_side.x, -2.0 * a_pad) or not is_equal_approx(double_side.y, a_pad):
		failures.append("2x vmax pad perp: want (-2a, a), got %s" % double_side)


func _test_room_code(failures: Array[String]) -> void:
	if Net.normalize_code(" 12-3 45 ") != "12345":
		failures.append("normalize_code should keep only digits")
	if not Net.is_valid_code("01234"):
		failures.append("01234 should be a valid room code")
	if Net.is_valid_code("1234") or Net.is_valid_code("12a45"):
		failures.append("short or non-digit codes should be invalid")
	if Net.join_room("12") != ERR_INVALID_PARAMETER:
		failures.append("join_room with a short code should fail before connecting")


func _test_wall_and_shots(failures: Array[String]) -> void:
	if GameRules.compute_wall_damage(200.0) != 3:
		failures.append("wall damage 200px/s masa1 should be 3 (+50% vs old 2)")
	if GameRules.compute_wall_damage(100.0) != 0:
		failures.append("wall damage at threshold should be 0")
	if GameRules.compute_wall_damage(200.0, 5) != 6:
		failures.append("wall damage after 5 shrinks should double")
	if GameRules.shrink_steps_for_time(0.0) != 0 or GameRules.shrink_steps_for_time(29.9) != 0:
		failures.append("no shrink before 30s")
	if GameRules.shrink_steps_for_time(30.0) != 1:
		failures.append("first shrink at 30s")
	if GameRules.shrink_steps_for_time(150.0) != 5 or GameRules.shrink_steps_for_time(180.0) != 5:
		failures.append("shrink should cap at 5 steps / 2:30")
	if not is_equal_approx(GameRules.arena_area_frac(5), 0.5):
		failures.append("5 shrinks should leave half area")
	if not is_equal_approx(GameRules.wall_damage_scale(5), 2.0):
		failures.append("5 shrinks should double wall damage scale")
	if GameRules.max_health_from_bonus(0) != 100:
		failures.append("base HP should be 100")
	if GameRules.max_health_from_bonus(GameRules.LEVELUP_HP * 10) != 200:
		failures.append("10 HP rolls should double life to 200")
	if not is_equal_approx(GameRules.DEFAULT_MASA + GameRules.LEVELUP_MASA * 10.0, 5.0):
		failures.append("10 masa rolls should take mass to 5")
	if not is_equal_approx(GameRules.mass_push_factor(1.0, 1.0), 1.0):
		failures.append("equal masses should push with factor 1")
	if not (GameRules.mass_push_factor(3.0, 1.0) > 1.0 and GameRules.mass_push_factor(3.0, 1.0) < 2.0):
		failures.append("heavier pusher should push more, capped at double")
	if not (GameRules.mass_push_factor(1.0, 3.0) < 1.0 and GameRules.mass_push_factor(1.0, 3.0) > 0.0):
		failures.append("lighter pusher should push less")
	if GameRules.shot_speed_mult(3) <= GameRules.shot_speed_mult(0):
		failures.append("viento should be faster than fuego")
	if not is_equal_approx(GameRules.shot_speed_mult(0), 1.5):
		failures.append("default shot speed should be 1.5 vmax")
	if not is_equal_approx(GameRules.shot_speed_mult(3), 2.25):
		failures.append("viento shot speed should be 2.25 vmax")
	if GameRules.shot_damage_for(0) != 30:
		failures.append("fuego D should be 30")
	if GameRules.shot_damage_for(1) != 20:
		failures.append("non-fuego D should be 20")
	if not is_equal_approx(GameRules.shot_masa_for(2), 1.5):
		failures.append("tierra masa should be 1.5")
	if not is_equal_approx(GameRules.shot_masa_for(0), 1.0):
		failures.append("non-tierra masa should be 1")
	if not is_equal_approx(GameRules.shot_steer_frac(1), 0.1):
		failures.append("agua steer frac should be 0.1")
	if GameRules.shot_steer_frac(0) != 0.0:
		failures.append("fuego should not steer")
	var steered := GameRules.steer_shot_velocity(Vector2(100, 0), Vector2(0, 50), 0.1, 0.1)
	if steered.y <= 0.0:
		failures.append("agua steer should add perpendicular toward target")
	if abs(steered.length() - 100.0) > 0.01:
		failures.append("steer must keep speed, got %s" % steered.length())
	if GameRules.shot_speed_px(200.0, 0) != 300.0:
		failures.append("1.5*200 vmax should be 300")
	if GameRules.shot_speed_px(200.0, 3) != 450.0:
		failures.append("2.25*200 vmax should be 450")
	var swap := GameRules.elastic_deltas(Vector2(-10, 0), 1.0, Vector2(10, 0), 1.0, Vector2.RIGHT, 1.0, 0.0)
	if not swap.a.is_equal_approx(Vector2(20, 0)) or not swap.b.is_equal_approx(Vector2(-20, 0)):
		failures.append("equal-mass elastic should swap, got %s %s" % [swap.a, swap.b])
	var still := Vector2.ZERO
	var fire_hit := GameRules.elastic_deltas(still, 1.0, Vector2(300, 0), 1.0, Vector2.RIGHT)
	var earth_hit := GameRules.elastic_deltas(still, 1.0, Vector2(300, 0), 1.5, Vector2.RIGHT)
	if earth_hit.a.length() <= fire_hit.a.length():
		failures.append("heavier shot should push player more")
	var wind_hit := GameRules.elastic_deltas(still, 1.0, Vector2(450, 0), 1.0, Vector2.RIGHT)
	if wind_hit.a.length() <= fire_hit.a.length():
		failures.append("faster viento should push more than fuego")
	# D=20, ATK=DEF=50, m=M → 20. El elemento del jugador no entra.
	if GameRules.compute_shot_damage(20, 50, 50, 1.0, 1.0) != 20:
		failures.append("neutral shot D20 atk=def should be 20")
	if GameRules.compute_shot_damage(20, 60, 40, 1.0, 1.0) != 30:
		failures.append("D*ATK/DEF 20*60/40 should be 30")
	if GameRules.compute_shot_damage(20, 50, 50, 0.5, 1.0) != 10:
		failures.append("half remaining mass should deal half damage")
	if GameRules.shot_mass_advantage(1, 0) != 2.0:
		failures.append("agua vs fuego shot-vs-shot should be ×2")
	if GameRules.shot_mass_advantage(1, 0) == 2.0 and GameRules.compute_shot_damage(20, 50, 50, 1.0, 1.0) != 20:
		failures.append("player hit must ignore elemental advantage")
	var even := GameRules.resolve_shot_masses(1.0, 0, 1.0, 0)
	if not is_equal_approx(float(even.a), 0.0) or not is_equal_approx(float(even.b), 0.0):
		failures.append("equal same-element shots should annihilate")
	var heavier := GameRules.resolve_shot_masses(5.0, 0, 3.0, 0)
	if not is_equal_approx(float(heavier.a), 2.0) or not is_equal_approx(float(heavier.b), 0.0):
		failures.append("5 vs 3 same element should leave 2")
	# Agua 3 vs Fuego 4: agua ×2 → 6-4=2, revert /2 → 1
	var wet := GameRules.resolve_shot_masses(3.0, 1, 4.0, 0)
	if not is_equal_approx(float(wet.a), 1.0) or not is_equal_approx(float(wet.b), 0.0):
		failures.append("agua 3 vs fuego 4 should leave agua 1, got %s/%s" % [wet.a, wet.b])
	if GameRules.dominant_element({0: 40, 1: 20, 2: 20, 3: 20}) != 0:
		failures.append("dominant element should be fuego")
	if GameRules.max_health_from_bonus(10) != 110:
		failures.append("hp with +10 bonus should be 110")
	var created = Progression.create_pelotita("shot_probe")
	if created.learned_skills.size() != 1:
		failures.append("new pelotita should auto-learn 1 dominant shot")
	if created.learned_skills[0] != GameRules.basic_shot_id(int(created.dominant_element)):
		failures.append("learned shot should match dominant element")


func _test_ranks(failures: Array[String]) -> void:
	var dmg := [GameRules.shot_damage_for(0, 1), GameRules.shot_damage_for(0, 2), GameRules.shot_damage_for(0, 3)]
	if dmg != [25, 30, 35]:
		failures.append("fuego shot damage by rank should be 25/30/35, got %s" % [dmg])
	if not is_equal_approx(GameRules.shot_masa_for(2, 1), 1.25) or not is_equal_approx(GameRules.shot_masa_for(2, 3), 1.75):
		failures.append("tierra shot masa by rank should be 1.25..1.75")
	if not is_equal_approx(GameRules.shot_speed_mult(3, 1), 2.0) or not is_equal_approx(GameRules.shot_speed_mult(3, 3), 2.5):
		failures.append("viento speed mult by rank should be 2.0..2.5")
	if not is_equal_approx(GameRules.shot_steer_frac(1, 1), 0.07) or not is_equal_approx(GameRules.shot_steer_frac(1, 3), 0.13):
		failures.append("agua steer by rank should be 0.07..0.13")
	if GameRules.shot_damage_for(1, 3) != GameRules.SHOT_DAMAGE_BASE:
		failures.append("non-fire shot damage must not scale with rank")
	if not is_equal_approx(GameRules.rank_power(3), 1.4) or not is_equal_approx(GameRules.rank_cooldown_mult(3), 0.8):
		failures.append("rank 3 should be x1.4 power and x0.8 cooldown")
	var ab: UsableAbility = SkillCatalog.load_ability("bola_de_fuego")
	ab.rank = 3
	ab.cd_mult = 0.85
	if not is_equal_approx(ab.effective_cooldown(), ab.cooldown * 0.8 * 0.85):
		failures.append("effective_cooldown should combine rank and passive")


func _test_skill_tree_and_kit(failures: Array[String]) -> void:
	for id in SkillCatalog.SKILLS:
		if SkillCatalog.load_ability(id) == null:
			failures.append("skill %s has no loadable resource" % id)
		elif SkillCatalog.load_ability(id).ability_id != id:
			failures.append("skill %s resource ability_id mismatch" % id)
		var u: Dictionary = SkillCatalog.info(id).get("unlock", {})
		if not u.is_empty() and not SkillCatalog.has(str(u.id)):
			failures.append("skill %s unlocks from unknown %s" % [id, u.id])
	var usables := 0
	var passives := 0
	for id in SkillCatalog.SKILLS:
		usables += 1 if SkillCatalog.type_of(id) == "usable" else 0
		passives += 1 if SkillCatalog.type_of(id) == "passive" else 0
	if usables != 14 or passives != 12:
		failures.append("expected 13 elemental usables (Charco is the extra one) + Embestida and 12 passives, got %d/%d" % [usables, passives])
	var id := "kit_probe"
	var prev_sel := Progression.selected_id
	var data: Dictionary = Progression.create_pelotita(id)
	Progression.selected_id = id
	var el := int(data.dominant_element)
	var kit := Progression.kit_of(data)
	if kit.loadout != [SkillCatalog.shot_id(el), SkillCatalog.STARTER_SPECIAL[el], ""] or int(kit.dash_rank) != 1:
		failures.append("new pelotita kit should be shot + starter special + empty, Embestida apart: %s" % [kit])
	var second: String = SkillCatalog.tree(el).filter(func(s): return SkillCatalog.type_of(s) == "usable" and s != SkillCatalog.STARTER_SPECIAL[el])[0]
	if Progression.upgrade_block_reason(data, second).is_empty():
		failures.append("tier 2 usable should be locked until shot rank 2")
	data.skill_points[el] = 3
	if not Progression.upgrade_skill(id, SkillCatalog.shot_id(el)):
		failures.append("should rank up shot with a point")
	if not Progression.upgrade_skill(id, second):
		failures.append("tier 2 usable should unlock after shot rank 2")
	if Progression.skill_rank(data, second) != 1 or int(data.skill_points[el]) != 1:
		failures.append("learning should set rank 1 and spend 1 point")
	if not Progression.equip_skill(id, second, 1):
		failures.append("should equip learned usable in slot 2")
	kit = Progression.kit_of(data)
	if kit.loadout[1] != second or kit.loadout[2] != SkillCatalog.STARTER_SPECIAL[el]:
		failures.append("equip should place usable in button 2: %s" % [kit.loadout])
	Progression.equip_skill(id, second, 2)
	kit = Progression.kit_of(data)
	if kit.loadout[2] != second or kit.loadout[1] != SkillCatalog.STARTER_SPECIAL[el]:
		failures.append("equipping into the other usable slot should swap: %s" % [kit.loadout])
	if not Progression.equip_skill(id, second, 0):
		failures.append("any button should accept a usable")
	kit = Progression.kit_of(data)
	if kit.loadout[0] != second or kit.loadout[2] != SkillCatalog.shot_id(el):
		failures.append("moving a skill to button 1 should swap with the shot: %s" % [kit.loadout])
	if Progression.equip_skill(id, SkillCatalog.DASH_ID, 0) or SkillCatalog.DASH_ID in Progression.kit_of(data).loadout:
		failures.append("the Embestida has its own button and can't go in buttons 1-3")
	# Un kit guardado con la Embestida en un botón la saca y usa otra habilidad aprendida.
	var old := SkillCatalog.sanitize_kit({"loadout": ["disparo_tierra_basico", "embestida", "temblor"],
		"ranks": {"disparo_tierra_basico": 2, "embestida": 3, "temblor": 1, "roca": 1}}, 2)
	if old.loadout != ["disparo_tierra_basico", "roca", "temblor"] or int(old.dash_rank) != 3:
		failures.append("old kit with the Embestida should migrate: %s" % [old])
	var bad := SkillCatalog.sanitize_kit({"loadout": ["ola", "nope", "ola"], "passive": "embestida"}, 2)
	var uniq := {}
	for s in bad.loadout:
		uniq[s] = true
	if bad.loadout[0] != "ola" or uniq.size() != 3 or "nope" in bad.loadout or not bad.passive.is_empty():
		failures.append("sanitize_kit should repair bad kits: %s" % [bad])
	# Habilidades que cambiaron de nombre: rango y botón pasan a la nueva.
	var renamed := {"dominant_element": 3, "ranks": {"disparo_viento_basico": 2, "rafaga": 3, "vendaval": 1},
		"kit": {"loadout": ["disparo_viento_basico", "rafaga", "vendaval"], "passive": ""}}
	Progression._fill_defaults(renamed)
	if int(renamed.ranks.get("corriente", 0)) != 3 or renamed.ranks.has("rafaga") or renamed.kit.loadout != ["disparo_viento_basico", "corriente", "remolino"]:
		failures.append("renamed skills should migrate: %s" % [renamed])
	# Muro de Fuego salió: pasa a Estallido; si ya tenía Estallido, ese botón queda libre.
	var fire := {"dominant_element": 0, "ranks": {"disparo_fuego_basico": 2, "muro_de_fuego": 2, "estallido": 1},
		"kit": {"loadout": ["disparo_fuego_basico", "estallido", "muro_de_fuego"], "passive": ""}}
	Progression._fill_defaults(fire)
	if int(fire.ranks.get("estallido", 0)) != 2 or fire.ranks.has("muro_de_fuego") or fire.kit.loadout != ["disparo_fuego_basico", "estallido", ""]:
		failures.append("muro_de_fuego should migrate to estallido: %s" % [fire])
	Progression.pelotitas_data.erase(id)
	Progression.selected_id = prev_sel if Progression.pelotitas_data.has(prev_sel) else ""
	Progression.ensure_roster()


func _test_campaign(failures: Array[String]) -> void:
	if Campaign.count() != 18 or Campaign.cup_end(1) != 10:
		failures.append("campaign should have 10 + 8 rivals")
	for i in Campaign.count():
		if not ArenaLayout.has(Campaign.field_of(i)):
			failures.append("rival %d has unknown field %s" % [i, Campaign.field_of(i)])
		if Campaign.cup_of(i) == 2:
			var r2 := Campaign.rival(i)
			if int(r2.rank) != 3 or str(r2.passive).is_empty() or not r2.has("element2"):
				failures.append("cup 2 rival %d should be mixed, rank 3, with passive" % i)
			if float(r2.skill) <= float(Campaign.rival(9).skill):
				failures.append("cup 2 rival %d should be smarter than Tormenta" % i)
	for i in Campaign.count():
		var kit := Campaign.rival_kit(i)
		var clean := SkillCatalog.sanitize_kit(kit, int(Campaign.rival(i).element))
		if clean.loadout != kit.loadout or clean.passive != kit.passive:
			failures.append("rival %d kit invalid: %s" % [i, kit])
	var data := {"level": 1, "campaign": {"beaten": 0}}
	if Campaign.is_unlocked(data, 1):
		failures.append("rival 2 should start locked")
	var bonus := Campaign.record_win(data, 0)
	if bonus != Campaign.first_win_bonus(0) or Campaign.beaten(data) != 1:
		failures.append("first win should give bonus and advance")
	if Campaign.record_win(data, 0) != 0:
		failures.append("repeat win should not give bonus")
	var cfg := Campaign.match_config(1, data)
	if int(cfg.bot_level) != int(Campaign.rival(1).level) or not cfg.has("bot_kit"):
		failures.append("match_config should carry level and kit")
	if not Campaign.is_cup_final(9) or not Campaign.is_cup_final(17) or Campaign.is_cup_final(10):
		failures.append("cup finals should be Tormenta and Tifon")
	if Campaign.first_win_bonus(10) != 100 or Campaign.first_win_bonus(17) != 240:
		failures.append("cup 2 first-win bonus should be 100 + 20 per place")
	if str(Campaign.match_config(9, {"level": 7}).get("field", "")) != "pilares":
		failures.append("match_config should carry the field")
	var mid := {"level": 9, "campaign": {"beaten": 12}}
	if Campaign.record_win(mid, 3) != Campaign.REPLAY_WIN_BONUS or Campaign.record_win(mid, 10) != 0:
		failures.append("replay bonus should follow each cup")
	if int(Campaign.match_config(10, mid).bot_level) != 7:
		failures.append("cup 2 rivals should not scale before cup 2 is won")
	var done := {"level": 9, "campaign": {"beaten": 10}}
	if int(Campaign.rival_stats(0, 9, true).level) != 9:
		failures.append("after the tournament rivals should scale to player level")
	if Campaign.record_win(done, 3) != Campaign.REPLAY_WIN_BONUS:
		failures.append("after the tournament each win should add the replay bonus")
	if GameRules.xp_required_for_level(2) != 125 or GameRules.xp_required_for_level(10) != 745:
		failures.append("xp curve should grow x1.25 per level (125 to 745)")
	if GameRules.XP_LOSS != 10:
		failures.append("a loss should give 10 XP")
	var prev := 0
	for i in Campaign.count():
		var lv := int(Campaign.rival(i).level)
		if lv < prev:
			failures.append("rival levels should not go down (%d)" % i)
		prev = lv


func _test_fields(failures: Array[String]) -> void:
	var center := Vector2(960, 540)
	var half := Vector2(509, 286) - Vector2(20, 20)
	for id in ArenaLayout.FIELDS:
		for t in [0.0, 3.3, 7.1, 11.9]:
			var cs: Array = ArenaLayout.circles(id, center, t)
			for c in cs:
				var off := Vector2(c.x, c.y) - center
				if absf(off.x) + c.z > half.x or absf(off.y) + c.z > half.y:
					failures.append("field %s obstacle out of shrunk arena at t=%.1f: %s" % [id, t, c])
				for sp in [Vector2(-495, 0), Vector2(495, 0)]:
					if (off - sp).length() < c.z + 40.0:
						failures.append("field %s obstacle on a spawn: %s" % [id, c])
	if ArenaLayout.has_moving("pilares") or not ArenaLayout.has_moving("movil"):
		failures.append("only moving fields should move")
	var m0: Array = ArenaLayout.circles("movil", center, 0.0)
	var m1: Array = ArenaLayout.circles("movil", center, 2.0)
	if m0[0] == m1[0]:
		failures.append("orbiters should move over time")
	if not GameRules.line_blocked(center + Vector2(-200, 0), center + Vector2(200, 0), [Vector3(center.x, center.y, 60)]):
		failures.append("line_blocked should accept Vector3 obstacles")
	if GameRules.line_blocked(center + Vector2(-200, 80), center + Vector2(200, 80), [Vector3(center.x, center.y, 20)]):
		failures.append("line_blocked should use each obstacle radius")


func _test_stat_passive(failures: Array[String]) -> void:
	var p := Player.new()
	p.ataque = 60
	p.defensa = 50
	p.masa = 1.0
	var pas: PassiveAbility = SkillCatalog.load_ability("p_raices")
	pas.apply(p)
	if not is_equal_approx(p.masa, 1.3):
		failures.append("Raíces should give +30%% masa, got %s" % p.masa)
	pas.remove(p)
	if not is_equal_approx(p.masa, 1.0) or not p.mods.is_empty():
		failures.append("removing passive should restore masa and clear mods")
	var asc: PassiveAbility = SkillCatalog.load_ability("p_ascuas")
	asc.apply(p)
	if p.ataque != 66 or not is_equal_approx(p.mod("atk"), 1.1):
		failures.append("Ascuas should give +10%% attack, got %d" % p.ataque)
	p.free()


func _test_i18n(failures: Array[String]) -> void:
	var before := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	if tr("Torneo") != "Tournament":
		failures.append("en: Torneo should be Tournament, got %s" % tr("Torneo"))
	if SkillCatalog.display_name("ola") != "Wave":
		failures.append("en: skill name not translated: %s" % SkillCatalog.display_name("ola"))
	if GameRules.element_label(0) != "Fire":
		failures.append("en: element label not translated: %s" % GameRules.element_label(0))
	if tr("Nivel %d · %s") % [3, "Fire"] != "Level 3 · Fire":
		failures.append("en: formatted text not translated")
	if Campaign.match_config(0, {"level": 1}).get("bot_name") != "Spark":
		failures.append("en: rival name not translated")
	TranslationServer.set_locale("es")
	if tr("Torneo") != "Torneo" or GameRules.element_label(0) != "Fuego":
		failures.append("es should show the Spanish text")
	TranslationServer.set_locale(before)


func _test_wave_geometry(failures: Array[String]) -> void:
	var pil: Array = [Vector2(100, 0)]
	if not GameRules.line_blocked(Vector2.ZERO, Vector2(200, 0), pil, 50.0):
		failures.append("a pillar in the middle should block the line")
	if GameRules.line_blocked(Vector2.ZERO, Vector2(200, 100), pil, 30.0):
		failures.append("a line passing beside the pillar should not be blocked")
	if GameRules.line_blocked(Vector2.ZERO, Vector2(40, 0), pil, 50.0):
		failures.append("a pillar beyond the target should not block")
	if GameRules.ring_sector(Vector2.RIGHT) != 0 or GameRules.ring_sector(Vector2.LEFT) != GameRules.RING_SECTORS / 2:
		failures.append("ring_sector should map right to 0 and left to the middle")
