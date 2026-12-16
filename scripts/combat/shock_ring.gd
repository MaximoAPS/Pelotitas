extends Node2D
class_name ShockRing
## Onda expansiva de Temblor y Vendaval: un anillo que crece desde `origin`.
## Lo cortan los pilares. Cada tiro rival que toca pierde una parte fija de su
## masa, se frena y debilita la porción del anillo que lo tocó, según su masa.
## Corre igual en todos los peers (como los tiros); el daño lo registra el dueño.

var owner_id: int = 1
var source_player: Node = null
var caster_masa: float = 1.0
var max_radius: float = 260.0
var damage_base: int = 0
var owner_ataque: int = 10
var push: float = 0.0
var shot_cut: float = 0.3
var source: String = "quake"
var color: Color = Color.WHITE

var _t: float = 0.0
var _radius: float = 0.0
var _strength: PackedFloat32Array = PackedFloat32Array()
var _done_players: Array = []
var _done_shots: Array = []
var _pillars: Array = []


func setup(origin: Vector2, data: Dictionary) -> ShockRing:
	global_position = origin
	owner_id = int(data.get("owner_id", 1))
	source_player = data.get("source_player", null)
	caster_masa = float(data.get("masa", 1.0))
	max_radius = float(data.get("radius", 260.0))
	damage_base = int(data.get("damage", 0))
	owner_ataque = int(data.get("ataque", 10))
	push = float(data.get("push", 0.0))
	shot_cut = float(data.get("cut", 0.3))
	source = str(data.get("source", "quake"))
	color = data.get("color", Color.WHITE)
	_pillars = data.get("pillars", [])
	_strength.resize(GameRules.RING_SECTORS)
	_strength.fill(1.0)
	z_index = 5
	return self


func _physics_process(delta: float) -> void:
	_t += delta
	_radius = max_radius * clampf(_t / GameRules.RING_GROW_TIME, 0.0, 1.0)
	_hit_shots()
	_hit_players()
	queue_redraw()
	if _t >= GameRules.RING_GROW_TIME + 0.15:
		queue_free()


func _is_mine(proj: Projectile) -> bool:
	if source_player != null and is_instance_valid(source_player):
		return proj.source_player == source_player or (proj.source_player == null and proj.owner_id == owner_id)
	return proj.owner_id == owner_id


func _hit_shots() -> void:
	for node in get_tree().get_nodes_in_group("projectiles"):
		if not node is Projectile or node.is_queued_for_deletion() or node in _done_shots:
			continue
		var proj: Projectile = node
		if _is_mine(proj):
			continue
		var away := proj.global_position - global_position
		if away.length() > _radius:
			continue
		_done_shots.append(proj)
		if GameRules.line_blocked(global_position, proj.global_position, _pillars):
			continue
		var sector := GameRules.ring_sector(away)
		var s := _strength[sector]
		if s <= 0.01:
			continue
		var before := proj.masa
		proj.masa = maxf(0.0, proj.masa - before * shot_cut * s)
		proj.speed *= lerpf(1.0, GameRules.RING_SHOT_SLOW, s)
		_strength[sector] = maxf(0.0, s - before / GameRules.RING_SECTOR_MASS)
		print("[ShockRing] %s frena un tiro: masa %.2f -> %.2f, porción %.2f" % [source, before, proj.masa, _strength[sector]])
		Fx.burst(proj.get_parent(), proj.global_position, Color(1, 1, 1, 0.8), 5, 180.0, 3.0, 0.2)
		if proj.masa <= 0.01:
			proj.queue_free()
		else:
			proj._sync_mass_visual()


func _hit_players() -> void:
	var registers := not Net.is_networked() or multiplayer.get_unique_id() == owner_id
	for node in get_tree().get_nodes_in_group("players"):
		if not node is Player or node in _done_players:
			continue
		var p: Player = node
		if p == source_player or (source_player == null and p.get_multiplayer_authority() == owner_id):
			continue
		var away := p.global_position - global_position
		var dist := away.length()
		if dist - GameRules.PLAYER_COLLISION_RADIUS > _radius:
			continue
		_done_players.append(p)
		if dist > max_radius + GameRules.PLAYER_COLLISION_RADIUS:
			continue
		if GameRules.line_blocked(global_position, p.global_position, _pillars):
			continue
		var s := _strength[GameRules.ring_sector(away)]
		if s <= 0.01 or not registers:
			continue
		var dmg := int(round(GameRules.compute_shot_damage(damage_base, owner_ataque, p.defensa, 1.0, 1.0) * s))
		var dirv := away.normalized() if dist > 1.0 else Vector2.RIGHT
		print("[ShockRing] %s golpea a %s: %d de daño (porción %.2f)" % [source, p.pelotita_id, dmg, s])
		p.take_damage(dmg, owner_id, dirv * push * s, source, caster_masa)


func _draw() -> void:
	var n := GameRules.RING_SECTORS
	var fade := 1.0 - clampf((_t - GameRules.RING_GROW_TIME) / 0.15, 0.0, 1.0)
	var step := TAU / n
	for i in n:
		var a := _strength[i] * fade
		if a <= 0.02 or _radius < 2.0:
			continue
		draw_arc(Vector2.ZERO, _radius, i * step, (i + 1) * step, 6, Color(color, 0.85 * a), 10.0, true)
		draw_arc(Vector2.ZERO, _radius * 0.8, i * step, (i + 1) * step, 6, Color(1, 1, 1, 0.35 * a), 4.0, true)
