class_name ModifierDef
extends Resource
## One change to a stat of the defs it targets (TECHNICAL_ARCHITECTURE §6.3).
## Civilization bonuses and technologies are lists of these; the effective
## value of a stat for a player is (set or base + sum of adds) * product of muls,
## whatever order the modifiers were gained in (ModifierMath).

enum Op { ADD, MUL, SET }

## Kind of def changed: &"unit", &"building" or &"tech" (ages included).
@export var kind: StringName = &"unit"
## Defs targeted by id; with target_tags, a def matching either is targeted.
@export var target_ids: Array[StringName] = []
## Defs carrying any of these tags. Both lists empty = every def of the kind.
@export var target_tags: Array[StringName] = []
## Defs carrying any of these tags are left alone (e.g. &"ranged" for a melee bonus).
@export var exclude_tags: Array[StringName] = []
## Property of the def: &"max_hp", &"speed", &"cost", &"gather_bonus"...
@export var stat: StringName = &""
## Entry of a dictionary stat (&"gold" in cost); empty = every existing entry.
@export var key: StringName = &""
@export var op: Op = Op.ADD
@export var value: float = 0.0
