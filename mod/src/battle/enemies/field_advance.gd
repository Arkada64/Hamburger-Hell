class_name FieldAdvance
extends RefCounted

# Tuning for AI movement in the open and time spent in cover. This applies to
# soldiers without a squad while they fight (for example in Deathmatch).
# Flanking stays separate and is still tried first.

const ENABLED: = true

# While pressing alone in the open, chance to break for nearby cover instead of
# strafing forward.
const OPEN_COVER_CHANCE: = 0.85

# After a burst, a pressing AI in cover leaves only when this roll passes.
# Otherwise it stays in cover and fires again.
const ADVANCE_FROM_COVER_CHANCE: = 0.35

# Seconds to hold a cover spot before it rolls to leave again.
const COVER_HOLD: = Vector2(2.5, 4.5)

# Extra seconds added to an aim while pressing from cover.
const COVER_AIM_EXTRA: = 0.8

# Solo Deathmatch bounding. Lets a lone AI move from cover to cover toward the
# target instead of standing in the open.
const DEATHMATCH_BOUND: = true

# Chance to try a bound each time a pressing AI can advance.
const BOUND_CHANCE: = 0.65


static func open_cover_chance() -> float:
	return OPEN_COVER_CHANCE if ENABLED else 0.15


static func wants_advance_from_cover() -> bool:
	if not ENABLED:
		return true
	return randf() < ADVANCE_FROM_COVER_CHANCE


static func hold_seconds() -> float:
	return randf_range(COVER_HOLD.x, COVER_HOLD.y)


static func wants_bound() -> bool:
	return not ENABLED or randf() < BOUND_CHANCE
