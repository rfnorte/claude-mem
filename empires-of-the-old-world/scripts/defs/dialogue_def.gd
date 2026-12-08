class_name DialogueDef
extends Resource
## A short exchange shown in the dialogue box (CAMPAIGN.md §4). Important
## dialogues pause the game until the player has read them.

@export var id: StringName = &""
@export var pause: bool = false
@export var lines: Array[DialogueLineDef] = []
