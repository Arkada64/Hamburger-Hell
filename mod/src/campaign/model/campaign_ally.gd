class_name CampaignAlly extends Resource

# An allied task force on the campaign map. It fights on the player's side and
# takes its turn after the player and before the enemy factions.

@export var id: = 0
@export var name: = ""
@export var strength: = 0
@export var target: = -1
@export var hold: = false
@export var last_result: = ""
