class_name BattlefieldExtras
extends Node3D

# Optional reserve-level extras placed into generated missions:
# hidden field traps, an extra walking patrol, or a small enemy camp.
# Placement is deterministic per mission and stays inside playable ground.

const DEPLOYMENT: = preload("res://src/battle/ai/spawn_deployment.gd")
const EDGE_MARGIN: = 8.0
const TRAP_MIN_PLAYER: = 22.0
const TRAP_MIN_ZONE: = 10.0
const TRAP_SPACING: = 6.0
const CAMP_MIN_PLAYER: = 30.0
const CAMP_MIN_ZONE: = 16.0
const CAMP_GUARDS: = 2
const PATROL_MEN: = 2
const PATROL_RADIUS: = Vector2(6.0, 11.0)
const TRAP_RADIUS: = 1.1
const TRAP_CHECK: = 0.12
const TRAP_DAMAGE: = Vector2i(20, 34)
const GROUND_SLACK: = 0.9

var battle: Battle
var _rng: = RandomNumberGenerator.new()
var _traps: Array[Dictionary] = []
var _trap_clock: = 0.0
var _occupied: Array[Vector3] = []


func configure(owner: Battle) -> void :
	battle = owner
	name = "BattlefieldExtras"
	var brief: = BattleBrief.current
	var seed_value: = 731
	if brief != null:
		seed_value = brief.terrain_seed + brief.reserve_level * 977 + int(brief.time_of_day * 10.0)
	_rng.seed = absi(seed_value) + 4177
	set_process(false)


func _ready() -> void :
	if battle == null:
		return
	var brief: = BattleBrief.current
	if brief == null or not _field_fits():
		return
	var faction: = brief.sides[0].faction if not brief.sides.is_empty() else Soldier.Faction.GPA
	var warlord: = brief.player_faction == Soldier.Faction.WARLORD or Soldier.player_faction == Soldier.Faction.WARLORD
	if brief.field_traps and not warlord:
		_place_traps()
	if brief.field_camp:
		_place_camp(faction)
	if brief.field_patrol:
		_place_patrol(faction)


func _field_fits() -> bool :
	if battle == null or battle.get_node_or_null(^"CityAssembler") != null:
		return false
	if battle.find_terrain() == null:
		return false
	return true


func _anchor() -> Vector3 :
	var player: Variant = battle.get("player")
	if is_instance_valid(player):
		return (player as Node3D).global_position
	var zone: Variant = battle.get("_player_zone")
	if is_instance_valid(zone):
		return (zone as Node3D).global_position
	return Vector3.ZERO


func _zones() -> Array[SpawnZone] :
	var zones: Array[SpawnZone] = []
	for node in get_tree().get_nodes_in_group(Groups.SPAWN_ZONE):
		zones.append(node as SpawnZone)
	return zones


func _safe_point(at: Vector3, min_player: float, min_zone: float) -> Vector3 :
	var terrain: = battle.find_terrain()
	if terrain == null or not DEPLOYMENT.inside_play(battle, terrain, at, EDGE_MARGIN):
		return Vector3.INF
	if at.distance_to(_anchor()) < min_player:
		return Vector3.INF
	for zone: SpawnZone in _zones():
		if zone.global_position.distance_to(at) < min_zone:
			return Vector3.INF
	for other: Vector3 in _occupied:
		if other.distance_to(at) < TRAP_SPACING:
			return Vector3.INF
	var height: = battle.ground_at(at)
	if not is_finite(height):
		return Vector3.INF
	at.y = height
	if Terrain.water_at(get_tree(), at):
		return Vector3.INF
	var space: = get_world_3d().direct_space_state
	if Cover.under_roof(space, at):
		return Vector3.INF
	for offset: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var beside: = battle.ground_at(at + offset * 1.2)
		if not is_finite(beside) or absf(beside - height) > GROUND_SLACK:
			return Vector3.INF
		var water_at: = Vector3(at.x + offset.x * 1.2, height, at.z + offset.z * 1.2)
		if Terrain.water_at(get_tree(), water_at):
			return Vector3.INF
	return at


func _random_point(min_player: float, min_zone: float, min_radius: float, max_radius: float) -> Vector3 :
	var center: = _anchor()
	for _attempt: int in 120:
		var angle: = _rng.randf() * TAU
		var radius: = _rng.randf_range(min_radius, max_radius)
		var candidate: = center + Vector3(cos(angle), 0.0, sin(angle)) * radius
		var at: = _safe_point(candidate, min_player, min_zone)
		if at.is_finite():
			_occupied.append(at)
			return at
	return Vector3.INF


func _place_traps() -> void :
	var count: = clampi(3 + brief_level(), 2, 6)
	for _index: int in count:
		var at: = _random_point(TRAP_MIN_PLAYER, TRAP_MIN_ZONE, 20.0, 80.0)
		if not at.is_finite():
			continue
		var trap: = Node3D.new()
		trap.name = "FieldTrap%d" % (_traps.size() + 1)
		add_child(trap)
		trap.global_position = at
		trap.rotation.y = _rng.randf() * TAU
		TrapCampParts.box(trap, Vector3(1.25, 0.04, 1.25), Vector3(0, 0.025, 0), 
			TrapCampParts.EARTH, Color(0.42, 0.35, 0.24))
		var stakes: = Node3D.new()
		stakes.name = "Stakes"
		trap.add_child(stakes)
		TrapCampParts.spikes(stakes, 0.38, 0.0, 0.5)
		stakes.visible = false
		_traps.append({"node": trap, "stakes": stakes, "triggered": false})
	if not _traps.is_empty():
		set_process(true)


