class_name CampaignAlly extends Resource

# An allied company on the campaign map. Each company has a real roster of the
# player's faction, takes its turn after the player and before the enemy
# factions, and can auto-resolve its attacks or be played by its owner.

@export var id: = 0
@export var name: = ""
@export var strength: = 0
@export var men: Array[Man] = []
@export var play: = false
@export var target: = -1
@export var hold: = false
@export var last_result: = ""
@export var money: = -1
