class_name FactionStarts
extends RefCounted

# Seeded starting ownership for each player faction.
# Fixed provinces keep the campaign openings and special places working.
# The rest grow as connected territories from seeded anchors.
# Set ENABLED = false to use the old fixed start rules in Campaign.begin().

const ENABLED: = true

# US campaign: player has no ground yet. Enemies split the map.
const US_GPA_SIZE: Array[int] = [5, 8]

# Warlord campaign: Warlord province count. GPA gets the rest.
const WARLORD_SIZE: Array[int] = [4, 6]

# GPA campaign: GPA province count. Warlord and US get the rest.
const GPA_SIZE: Array[int] = [3, 5]

# Province ids that keep their base owners or opening roles.
const CAPITAL: = 0
const RIVERBEND: = 5
const MARSH_MOUTH: = 3
const STRONGHOLD: = 10
const SMUGGLERS_COVE: = 11
const THE_ESTATE: = 4
const HILL_712: = 6
const ALRIN_DOCKS: = 1
const KESSA_TOWN: = 7
const SAROON: = 2

const WARLORD_FIXED: Array[int] = [STRONGHOLD, SMUGGLERS_COVE]
const WARLORD_GPA_TARGETS: Array[int] = [THE_ESTATE, HILL_712]
const GPA_US_TARGET: = CAPITAL
const GPA_WARLORD_FIXED: Array[int] = [ALRIN_DOCKS, STRONGHOLD]
const GPA_ANCHORS: Array[int] = [SAROON, MARSH_MOUTH, THE_ESTATE, KESSA_TOWN]


static func apply(world: WorldMap, player_faction: Soldier.Faction, rng_seed: int) -> void:
	if not ENABLED or world == null:
		return
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("faction-start:%d:%d" % [rng_seed, int(player_faction)]).hash()
	var targets: Dictionary[int, int] = {}
	var fixed: Dictionary[int, Soldier.Faction] = {}
	match player_faction:
		Soldier.Faction.US:
			var gpa_size: = rng.randi_range(US_GPA_SIZE[0], US_GPA_SIZE[1])
			targets[Soldier.Faction.GPA] = gpa_size
			targets[Soldier.Faction.WARLORD] = world.provinces.size() - gpa_size
			fixed[CAPITAL] = Soldier.Faction.GPA
			fixed[STRONGHOLD] = Soldier.Faction.WARLORD
		Soldier.Faction.WARLORD:
			var warlord_size: = rng.randi_range(WARLORD_SIZE[0], WARLORD_SIZE[1])
			targets[Soldier.Faction.WARLORD] = warlord_size
			targets[Soldier.Faction.GPA] = world.provinces.size() - warlord_size
			fixed[CAPITAL] = Soldier.Faction.GPA
			for id in WARLORD_FIXED:
				fixed[id] = Soldier.Faction.WARLORD
			for id in WARLORD_GPA_TARGETS:
				fixed[id] = Soldier.Faction.GPA
		Soldier.Faction.GPA:
			var gpa_size: = rng.randi_range(GPA_SIZE[0], GPA_SIZE[1])
			targets[Soldier.Faction.GPA] = gpa_size
			targets[Soldier.Faction.WARLORD] = world.provinces.size() - gpa_size - 1
			targets[Soldier.Faction.US] = 1
			fixed[GPA_US_TARGET] = Soldier.Faction.US
			for id in GPA_WARLORD_FIXED:
				fixed[id] = Soldier.Faction.WARLORD
			var anchors: Array[int] = []
			for id in GPA_ANCHORS:
				if not fixed.has(id):
					anchors.append(id)
			if anchors.is_empty():
				fixed[SAROON] = Soldier.Faction.GPA
			else:
				fixed[anchors[rng.randi_range(0, anchors.size() - 1)]] = Soldier.Faction.GPA
	# Extra generated locations with a fixed home join that faction first.
	# The player faction starts with no free home territory: on generated maps
	# the US campaign still begins with the first province it takes over.
	for province in world.provinces:
		if province.id >= 12 and province.faction_home >= 0\
		and province.faction_home < Soldier.Faction.size()\
		and province.faction_home != int(player_faction):
			fixed[province.id] = province.faction_home as Soldier.Faction
	_fit_targets(world, fixed, targets)
	_assign(world, fixed, targets, rng)


