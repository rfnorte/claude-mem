class_name CivilizationDef
extends Resource
## A civilization (GDD §8): shared roster plus bonuses, unique unit, building
## and technologies, gaps in the tree and its own architecture. Pure data: the
## same code plays every civilization.

@export var id: StringName = &""
@export var name_key: String = ""
## Motto shown under the name ("A Muralha e o Ouro").
@export var motto_key: String = ""
## One translation key per bonus, in the order of `modifiers`/`effects` (interface only).
@export var bonus_keys: Array[String] = []
## Bonuses active from the start of the match.
@export var modifiers: Array[ModifierDef] = []
@export var effects: Array[EffectDef] = []
## Exclusive content (each def also names this civ in its `civ` field).
@export var unique_units: Array[StringName] = []
@export var unique_buildings: Array[StringName] = []
@export var unique_techs: Array[StringName] = []
## Gaps of the tree: shared content this civilization never gets.
@export var disabled_techs: Array[StringName] = []
@export var disabled_units: Array[StringName] = []
@export var disabled_buildings: Array[StringName] = []
## Visual set of the buildings (presentation; ART_GUIDELINES §8).
@export var architecture: StringName = &""
## Accent colour of the civilization in the interface (not the team colour).
@export var accent: Color = Color.WHITE
