class_name MovingFire
extends RefCounted

# Tuning for single snap shots while an AI moves in a fight. The shot uses the
# moving fire sprite row briefly, then returns to the normal movement row.

const ENABLED: = true

# Spread multiplier for a moving shot. A moving player also gets much wider
# spread than a still one.
const SPREAD: = 2.4

# Close-quarters shots are not wide. This is the distance in meters at which
# moving shots use normal aim spread instead.
const CLOSE_RANGE: = 7.0
const CLOSE_SPREAD: = 1.0

# Random seconds between moving shots for one soldier.
const INTERVAL: = Vector2(0.9, 1.6)

# A non-fatal hit lets a moving soldier fire through the pain sooner.
const HIT_DELAY: = 0.12
const HIT_WINDOW: = 0.6

# Seconds the shoot sprite stays up after a moving shot.
const SHOW: = 0.14


static func spread_scale(distance: float) -> float:
	return CLOSE_SPREAD if distance <= CLOSE_RANGE else SPREAD