func brief_level() -> int :
	var brief: = BattleBrief.current
	return brief.reserve_level if brief != null else 1


func _process(delta: float) -> void :
	if _traps.is_empty():
		set_process(false)
		return
	if battle == null or not is_instance_valid(battle) or battle.get("_finished"):
		set_process(false)
		return
	if int(battle.get("_outcome")) >= 0:
		return
	_trap_clock -= delta
	if _trap_clock > 0.0:
		return
	_trap_clock = TRAP_CHECK
	for entry: Dictionary in _traps:
		if bool(entry.triggered):
			continue
		var node: = entry.node as Node3D
		if not is_instance_valid(node):
			continue
		var actor: = _player_actor_at(node.global_position)
		if actor == null:
			continue
		_trigger_trap(entry, actor)


func _player_actor_at(at: Vector3) -> Node3D :
	var player: Variant = battle.get("player")
	if is_instance_valid(player):
		var man: = player as Player
		if not man.dead and _near(at, man.global_position, 1.55):
			return man
	for node in get_tree().get_nodes_in_group(Groups.ENEMIES):
		var soldier: = node as Soldier
		if soldier == null or soldier.dead or soldier.is_enemy():
			continue
		if not soldier.is_inside_tree() or not is_ancestor_of(soldier):
			continue
		if _near(at, soldier.global_position, 1.8):
			return soldier
	return null


func _near(a: Vector3, b: Vector3, vertical: float) -> bool :
	var flat: = Vector2(a.x - b.x, a.z - b.z).length()
	return flat <= TRAP_RADIUS and absf(a.y - b.y) <= vertical


func _trigger_trap(entry: Dictionary, actor: Node3D) -> void :
	entry.triggered = true
	var node: = entry.node as Node3D
	var stakes: = entry.stakes as Node3D
	if is_instance_valid(stakes):
		stakes.visible = true
	var damage: = _rng.randi_range(TRAP_DAMAGE.x, TRAP_DAMAGE.y)
	var toward: = -actor.global_basis.z
	var at: = actor.global_position + Vector3.UP * 0.45
	var hit: = HitInfo.blade(damage, at, toward, null, Soldier.blade_of(Soldier.Faction.GPA))
	HitInfo.deliver(actor, hit)
	if is_instance_valid(node):
		node.rotation.y += _rng.randf_range(-0.4, 0.4)


func _place_camp(faction: Soldier.Faction) -> void :
	var at: = _random_point(CAMP_MIN_PLAYER, CAMP_MIN_ZONE, 26.0, 70.0)
	if not at.is_finite():
		return
	var camp: = Node3D.new()
	camp.name = "ReserveEnemyCamp"
	add_child(camp)
	camp.global_position = at
	camp.rotation.y = _rng.randf() * TAU
	var tent: = PatrolTent.new()
	tent.name = "Tent"
	camp.add_child(tent)
	var fire: = CookFire.new()
	fire.name = "CookFire"
	fire.position = Vector3(4.2, 0.0, 1.2)
	camp.add_child(fire)
	var forward: = camp.global_basis * Vector3(1.0, 0.0, 0.0)
	for index: int in CAMP_GUARDS:
		var side: = -1.0 if index % 2 == 0 else 1.0
		var spot: = at + forward * side * 2.2 + Vector3(0.0, 0.0, 2.2)
		var height: = battle.ground_at(spot)
		if is_finite(height):
			spot.y = height
		var guard: = battle.add_reserve_enemy(faction, spot, false)
		if guard == null:
			continue
		var route: = TacticalRoute.new()
		route.task = TacticalRoute.Task.GUARD
		route.points.append(spot)
		route.facing = (spot - at).normalized()
		guard.duty = SoldierDuty.new(route, Rect2())
		guard.holds_position = true
		guard.global_position = spot


func _place_patrol(faction: Soldier.Faction) -> void :
	var at: = _random_point(TRAP_MIN_PLAYER, TRAP_MIN_ZONE, 24.0, 72.0)
	if not at.is_finite():
		return
	var points: = PackedVector3Array()
	for index: int in 4:
		var angle: = float(index) * TAU / 4.0 + _rng.randf_range(-0.2, 0.2)
		var radius: = _rng.randf_range(PATROL_RADIUS.x, PATROL_RADIUS.y)
		var candidate: = at + Vector3(cos(angle), 0.0, sin(angle)) * radius
		var projected: = CivilianNavigation.project(battle, candidate)
		if not projected.is_finite():
			return
		projected.y = battle.ground_at(projected)
		if not is_finite(projected.y):
			return
		points.append(projected)
	var route: = TacticalRoute.new()
	route.task = TacticalRoute.Task.PATROL
	route.points = points
	route.pause_seconds = 1.5
	var area: = Rect2(at.x - 18.0, at.z - 18.0, 36.0, 36.0)
	for index: int in PATROL_MEN:
		var start: Vector3 = points[index % points.size()]
		var man: = battle.add_reserve_enemy(faction, start, false)
		if man == null:
			continue
		man.duty = SoldierDuty.new(route, area)
		man.duty.waypoint = (index + 1) % points.size()
		man.holds_position = false
		man.global_position = start
