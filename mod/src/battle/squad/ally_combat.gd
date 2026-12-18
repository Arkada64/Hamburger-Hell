class_name AllyCombat
extends RefCounted

# Tuning for ally squad members during a fight. Allies are soldiers in the
# player's squad. Change these values to make allies tighter or looser around
# the player. Enemy behavior does not use this file.

const ENABLED: = true

# Cover choice. A following ally will not pick cover farther than this from
# the player. The normal squad cover reach still applies.
const COVER_FROM_PLAYER: = 14.0
const COVER_RETRY: = 3.5

# A fighting ally that follows the player breaks off and rejoins when it gets
# farther than this from the player.
const LEASH: = 18.0

# Open-ground stance during a fight. KNEEL_RANGE and STAND_RANGE leave a small
# middle band that keeps the current stance, so allies do not flip constantly.
const KNEEL_RANGE: = 10.0
const STAND_RANGE: = 6.0


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func can_cover_from(player_at: Vector3, spot: Vector3) -> bool:
	return not ENABLED or flat_distance(player_at, spot) <= COVER_FROM_PLAYER


static func beyond_leash(player_at: Vector3, at: Vector3) -> bool:
	return ENABLED and flat_distance(player_at, at) > LEASH


static func wants_kneel(distance: float) -> bool:
	return distance >= KNEEL_RANGE


static func wants_stand(distance: float) -> bool:
	return distance <= STAND_RANGE
