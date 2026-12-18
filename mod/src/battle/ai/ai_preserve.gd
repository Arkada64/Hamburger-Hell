class_name AiPreserve
extends RefCounted

# Tuning for enemy self-preservation in large fights. Enemies seek cover on
# contact, hold to fight from a distance, flank more, and only part of a calm
# force pushes toward the middle of the map in attack missions.

const ENABLED: = true

# Chance to stay in the open and aim first on contact. The rest seek cover.
const AIM_IN_OPEN_CHANCE: = 0.25

# Share of calm, free enemies that hunt toward the map middle in attack
# missions. The rest hold near their start. Defense and deathmatch send all.
const HUNT_SHARE: = 0.4

# Random spread around the hunting ground, in meters.
const HUNT_SPREAD: = 26.0

# Distance a pressing enemy closes toward the enemy before stopping to fight.
const PUSH_RANGE: = 18.0
const DEFENSE_PUSH_RANGE: = 14.0

# Largest cover-to-cover move while pressing.
const BOUND: = 7.0

# Allow field flanking even when the enemy is not behind cover.
const OPEN_FLANK: = true
