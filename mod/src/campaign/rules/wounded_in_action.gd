class_name WoundedInAction
extends RefCounted

# A bullet death can become a wound instead. Headshots, gibs, blasts, blades,
# and burns do not roll. A wounded man must win the battle to survive. He then
# sits in standby for 1d6 missions, cannot join the squad, and loses one morale
# level. Wounded men do not count as dead for support, newspapers, or records.

const ENABLED: = true
const CHANCE: = 0.25
const STANDBY_MIN: = 1
const STANDBY_MAX: = 6
const DEFAULT_CAUSE: = "bullet"


static func cause_of(hit: HitInfo, vitals: Vitals) -> String:
	if vitals != null and vitals.headshot:
		return "headshot"
	if vitals != null and vitals.dismembered:
		return "gib"
	if hit == null:
		return "unknown"
	match hit.kind:
		HitInfo.Kind.ROUND:
			return "bullet"
		HitInfo.Kind.BLADE:
			return "blade"
		HitInfo.Kind.BLAST:
			return "blast"
		HitInfo.Kind.BURN:
			return "burn"
	return "unknown"


static func can_survive(cause: String) -> bool:
	return cause == "bullet"


static func eligible(hit: HitInfo, vitals: Vitals) -> bool:
	return can_survive(cause_of(hit, vitals))


static func roll(campaign: Campaign, order: BattleOrder, roster_index: int) -> bool:
	if not ENABLED or campaign == null or order == null or roster_index < 0:
		return false
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("wia:%d:%d:%d:%d" % [campaign.rng_seed, campaign.turn, order.target, roster_index]).hash()
	return rng.randf() < CHANCE


static func player_wounded(player: Player, hit: HitInfo) -> bool:
	if not ENABLED or player == null or Campaign.current == null:
		return false
	var brief: = BattleBrief.current
	if brief == null or brief.order == null:
		return false
	if not eligible(hit, player.vitals):
		return false
	return roll(Campaign.current, brief.order, player.roster_index)


static func settle_battle(campaign: Campaign, order: BattleOrder, result: BattleResult, won: bool) -> Array[Man]:
	var wounded: Array[Man] = []
	if not ENABLED or result == null or order == null or not won:
		return wounded
	for index: int in result.dead.duplicate():
		if index < 0 or index >= order.men.size():
			continue
		var cause: = str(result.death_causes.get(index, DEFAULT_CAUSE))
		if not can_survive(cause):
			continue
		if not roll(campaign, order, index):
			continue
		result.dead.erase(index)
		result.wounded.append(index)
		var man: = order.men[index]
		hurt_man(campaign, man)
		wounded.append(man)
	return wounded


static func hurt_man(campaign: Campaign, man: Man) -> void :
	if man == null:
		return
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("wia-standby:%d:%d:%d" % [campaign.rng_seed, campaign.turn, man.get_instance_id()]).hash()
	man.standby_missions = rng.randi_range(STANDBY_MIN, STANDBY_MAX)
	campaign.squad.erase(man)
	var level: = man.morale()
	if level >= 3:
		man.spirit = Knobs.MORALE_LEVEL_AT - 1
	elif level == 2:
		man.spirit = - Knobs.MORALE_LEVEL_AT
	man.spirit = clampi(man.spirit, - Knobs.MORALE_SPIRIT_CAP, Knobs.MORALE_SPIRIT_CAP)


static func tick_missions(campaign: Campaign) -> void :
	if campaign == null:
		return
	for man in campaign.army:
		if man != null and man.standby_missions > 0:
			man.standby_missions -= 1
	for ally in campaign.allies:
		if ally == null:
			continue
		for man in ally.men:
			if man != null and man.standby_missions > 0:
				man.standby_missions -= 1
