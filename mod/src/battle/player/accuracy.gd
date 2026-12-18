class_name PlayerAccuracy
extends RefCounted

# Extra direct spread in degrees for the player's firearms. This adds to the
# weapon pattern, movement spread, and suppression cone, so even the first
# shot is not a laser. Set ENABLED = false to restore the old accuracy.

const ENABLED: = true

# Small base deviation even at full health, standing still, firing slowly.
const BASE_DEGREES: = 0.45

# Stance deviation: stand, crouch, prone.
const STANCE_DEGREES: Array[float] = [0.55, 0.3, 0.15]

# Movement deviation at full run speed. Falls off with actual speed.
const MOVE_DEGREES: = 1.8
const MOVE_SPEED_CAP: = 1.4

# Deviation at zero health. Scales with missing health.
const WOUND_DEGREES: = 2.2

# Rate-of-fire deviation. Builds with fast successive shots and fades when
# the gap between shots is longer than RAPID_GAP seconds.
const RAPID_DEGREES: = 1.4
const RAPID_GAP: = 0.35
const RAPID_SHOTS: = 4.0


static func extra_degrees(man: Player, gun: WeaponData, spray: float, since_shot: float) -> float:
	if not ENABLED or man == null or gun == null:
		return 0.0
	var total: = BASE_DEGREES
	total += STANCE_DEGREES[clampi(int(man.stance), 0, STANCE_DEGREES.size() - 1)]
	var speed: = Vector2(man.velocity.x, man.velocity.z).length()
	total += MOVE_DEGREES * minf(speed / maxf(man.move_speed, 0.1), MOVE_SPEED_CAP)
	var max_health: = maxf(man.vitals.max_health, 1.0)
	total += WOUND_DEGREES * clampf(1.0 - man.vitals.health / max_health, 0.0, 1.0)
	var recent: = clampf(1.0 - maxf(since_shot, 0.0) / RAPID_GAP, 0.0, 1.0)
	var heat: = clampf(spray / RAPID_SHOTS, 0.0, 1.0)
	total += RAPID_DEGREES * recent * heat
	return total
