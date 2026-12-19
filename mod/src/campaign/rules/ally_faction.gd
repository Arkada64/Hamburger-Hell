class_name AllyFaction
extends RefCounted

# Allied companies on the campaign map. Each company is a real roster of the
# player's faction. The host picks 0, 1, 2 or 3 companies before the campaign starts.
# Each company keeps its own treasury for recruits and rank upgrades.
# Each company picks an enemy province next to the player's ground, or holds,
# and attacks during its own turn after the player ends the turn and before
# enemy factions act. A company's owner chooses PLAY to fight the attack with
# the company roster or AUTO to resolve it with the roster's strength.

const ENABLED: = true
const COUNTS: Array[int] = [0, 1, 2, 3]
const DEFAULT_COUNT: = 0
const START_MEN: = 8
const MAX_MEN: = 12
const RECRUIT_PER_TURN: = 1
const RECRUIT_EXTRA_CHANCE: = 0.5
const START_MONEY: = 100
const INCOME_PER_TURN: = 30

const NAMES: Dictionary[int, Array] = {
	Soldier.Faction.US: ["1ST CAVALRY CO", "RIVERINE CO", "RANGER CO", "DELTA PATROL CO"],
	Soldier.Faction.GPA: ["1ST RIFLE CO", "DELTA GUARD CO", "HIGHLAND CO", "CITY BRIGADE CO"],
	Soldier.Faction.WARLORD: ["TRAIL BAND CO", "VALLEY RAIDERS", "BORDER GUARD CO", "JUNGLE COLUMN CO"],
}


static func normalize_count(value: int) -> int:
	return clampi(value, 0, 3)


static func count_label(value: int) -> String:
	var count: = normalize_count(value)
	return "NO COMP" if count == 0 else "%d COMP" % count


static func count_accessibility(value: int) -> String:
	var count: = normalize_count(value)
	return "no allied companies" if count == 0 else "%d allied companies" % count


static func setup(campaign: Campaign, count: = -1) -> void:
	if not ENABLED or campaign == null or not campaign.allies.is_empty():
		return
	var wanted: = normalize_count(campaign.ally_count if count < 0 else count)
	campaign.ally_count = wanted
	var names: Array = NAMES.get(campaign.player, NAMES[Soldier.Faction.US])
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("ally-setup:%d:%d:%d" % [campaign.rng_seed, int(campaign.player), wanted]).hash()
	var taken: Array[Man] = []
	taken.append_array(campaign.army)
	for i in mini(wanted, names.size()):
		var ally: = CampaignAlly.new()
		ally.id = i
		ally.name = str(names[i])
		ally.target = -1
		ally.play = false
		ally.hold = false
		ally.money = START_MONEY
		campaign.allies.append(ally)
		_fill_roster(campaign, ally, rng, START_MEN, taken)


static func ensure(campaign: Campaign) -> void:
	if not ENABLED or campaign == null:
		return
	if campaign.allies.is_empty():
		setup(campaign, campaign.ally_count)
		return
	var taken: Array[Man] = []
	taken.append_array(campaign.army)
	for ally in campaign.allies:
		if ally != null:
			taken.append_array(ally.men)
	var rng: = RandomNumberGenerator.new()
	rng.seed = ("ally-rosters:%d:%d" % [campaign.rng_seed, campaign.ally_count]).hash()
	for ally in campaign.allies:
		if ally == null:
			continue
		if ally.men.is_empty():
			var wanted: = clampi(ally.strength if ally.strength > 0 else START_MEN, START_MEN, MAX_MEN)
			_fill_roster(campaign, ally, rng, wanted, taken)
		if ally.money < 0:
			ally.money = START_MONEY
		ally.strength = ally.men.size()


static func fit(ally: CampaignAlly) -> Array[Man]:
	var out: Array[Man] = []
	if ally == null:
		return out
	for man in ally.men:
		if man != null and not man.on_standby():
			out.append(man)
	return out


static func recruit_count(ally: CampaignAlly) -> int:
	if ally == null:
		return 0
	return maxi(0, MAX_MEN - ally.men.size())


