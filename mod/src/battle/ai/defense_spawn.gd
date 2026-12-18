class_name DefenseSpawn
extends RefCounted

# Tuning for defense mission wave spawn points. The first group uses the map's
# normal spawn zone. Waves spawn at that normal distance from the defender, but
# in any direction around the defender. Points stay inside play and clear of
# water, buildings, and map edges.

const ENABLED: = true

# The normal distance from the defender is used. If that spot is blocked, the
# search closes inward, never farther out. This is only the inner limit.
const MIN_DISTANCE: = 16.0
const RING_STEP: = 4.0

const ANGLE_STEPS: = 24
const EDGE_MARGIN: = 12.0

# Minimum angle away from the first spawn for the second wave, in degrees.
const AVOID_ANGLE: = 55.0

const BODY_RADIUS: = 0.35
const BODY_HEIGHT: = 1.75
const GROUND_SLACK: = 0.75
const DEPLOYMENT: = preload("res://src/battle/ai/spawn_deployment.gd")


static func wave_point(battle: Battle, center: Vector3, normal_at: Vector3, avoid_at: Vector3) -> Vector3:
	if not ENABLED or battle == null:
		return Vector3.INF
	var wanted: = center.distance_to(normal_at)
	if wanted < 1.0:
		return Vector3.INF
	return _pick(battle, center, wanted, avoid_at)


static func _pick(battle: Battle, center: Vector3, wanted: float, avoid_at: Vector3) -> Vector3:
	var terrain: = battle.find_terrain()
	if not DEPLOYMENT.inside_play(battle, terrain, center, EDGE_MARGIN):
		return Vector3.INF
	var near: = maxf(minf(MIN_DISTANCE, wanted), wanted - RING_STEP * 12.0)
	var steps: = maxi(1, ceili((wanted - near) / RING_STEP))
	var start: = randf() * TAU
	var avoid_angle: = NAN
	if avoid_at.is_finite():
		var avoid: = avoid_at - center
		if Vector2(avoid.x, avoid.z).length() > 0.5:
			avoid_angle = atan2(avoid.z, avoid.x)
	for step in steps + 1:
		var radius: = maxf(near, wanted - float(step) * RING_STEP)
		for index in ANGLE_STEPS:
			var angle: = start + float(index) * TAU / ANGLE_STEPS
			if is_finite(avoid_angle) and absf(wrapf(angle - avoid_angle, - PI, PI)) < deg_to_rad(AVOID_ANGLE):
				continue
			var candidate: = center + Vector3(cos(angle), 0.0, sin(angle)) * radius
			var at: = _standable(battle, terrain, center, candidate)
			if at.is_finite():
				return at
	return Vector3.INF


static func _standable(battle: Battle, terrain: Terrain, center: Vector3, candidate: Vector3) -> Vector3:
	var at: = candidate
	if not DEPLOYMENT.inside_play(battle, terrain, at, EDGE_MARGIN):
		return Vector3.INF
	var height: = battle.ground_at(at)
	if not is_finite(height):
		return Vector3.INF
	at.y = height
	if Terrain.water_at(battle.get_tree(), at):
		return Vector3.INF
	if battle.tactics != null and not battle.tactics.allows_deployment(at):
		return Vector3.INF
	var space: = battle.get_world_3d().direct_space_state
	if Cover.under_roof(space, at) and not Cover.under_roof(space, center):
		return Vector3.INF
	for offset: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var beside: = battle.ground_at(at + offset * 0.9)
		if not is_finite(beside) or absf(beside - height) > GROUND_SLACK:
			return Vector3.INF
		if Terrain.water_at(battle.get_tree(), Vector3(at.x + offset.x * 0.9, height, at.z + offset.z * 0.9)):
			return Vector3.INF
	var shape: = CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var query: = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1 | RailGuard.LAYER
	query.transform = Transform3D(Basis(), at + Vector3.UP * (BODY_HEIGHT / 2.0 + 0.08))
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	return at
