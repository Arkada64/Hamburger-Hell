class_name Suppression
extends RefCounted

# Shared incoming-fire pressure. Level runs from 0.0 to 1.0.
# Near misses, hits, and blasts add pressure. It decays when the fire stops.

const MAX: = 1.0
const DECAY_PER_SECOND: = 0.16
const SPREAD_GAIN: = 2.0

# Extra random spread cone in degrees at full pressure. This applies even to
# the first shot, whose spray pattern is otherwise zero.
const BLOOM_DEGREES: = 2.0

const BULLET_REACH: = 4.0
const BULLET_PRESSURE: = 0.32

# Extra pressure when a round passes within Soldier.NEAR_MISS of the head.
const NEAR_MISS_PRESSURE: = 0.22

const BLAST_REACH: = 5.0
const BLAST_PRESSURE: = 0.85
const HIT_PRESSURE: = 0.5

# AI decision levels. They are compared with the soldier's suppression value.
const TAKE_COVER: = 0.38
const PINNED: = 0.6
const SMOKE_LEVEL: = 0.42
const FLANK_SHARE_BONUS: = 0.25


static func add(level: float, amount: float) -> float:
	return clampf(level + maxf(amount, 0.0), 0.0, MAX)


static func decay(level: float, delta: float) -> float:
	return maxf(0.0, level - DECAY_PER_SECOND * delta)


static func spread_multiplier(level: float) -> float:
	return 1.0 + clampf(level, 0.0, MAX) * SPREAD_GAIN


static func bloom_degrees(level: float) -> float:
	return clampf(level, 0.0, MAX) * BLOOM_DEGREES


static func bullet_amount(gap: float) -> float:
	if gap >= BULLET_REACH:
		return 0.0
	return BULLET_PRESSURE * clampf(1.0 - gap / BULLET_REACH, 0.0, 1.0)


static func blast_amount(distance: float, kill_radius: float, hurt_radius: float) -> float:
	var core: float = maxf(kill_radius, hurt_radius * 0.5)
	var edge: float = maxf(core + 0.1, maxf(hurt_radius, kill_radius) + BLAST_REACH)
	if distance >= edge:
		return 0.0
	if distance <= core:
		return BLAST_PRESSURE
	return BLAST_PRESSURE * (1.0 - (distance - core) / (edge - core))


# Apply blast pressure to every damageable man in reach. Smoke grenades do not
# call Blast.resolve, so only real explosions use this path.
static func blast(tree: SceneTree, center: Vector3, kill_radius: float, hurt_radius: float) -> void:
	if tree == null:
		return
	for node in tree.get_nodes_in_group(HitInfo.GROUP):
		var body: = node as Node3D
		if body == null or not body.has_method(&"suppress"):
			continue
		if body is Soldier and not (body as Soldier).on_field():
			continue
		var chest: = body.global_position + Vector3.UP
		var amount: = blast_amount(center.distance_to(chest), kill_radius, hurt_radius)
		if amount > 0.0:
			body.call(&"suppress", amount)