static func take_turn(campaign: Campaign, rng: RandomNumberGenerator) -> Array[BattleOrder]:
	var orders: Array[BattleOrder] = []
	if not ENABLED or campaign == null:
		return orders
	ensure(campaign)
	var used: Array[int] = []
	for ally in campaign.allies:
		if ally == null:
			continue
		ally.money += INCOME_PER_TURN
		_train(campaign, ally)
		_recruit(campaign, ally, rng)
		var remote_owned: = _guest_commands(ally.id)
		if ally.hold:
			ally.target = -1
			ally.last_result = "HOLDING"
			continue
		var target_id: = -1
		if _target_allowed(campaign, ally.target) and not used.has(ally.target):
			target_id = ally.target
		elif not remote_owned:
			target_id = _pick_target(campaign, ally, rng, used)
		if target_id < 0:
			ally.target = -1
			ally.last_result = "NO ORDER" if remote_owned else "WAITING"
			continue
		ally.target = target_id
		used.append(target_id)
		var order: = attack_order(campaign, ally, target_id, rng)
		if order == null:
			ally.last_result = "NO MEN"
			continue
		if ally.play:
			var place: = campaign.map.provinces[target_id].name.to_upper()
			ally.last_result = "ATTACKING %s" % place
			orders.append(order)
		else:
			auto_resolve_order(campaign, order, rng)
	return orders


static func attack_order(campaign: Campaign, ally: CampaignAlly, target_id: int,
		rng: RandomNumberGenerator) -> BattleOrder:
	if not ENABLED or campaign == null or ally == null or not _target_allowed(campaign, target_id):
		return null
	var men: = fit(ally)
	if men.is_empty():
		return null
	var province: = campaign.map.provinces[target_id]
	var way: = Orders.default_insertion(campaign, province)
	var order: = BattleOrder.new()
	order.kind = BattleOrder.Kind.ASSAULT
	order.insertion = way
	order.men.assign(men)
	order.from = Orders.origin(campaign, target_id)
	order.target = target_id
	order.time_of_day = Briefing.BOATS_HOUR if way == BattleOrder.Insertion.ASSAULT_BOATS else BattleOrder.NOON
	order.enemy_faction = province.owner
	province.garrison = Orders.encounter_garrison(campaign, province)
	order.enemy_count = province.garrison
	order.enemy_dug_in = province.works()
	order.ally_id = ally.id
	if province.contest_by != Province.NO_OWNER:
		order.third_faction = province.contest_by
		order.third_count = province.contest_strength
	elif campaign.map.touches_all_three(target_id):
		var third: = Campaign.bystander(campaign.player, province.owner)
		if not campaign.state(third).eliminated and rng.randf() < Knobs.THREE_WAY_CHANCE:
			order.third_faction = third
			order.third_count = Knobs.THREE_WAY_MEN
	Briefing.prepare_civilian_order(campaign, order)
	return order


static func auto_resolve_order(campaign: Campaign, order: BattleOrder,
		rng: RandomNumberGenerator) -> void:
	if campaign == null or order == null:
		return
	var result: = Resolver.auto_resolve(campaign, order, rng)
	Aftermath.apply(campaign, order, result)


static func _fill_roster(campaign: Campaign, ally: CampaignAlly, rng: RandomNumberGenerator,
		count: int, taken: Array[Man]) -> void:
	var roles: = Roster.roles(campaign.player)
	for i in count:
		var role: int = roles[rng.randi() % roles.size()] if not roles.is_empty() else 0
		var man: = Roster.enlist(campaign, rng, ally.men, taken, role)
		taken.append(man)
	ally.strength = ally.men.size()


static func _train(campaign: Campaign, ally: CampaignAlly) -> void:
	if ally.money < Knobs.PRICE_RANK_UP:
		return
	var pick: Man
	for man in ally.men:
		if man == null or man.loadout == null or man.loadout.gear >= Loadout.Gear.HEAVY:
			continue
		if pick == null or man.loadout.gear < pick.loadout.gear:
			pick = man
	if pick == null:
		return
	ally.money -= Knobs.PRICE_RANK_UP
	Roster.promote(campaign.player, pick, (pick.loadout.gear + 1) as Loadout.Gear)


static func _recruit(campaign: Campaign, ally: CampaignAlly, rng: RandomNumberGenerator) -> void:
	if ally.men.size() >= MAX_MEN:
		return
	var count: = RECRUIT_PER_TURN + (1 if rng.randf() < RECRUIT_EXTRA_CHANCE else 0)
	count = mini(count, MAX_MEN - ally.men.size())
	if count <= 0:
		return
	var taken: Array[Man] = []
	taken.append_array(campaign.army)
	for other in campaign.allies:
		if other != null:
			taken.append_array(other.men)
	var roles: = Roster.roles(campaign.player)
	for i in count:
		var afford: Array[int] = []
		for role: int in roles:
			if ally.money >= Economy.price_of(role):
				afford.append(role)
		if afford.is_empty():
			break
		var role: int = afford[rng.randi() % afford.size()]
		ally.money -= Economy.price_of(role)
		var man: = Roster.enlist(campaign, rng, ally.men, taken, role)
		taken.append(man)
	ally.strength = ally.men.size()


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
