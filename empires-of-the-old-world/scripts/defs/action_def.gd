class_name ActionDef
extends Resource
## One step of the closed action catalogue (CAMPAIGN.md §2.2). Actions that
## change the world become Commands; the others change the mission state or
## tell the interface something (events).

@export var kind: StringName = &""
## Player concerned: owner of spawned units, receiver of resources, the side attacked...
@export var player: int = 1
## Object of the action: a dialogue, an objective, a def id, a resource, a variable, a timer, a note, a codex entry.
@export var target: StringName = &""
## Area of the mission where it happens (MissionAreaDef id).
@export var area: StringName = &""
## Tag given to spawned units, or the tagged units an order addresses.
@export var tag: StringName = &""
@export var value: float = 0.0
## spawn_units: multiply the count by the difficulty's spawn scale.
@export var scaled: bool = false
## Free text key (timer label, defeat reason...).
@export var text_key: String = ""
