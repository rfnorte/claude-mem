class_name MissionPlayerDef
extends Resource
## A side of a mission: civilization, starting stock and age, and who plays it.
## Player 1 is the human; others are computer players.

## AI of a computer player: none (only the mission's triggers move it), a
## fixed level, or `follow` = the difficulty the player chose for the mission.
const AI_NONE: StringName = &"none"
const AI_FOLLOW: StringName = &"follow"

@export var id: int = 1
@export var civ: StringName = &""
@export var name_key: String = ""
@export var ai: StringName = AI_NONE
@export var age: int = 1
@export var food: int = 0
@export var wood: int = 0
@export var stone: int = 0
@export var gold: int = 0