static func _fit_targets(world: WorldMap, fixed: Dictionary[int, Soldier.Faction],
		targets: Dictionary[int, int]) -> void:
	var counts: Dictionary[int, int] = {}
	for faction: Soldier.Faction in Soldier.Faction.values():
		counts[faction] = 0
	for id: int in fixed:
		var faction: Soldier.Faction = fixed[id]
		counts[faction] = counts.get(faction, 0) + 1
	for faction: Soldier.Faction in Soldier.Faction.values():
		targets[faction] = maxi(targets.get(faction, 0), counts[faction])
	var total: = world.provinces.size()
	var sum: = 0
	for faction: Soldier.Faction in Soldier.Faction.values():
		sum += targets[faction]
	while sum > total:
		var best: Soldier.Faction = Soldier.Faction.GPA
		var room: = -1
		for faction: Soldier.Faction in Soldier.Faction.values():
			var free: = targets[faction] - counts[faction]
			if free > room:
				room = free
				best = faction
		if room <= 0:
			break
		targets[best] -= 1
		sum -= 1
	while sum < total:
		var best: Soldier.Faction = Soldier.Faction.GPA
		var least: = 1.0
		for faction: Soldier.Faction in Soldier.Faction.values():
			var ratio: = targets[faction] / float(maxi(1, counts[faction] + 1))
			if ratio < least:
				least = ratio
				best = faction
		targets[best] += 1
		sum += 1


static func _assign(world: WorldMap, fixed: Dictionary[int, Soldier.Faction],
		targets: Dictionary[int, int], rng: RandomNumberGenerator) -> void:
	var count: Dictionary[int, int] = {}
	for faction: Soldier.Faction in Soldier.Faction.values():
		count[faction] = 0
	for province in world.provinces:
		province.owner = Province.NO_OWNER
	for id: int in fixed:
		var faction: Soldier.Faction = fixed[id]
		world.provinces[id].owner = faction
		count[faction] = count.get(faction, 0) + 1
	var total: = world.provinces.size()
	var assigned: = fixed.size()
	var guard: = 0
	while assigned < total and guard < total * 24:
		guard += 1
		var progress: = false
		for faction: Soldier.Faction in [Soldier.Faction.GPA, Soldier.Faction.US, Soldier.Faction.WARLORD]:
			if count.get(faction, 0) >= targets.get(faction, 0):
				continue
			var frontier: Array[int] = []
			for province in world.provinces:
				if province.owner != faction:
					continue
				for other: int in province.neighbors:
					if world.provinces[other].owner == Province.NO_OWNER and not frontier.has(other):
						frontier.append(other)
			if frontier.is_empty():
				continue
			var pick: int = frontier[rng.randi_range(0, frontier.size() - 1)]
			world.provinces[pick].owner = faction
			count[faction] = count.get(faction, 0) + 1
			assigned += 1
			progress = true
		if not progress:
			var faction: Soldier.Faction = Soldier.Faction.GPA
			var has_need: = false
			for candidate: Soldier.Faction in [Soldier.Faction.GPA, Soldier.Faction.US, Soldier.Faction.WARLORD]:
				if count.get(candidate, 0) < targets.get(candidate, 0):
					faction = candidate
					has_need = true
					break
			if not has_need:
				break
			var pick: = -1
			for province in world.provinces:
				if province.owner != Province.NO_OWNER:
					continue
				for other: int in province.neighbors:
					if world.provinces[other].owner == faction:
						pick = province.id
						break
				if pick >= 0:
					break
			if pick < 0:
				for province in world.provinces:
					if province.owner == Province.NO_OWNER:
						pick = province.id
						break
			if pick < 0:
				break
			world.provinces[pick].owner = faction
			count[faction] = count.get(faction, 0) + 1
			assigned += 1
