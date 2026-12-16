extends Node
## Campos: los obstáculos que giran se mueven, y tocar uno que quema saca vida.
## Uso: godot --headless --path . --fixed-fps 60 res://tests/field_probe.tscn

var _arena: Node = null
var _t := 0.0
var _phase := 0
var _hp0 := 0
var _pos0: Array = []


func _ready() -> void:
	Progression.roster_path = "user://test_roster_field.cfg"
	Game.current_state = Game.GameState.MAIN_MENU
	Game.match_config = {"field": "movil_peligroso", "bot_skill": 0.0, "bot_element": 0}
	Game.start_duel(DueloPorVida.new())
	_arena = load("res://scenes/duel/arena_duelo.tscn").instantiate()
	add_child(_arena)
	for p in _arena.get_node("Players").get_children():
		p.set_meta("is_dummy", true)
		p.brain = null


func _physics_process(delta: float) -> void:
	_t += delta
	var p1: Player = _arena.get_node("Players/Player1")
	var pl := _arena.get_node("Players").get_children()
	var p2: Node2D = pl[1] if pl.size() > 1 else null
	var center := GameRules.arena_center()
	if _phase == 0 and _t > 4.0:
		_pos0 = _arena.obstacles()
		if p2:
			p2.global_position = center + Vector2(0, 260)
		p1.global_position = center + Vector2(-140, 0)
		p1.velocity = Vector2(60, 0)
		_hp0 = p1.current_health
		_phase = 1
	elif _phase == 1:
		p1.velocity = Vector2(60, 0)
		if _t > 6.0:
			var moved := 0
			var now: Array = _arena.obstacles()
			for i in now.size():
				if Vector2(now[i].x, now[i].y).distance_to(Vector2(_pos0[i].x, _pos0[i].y)) > 5.0:
					moved += 1
			print("[FieldProbe] RESULT field=%s obstacles=%d moved=%d hp_before=%d hp_after=%d elapsed=%.1f dmg=%s" % [_arena.field_id, now.size(), moved, _hp0, p1.current_health, Game.active_mode.match_elapsed, p1.damage_taken_by])
			get_tree().quit(0)
