class_name ReserveMods
extends RefCounted

# Reserve-level extras for generated campaign missions. Every extra is a chance,
# never a guarantee, and is rolled from campaign/order identity so a reload keeps
# the same result. Tune these tables to make extras more or less common.

const LEVEL_UNDER: Array[int] = [6, 15, 30]
const LEVEL_MAX: = 3

const ENEMY_EXTRA_CHANCE: Array[float] = [0.0, 0.22, 0.38, 0.52]
const ENEMY_EXTRA_SHARE: Array[float] = [0.0, 0.05, 0.08, 0.11]
const ENEMY_EXTRA_MAX: Array[int] = [0, 2, 4, 5]

# Campaign "enemy extras" setting. It scales the extra enemy roll and cap.
# Chances stay below 100% at every level.
const ENEMY_SIZE_NAMES: Array[String] = ["NORMAL", "LARGE", "HUGE"]
const ENEMY_SIZE_CHANCE: Array[float] = [1.0, 1.35, 1.7]
const ENEMY_SIZE_SHARE: Array[float] = [1.0, 1.4, 1.8]
const ENEMY_SIZE_CAP: Array[float] = [1.0, 1.5, 2.0]
const ENEMY_EXTRA_CHANCE_MAX: = 0.9

static func enemy_size_level(value: int) -> int:
	return clampi(value, 0, ENEMY_SIZE_NAMES.size() - 1)

const COUNTER_CHANCE: Array[float] = [0.0, 0.1, 0.18, 0.28]
const COUNTER_WAVES_MAX: Array[int] = [0, 2, 2, 2]
const COUNTER_SECOND_CHANCE: = 0.35
const COUNTER_SHARE: = 0.2
const COUNTER_MIN: = 2
const COUNTER_MAX: = 6

const ARTILLERY_CHANCE: Array[float] = [0.0, 0.1, 0.18, 0.28]

const TRAP_CHANCE: Array[float] = [0.0, 0.12, 0.2, 0.28]
const PATROL_CHANCE: Array[float] = [0.0, 0.1, 0.18, 0.26]
const CAMP_CHANCE: Array[float] = [0.0, 0.08, 0.15, 0.22]

const CIVILIAN_MORPH_CHANCE: Array[float] = [0.0, 0.1, 0.18, 0.28]

const DEFENSE_EXTRA_WAVE_CHANCE: Array[float] = [0.0, 0.12, 0.2, 0.3]
const DEFENSE_EXTRA_WAVE_FALL: = 0.45
const DEFENSE_EXTRA_WAVES_MAX: = 3

const EXTRA_LEVELS_EXCLUDED: Array[String] = [
	"res://src/levels/beach/beach.tscn",
	"res://src/levels/tunnel_ambush/tunnel_ambush.tscn",
	"res://src/levels/tank_assault/tank_assault.tscn",
	"res://src/levels/river_assault/river_assault.tscn",
	"res://src/levels/mountain_descent/mountain_descent.tscn",
	"res://src/levels/trek/trek.tscn",
]


static func level(garrison: int) -> int:
	var men: = maxi(0, garrison)
	var rank: = 0
	for threshold: int in LEVEL_UNDER:
		if men >= threshold:
			rank += 1
	return mini(rank, LEVEL_MAX)


static func level_for_province(province: Province) -> int:
	return level(province.garrison) if province != null else 0


static func roll(campaign: Campaign, order: BattleOrder, tag: String) -> float:
	var rng: = RandomNumberGenerator.new()
	var identity: = "reserve:%s:%d:%d:%d:%d" % [tag, campaign.rng_seed, campaign.turn, 
		order.target, int(order.kind)]
	rng.seed = absi(identity.hash()) % 2147483647
	return rng.randf()


