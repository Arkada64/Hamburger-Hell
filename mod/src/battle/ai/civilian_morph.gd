class_name CivilianMorph
extends Node

# Chance that a civilian, once out of the player's view, becomes an enemy.
# Never installed for the Warlordz campaign.

const START_DELAY: = 8.0
const CHECK_EVERY: = 1.0
const MIN_DISTANCE: = 12.0

var battle: Battle
var _enemy: = Soldier.Faction.GPA
var _left: = 1
var _clock: = 0.0
var _check: = 0.0


func configure(owner: Battle, enemy: Soldier.Faction, count: int) -> void :
	battle = owner
	_enemy = enemy
	_left = maxi(1, count)
	set_process(true)


func _ready() -> void :
	name = "CivilianMorph"


func _process(delta: float) -> void :
	if battle == null or not is_instance_valid(battle) or not battle.is_inside_tree():
		set_process(false)
		return
	if _left <= 0:
		set_process(false)
		return
	if battle.get("_finished") or int(battle.get("_outcome")) >= 0:
		return
	if Soldier.player_faction == Soldier.Faction.WARLORD:
		set_process(false)
		return
	_clock += delta
	if _clock < START_DELAY:
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK_EVERY
	var player: Variant = battle.get("player")
	if not is_instance_valid(player):
		return
	var camera: Camera3D = null
	if player is Player:
		camera = (player as Player).camera
	if camera == null:
		camera = get_viewport().get_camera_3d()
	if camera == null:
		return
	var at_player: Vector3 = (player as Node3D).global_position
	for node in get_tree().get_nodes_in_group(Groups.CIVILIANS):
		var civilian: = node as Civilian
		if civilian == null or civilian.dead or civilian.puppet:
			continue
		if civilian.global_position.distance_to(at_player) < MIN_DISTANCE:
			continue
		if _in_view(civilian, camera):
			continue
		if battle.morph_civilian(civilian, _enemy):
			_left -= 1
			return


func _in_view(civilian: Civilian, camera: Camera3D) -> bool:
	var point: = civilian.global_position + Vector3.UP * 0.9
	if not camera.is_position_in_frustum(point):
		return false
	if camera.global_position.distance_to(point) > 70.0:
		return false
	var space: PhysicsDirectSpaceState3D = battle.get_world_3d().direct_space_state
	var ray: = PhysicsRayQueryParameters3D.create(camera.global_position, point, 1)
	return space.intersect_ray(ray).is_empty()
