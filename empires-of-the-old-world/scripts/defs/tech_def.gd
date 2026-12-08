class_name TechDef
extends Resource
## A technology researched in a building (CIVILIZATIONS.md §3): paid when
## queued, applied when finished, for the researching player only.

@export var id: StringName = &""
@export var name_key: String = ""
## Short description of the effect shown in the interface (translation key).
@export var description_key: String = ""
## Classification for modifiers and the interface: &"economy", &"military", &"age"...
@export var tags: Array[StringName] = []
## Paid when queued (resource id -> amount), refunded in full if cancelled.
@export var cost: Dictionary[StringName, int] = {}
## Seconds of research at work rate 1.
@export var research_time: float = 30.0
## Age the player must have reached (1 = Foundation).
@export var age: int = 1
## Technologies that must be researched first.
@export var prerequisites: Array[StringName] = []
## Empty = every civilization; otherwise only this one (unique technology).
@export var civ: StringName = &""
@export var modifiers: Array[ModifierDef] = []
@export var effects: Array[EffectDef] = []
## Position among the buttons of a building (ascending).
@export var menu_order: int = 0
## Interface icon (an id of assets/ui/icons.json, F8); empty: the book (ages: the age icon).
@export var icon: StringName = &""


func is_age() -> bool:
	return false
