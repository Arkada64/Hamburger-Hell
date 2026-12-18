class_name ReserveArtillery
extends Node

# Chance-based enemy artillery for missions that do not normally have it.
# It uses the normal FireMission path so warnings, shells, and damage stay fair.

const FIRST_DELAY: = Vector2(35.0, 65.0)
const GAP: = Vector2(50.0, 85.0)
const RETRY: = 5.0
const MAX_SALVOS: = 3

var battle: Battle
var faction: = Soldier.Faction.GPA
var _rng: = RandomNumberGenerator.new()
var _next: = 0.0
var _left: = 0
var _clock: = 0.0
var _started: = false


func configure(owner: Battle, enemy: Soldier.Faction, level: int) -> void :
	battle = owner
	faction = enemy
	_left = clampi(1 + level / 2, 1, MAX_SALVOS)
	var brief: = BattleBrief.current
	var seed_value: = 0
	if brief != null:
		seed_value = brief.terrain_seed + int(brief.time_of_day * 100.0) + int(enemy) * 131
	_rng.seed = absi(seed_value) + 911
	_next = _rng.randf_range(FIRST_DELAY.x, FIRST_DELAY.y)
	set_process(true)


func _ready() -> void :
	name = "ReserveArtillery"


func _process(delta: float) -> void :
	if battle == null or not is_instance_valid(battle) or not battle.is_inside_tree():
		set_process(false)
		return
	if battle.get("_finished") or int(battle.get("_outcome")) >= 0:
		set_process(false)
		return
	if _left <= 0 or not BattleBrief.current:
		if _left <= 0:
			set_process(false)
		return
	_clock += delta
	if _clock < _next:
		return
	var target: = _target()
	if not target.is_finite():
		_next = _clock + RETRY
		return
	if not FireMission.allowed(faction, FireMission.Kind.ARTILLERY) or not FireMission.can_call(faction):
		_next = _clock + RETRY
		return
	var heading: = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
	if not FireMission.call_in(battle, faction, FireMission.Kind.ARTILLERY, target, heading, null, 
			FireMission.ENEMY_ROUNDS):
		_next = _clock + RETRY
		return
	_left -= 1
	MessageLog.post(battle.get_tree(), "Enemy artillery incoming", 0.0, MessageLog.Tone.WARNING)
	_next = _clock + _rng.randf_range(GAP.x, GAP.y)


func _target() -> Vector3:
	var player: Variant = battle.get("player")
	if is_instance_valid(player):
		var at: Vector3 = (player as Node3D).global_position
		if is_finite(at.x) and is_finite(at.z):
			return at
	var squad: Variant = battle.get("_squad")
	if squad != null and squad is Squad:
		var next: Soldier = (squad as Squad).next_man()
		if is_instance_valid(next):
			return next.global_position
	return Vector3.INF
