class_name AllyFaction
extends RefCounted

# Allied task forces on the campaign map. Each ally grows its own strength,
# picks an enemy province next to the player's ground, and attacks during its
# own turn after the player ends the turn and before enemy factions act.
# The player can mark one ally for support to add attack strength.

const ENABLED: = true
const PER_PROVINCES: = 9.0
const MIN_ALLIES: = 1
const MAX_ALLIES: = 4
const START_STRENGTH: = 20
const RECRUIT_PER_TURN: = 5
const ATTACK_MARGIN: = 1.35
const ATTACK_EXTRA: = 2
const SUPPORT_BONUS: = 0.35

const NAMES: Dictionary[int, Array] = {
	Soldier.Faction.US: ["RIVERINE GROUP", "HIGHLAND RANGERS", "AIR CAVALRY", "DELTA PATROL"],
	Soldier.Faction.GPA: ["LOCAL MILITIA", "DELTA GUARDS", "HIGHLAND VOLUNTEERS", "CITY BRIGADE"],
	Soldier.Faction.WARLORD: ["TRAIL BAND", "VALLEY RAIDERS", "BORDER COMPANY", "JUNGLE COLUMN"],
}


static func setup(campaign: Campaign) -> void:
	if not ENABLED or campaign == null or not campaign.allies.is_empty():
		return
	var count: = clampi(roundi(campaign.map.provinces.size() / PER_PROVINCES),
		MIN_ALLIES, MAX_ALLIES)
	var names: Array = NAMES.get(campaign.player, NAMES[Soldier.Faction.US])
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("ally-setup:%d:%d" % [campaign.rng_seed, int(campaign.player)]).hash()
	for i in mini(count, names.size()):
		var ally: = CampaignAlly.new()
		ally.id = i
		ally.name = str(names[i])
		ally.strength = START_STRENGTH + rng.randi_range(0, 8)
		ally.target = -1
		campaign.allies.append(ally)


static func take_turn(campaign: Campaign, rng: RandomNumberGenerator) -> void:
	if not ENABLED or campaign == null:
		return
	if campaign.allies.is_empty():
		setup(campaign)
	var used: Array[int] = []
	for ally in campaign.allies:
		if ally == null:
			continue
		ally.strength += RECRUIT_PER_TURN + rng.randi_range(0, 2)
		var guest_owned: = _guest_commands(ally.id)
		var target_id: = -1
		if guest_owned:
			if ally.hold:
				ally.target = -1
				ally.last_result = "HOLDING"
				continue
			target_id = ally.target if _target_allowed(campaign, ally.target) else -1
		if not guest_owned:
			target_id = _pick_target(campaign, ally, rng, used)
		ally.target = target_id
		if target_id < 0:
			ally.last_result = "NO ORDER" if guest_owned else "WAITING"
			continue
		used.append(target_id)
		var province: = campaign.map.provinces[target_id]
		if province.owner == campaign.player or province.owner == Province.NO_OWNER:
			continue
		var defense: = Resolver.defense_strength(province)
		var commit: = mini(ally.strength, ceili(defense * ATTACK_MARGIN) + ATTACK_EXTRA)
		if commit < 1:
			continue
		var attack: = float(commit)
		if campaign.supported_ally == ally.id:
			attack *= 1.0 + SUPPORT_BONUS
		var outcome: = Resolver.resolve(attack, defense, rng)
		var attacker_lost: = Resolver.men_lost(outcome.attacker_losses, attack, commit)
		var defender_lost: = Resolver.men_lost(outcome.defender_losses, defense, province.garrison)
		ally.strength = maxi(0, ally.strength - attacker_lost)
		province.garrison = maxi(0, province.garrison - defender_lost)
		campaign.war_record().add_deaths(campaign.player, attacker_lost)
		if province.owner != Province.NO_OWNER:
			campaign.war_record().add_deaths(province.owner, defender_lost)
		var place: = province.name.to_upper()
		if outcome.attacker_won:
			Aftermath.change_hands(campaign, province, campaign.player, Knobs.TAKEN_GARRISON)
			var push: = CampaignPush.new()
			push.faction = campaign.player
			push.to = province.id
			campaign.pushes.append(push)
			ally.last_result = "TOOK %s" % place
			campaign.log_line( func() -> String:
				return "ALLY %s TOOK %s" % [ally.name, place])
		else:
			ally.last_result = "FAILED AT %s" % place
			campaign.log_line( func() -> String:
				return "ALLY %s FAILED AT %s" % [ally.name, place])
		if guest_owned:
			ally.target = -1
			ally.hold = false
		else:
			# Show the next planned target on the map for the coming turn.
			var next_used: Array[int] = []
			for other in campaign.allies:
				if other != null and other != ally and other.target >= 0:
					next_used.append(other.target)
			ally.target = _pick_target(campaign, ally, rng, next_used)


static func _pick_target(campaign: Campaign, ally: CampaignAlly,
		rng: RandomNumberGenerator, used: Array[int]) -> int:
	var best: = -1
	var best_score: = INF
	for province in campaign.map.provinces:
		if not _target_allowed(campaign, province.id) or used.has(province.id):
			continue
		var score: = Resolver.defense_strength(province) + rng.randf_range(0.0, 3.0)
		if province.capital or province.stronghold:
			score += 8.0
		if score < best_score:
			best_score = score
			best = province.id
	return best


static func _target_allowed(campaign: Campaign, province_id: int) -> bool:
	if campaign == null or province_id < 0 or province_id >= campaign.map.provinces.size():
		return false
	var province: = campaign.map.provinces[province_id]
	if province.owner == campaign.player or province.owner == Province.NO_OWNER:
		return false
	if campaign.map.count_held_by(campaign.player) > 0:
		return campaign.map.has_neighbor_held_by(province_id, campaign.player)
	return province.coast


static func legal_targets(campaign: Campaign) -> Array[int]:
	var out: Array[int] = []
	if campaign == null:
		return out
	for province in campaign.map.provinces:
		if _target_allowed(campaign, province.id):
			out.append(province.id)
	return out


static func target_allowed(campaign: Campaign, province_id: int) -> bool:
	return _target_allowed(campaign, province_id)


static func _guest_commands(ally_id: int) -> bool:
	if not CoopSession.hosting() or not is_instance_valid(CoopSession.current):
		return false
	for seat: int in CoopSession.current.ally_claims:
		if seat > CoopLink.HOST and CoopSession.current.ally_claims[seat] == ally_id:
			return true
	return false
