class_name FieldLoot extends Node

# Battlefield pickup and resupply rules:
# - USE over a dead enemy swaps your primary for their gun and rolls 20-40 reserve rounds.
# - Walking over a dead body with a gun you carry rolls 10-20 reserve rounds once per body.
# - A nearby living ally with your current gun refills one full magazine when your reserve
#   is at half or less. Each ally can do this once per mission.

const GUN_REACH: = 2.6
const GUN_FACING: = 0.35
const BODY_HEIGHT: = 0.4
const CORPSE_REACH: = 2.0
const CORPSE_HEIGHT: = 1.5
const ALLY_REACH: = 4.5
const CORPSE_AMMO_MIN: = 10
const CORPSE_AMMO_MAX: = 20
const PICKUP_AMMO_MIN: = 20
const PICKUP_AMMO_MAX: = 40

const META_GUN_LOOTED: = &"field_loot_gun_looted"
const META_AMMO_LOOTED: = &"field_loot_ammo_looted"
const META_ALLY_RESUPPLY: = &"field_loot_ally_resupply"

var player: Player
var _label: GlyphText
var _offered_tick: = -1


func _ready() -> void :
	var hud: = Hud.new()
	add_child(hud)
	_label = MissionPrompt.create(hud)
	_label.hide()


func update_interaction(pressed: bool, hands_free: bool, prompt_ok: bool) -> bool:
	if player == null or player.dead:
		return false
	var weapon: = player.weapon
	if weapon == null or weapon.data == null:
		return false
	_corpse_ammo(weapon)
	_ally_resupply(weapon)
	if not prompt_ok:
		return false
	var target: = _pickup_target()
	if target == null:
		return false
	var gun: = target.loot_gun()
	if gun == null:
		return false
	_offered_tick = Engine.get_physics_frames()
	MissionPrompt.update(_label, &"use", "PICK UP %s" % _gun_name(gun))
	_label.show()
	if pressed and hands_free:
		target.set_meta(META_GUN_LOOTED, true)
		target.set_meta(META_AMMO_LOOTED, true)
		var rounds: = randi_range(PICKUP_AMMO_MIN, PICKUP_AMMO_MAX)
		weapon.pick_up(gun, rounds)
		MessageLog.post(get_tree(), "PICKED UP %s (+%d ROUNDS)" % [_gun_name(gun), rounds])
		_label.hide()
	return true


func _physics_process(_delta: float) -> void :
	if _label != null and _label.visible and Engine.get_physics_frames() - _offered_tick > 1:
		_label.hide()


func _pickup_target() -> Soldier:
	var best: Soldier
	var best_dot: = -INF
	var eye: = player.camera.global_position
	var forward: = - player.camera.global_basis.z
	for node in get_tree().get_nodes_in_group(Groups.ENEMIES):
		var soldier: = node as Soldier
		if soldier == null or not soldier.dead or not soldier.is_enemy():
			continue
		if soldier.has_meta(META_GUN_LOOTED) or soldier.loot_gun() == null:
			continue
		var at: = soldier.global_position + Vector3.UP * BODY_HEIGHT
		if eye.distance_to(at) > GUN_REACH:
			continue
		var dot: = forward.dot((at - eye).normalized())
		if dot < GUN_FACING:
			continue
		if best == null or dot > best_dot:
			best = soldier
			best_dot = dot
	return best


func _corpse_ammo(weapon: Weapon) -> void :
	for node in get_tree().get_nodes_in_group(Groups.ENEMIES):
		var soldier: = node as Soldier
		if soldier == null or not soldier.dead or soldier.has_meta(META_AMMO_LOOTED):
			continue
		var gun: = soldier.loot_gun()
		if gun == null or not weapon._magazines.has(gun):
			continue
		if Vector2(player.global_position.x - soldier.global_position.x,
				player.global_position.z - soldier.global_position.z).length() > CORPSE_REACH:
			continue
		if absf(player.global_position.y - soldier.global_position.y) > CORPSE_HEIGHT:
			continue
		var magazine: Magazine = weapon._magazines[gun]
		var limit: = weapon.max_reserve(gun)
		if magazine.reserve >= limit:
			continue
		var rounds: = mini(randi_range(CORPSE_AMMO_MIN, CORPSE_AMMO_MAX), limit - magazine.reserve)
		if rounds <= 0:
			continue
		magazine.reserve += rounds
		magazine.changed.emit(magazine.loaded, magazine.reserve)
		soldier.set_meta(META_AMMO_LOOTED, true)
		MessageLog.post(get_tree(), "+%d ROUNDS" % rounds)


func _ally_resupply(weapon: Weapon) -> void :
	var gun: = weapon.data
	if gun == null or gun.is_melee() or gun.is_binoculars() or gun.is_whistle():
		return
	if not weapon._magazines.has(gun):
		return
	var magazine: Magazine = weapon._magazines[gun]
	var limit: = weapon.max_reserve(gun)
	if magazine.reserve >= limit or float(magazine.reserve) > float(limit) / 2.0:
		return
	for node in get_tree().get_nodes_in_group(Groups.ENEMIES):
		var ally: = node as Soldier
		if ally == null or ally.dead or ally.is_enemy() or ally.faction != Soldier.player_faction:
			continue
		if ally.has_meta(META_ALLY_RESUPPLY) or ally.held_gun() != gun:
			continue
		if ally.global_position.distance_to(player.global_position) > ALLY_REACH:
			continue
		var rounds: = mini(gun.magazine_size, limit - magazine.reserve)
		if rounds <= 0:
			return
		magazine.reserve += rounds
		magazine.changed.emit(magazine.loaded, magazine.reserve)
		ally.set_meta(META_ALLY_RESUPPLY, true)
		MessageLog.post(get_tree(), "ALLY RESUPPLIED +%d ROUNDS" % rounds)
		return


func _gun_name(gun: WeaponData) -> String:
	var shown: = gun.display_name.strip_edges()
	return shown.to_upper() if not shown.is_empty() else "WEAPON"