static func apply(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	brief.reserve_level = 0
	if campaign == null or order == null or brief == null or brief.sides.is_empty():
		return
	if order.target < 0 or order.target >= campaign.map.provinces.size():
		return
	brief.reserve_level = level_for_province(campaign.map.provinces[order.target])
	if brief.reserve_level <= 0:
		return
	if order.side_mission != null or order.opening or brief.spectator or brief.mirror:
		return
	if brief.mode not in [BattleBrief.Mode.ASSAULT, BattleBrief.Mode.DEFENSE]:
		return
	_apply_enemy_extra(campaign, order, brief)
	_apply_defense_waves(campaign, order, brief)
	_apply_counterattack(campaign, order, brief)
	if _extras_fit(brief):
		_apply_artillery(campaign, order, brief)
		_apply_field_extras(campaign, order, brief)
		_apply_civilian_morph(campaign, order, brief)


static func _extras_fit(brief: BattleBrief) -> bool:
	return brief.level not in EXTRA_LEVELS_EXCLUDED


static func _apply_enemy_extra(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	var rank: = brief.reserve_level
	var size: = enemy_size_level(campaign.enemy_size)
	var chance: = minf(ENEMY_EXTRA_CHANCE[rank] * ENEMY_SIZE_CHANCE[size], ENEMY_EXTRA_CHANCE_MAX)
	if roll(campaign, order, "enemy-extra") >= chance:
		return
	var side: = brief.sides[0]
	var players: = maxi(1, brief.player_count())
	var share: = ENEMY_EXTRA_SHARE[rank] * ENEMY_SIZE_SHARE[size] * (1.0 + 0.15 * (players - 1))
	var extra: = maxi(1, roundi(side.count * share))
	var cap: = ceili(ENEMY_EXTRA_MAX[rank] * ENEMY_SIZE_CAP[size]) + maxi(0, players - 1)
	side.count += clampi(extra, 1, cap)


static func defense_wave_size(brief: BattleBrief) -> int:
	if brief.sides.is_empty():
		return 0
	var share: = brief.second_wave_share if brief.second_wave_share > 0.0 else Knobs.DEFENSE_WAVE_SHARE
	return maxi(1, roundi(brief.sides[0].count * share))


static func _apply_defense_waves(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	if brief.mode != BattleBrief.Mode.DEFENSE or brief.second_wave_after <= 0.0:
		return
	if brief.second_wave_share <= 0.0 or EnemyArrival.wanted(brief):
		return
	var rank: = brief.reserve_level
	var chance: = DEFENSE_EXTRA_WAVE_CHANCE[rank]
	var waves: = 0
	for index: int in DEFENSE_EXTRA_WAVES_MAX:
		if roll(campaign, order, "defense-wave-%d" % index) >= chance:
			break
		waves += 1
		chance *= DEFENSE_EXTRA_WAVE_FALL
	if waves <= 0:
		return
	brief.extra_waves = waves
	brief.extra_wave_count = defense_wave_size(brief)


static func _apply_counterattack(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	var rank: = brief.reserve_level
	if order.watched():
		return
	if roll(campaign, order, "counterattack") >= COUNTER_CHANCE[rank]:
		return
	var waves: = 1
	if COUNTER_WAVES_MAX[rank] >= 2 and roll(campaign, order, "counterattack-second") < COUNTER_SECOND_CHANCE:
		waves = 2
	brief.counterattack_waves = waves
	if brief.mode == BattleBrief.Mode.DEFENSE:
		brief.counterattack_count = defense_wave_size(brief)
	else:
		brief.counterattack_count = clampi(roundi(order.enemy_count * COUNTER_SHARE), COUNTER_MIN, COUNTER_MAX)


static func _apply_artillery(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	var rank: = brief.reserve_level
	if roll(campaign, order, "artillery") >= ARTILLERY_CHANCE[rank]:
		return
	if not FireMission.allowed(brief.sides[0].faction, FireMission.Kind.ARTILLERY):
		return
	brief.enemy_artillery = true


static func _apply_field_extras(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	var rank: = brief.reserve_level
	var warlord: = campaign.player == Soldier.Faction.WARLORD or brief.player_faction == Soldier.Faction.WARLORD
	brief.field_traps = not warlord and roll(campaign, order, "traps") < TRAP_CHANCE[rank]
	brief.field_patrol = roll(campaign, order, "patrol") < PATROL_CHANCE[rank]
	brief.field_camp = roll(campaign, order, "camp") < CAMP_CHANCE[rank]


static func _apply_civilian_morph(campaign: Campaign, order: BattleOrder, brief: BattleBrief) -> void :
	if campaign.player == Soldier.Faction.WARLORD or brief.player_faction == Soldier.Faction.WARLORD:
		return
	var rank: = brief.reserve_level
	if roll(campaign, order, "civilian-morph") >= CIVILIAN_MORPH_CHANCE[rank]:
		return
	brief.civilian_morph = true
	brief.civilian_morph_count = 1 if rank < 3 else 2
