class_name UnitDef
extends Resource
## Static data of a unit type (villager, soldiers, archers, cavalry...).
## Behaviour is generic: a new unit type is a new .tres, not new code.

@export var id: StringName = &""
@export var name_key: String = ""
## Classification used by rules, selection and (later) modifiers: &"villager", &"infantry", &"cavalry"...
@export var tags: Array[StringName] = []
@export var max_hp: int = 25
## Movement speed in cells per second on terrain with move_cost 1.0.
@export_range(0.1, 6.0, 0.05) var speed: float = 1.8
## Movement class for pathfinding rules (T-05: larger units may need clearance later).
@export var movement_class: StringName = &"foot"
## Key of the visual set used by the presentation layer.
@export var visual_id: StringName = &""

@export_group("Tech tree")
## Age the player must have reached to train it (1 = Foundation).
@export var age: int = 1
## Empty = every civilization; otherwise only this one (unique unit).
@export var civ: StringName = &""
## First unit of the upgrade line this unit belongs to (empty = it is the first).
## Buildings list the first unit; the player trains the latest upgrade.
@export var line: StringName = &""

@export_group("Work")
## Resources carried per trip (0 = cannot gather).
@export var carry_capacity: int = 0
## Multiplier on the source's gather rate.
@export var gather_multiplier: float = 1.0
## Extra multiplier per resource type (resource id -> factor); missing = 1.
## Gatherers list the four resources so bonuses can scale them.
@export var gather_bonus: Dictionary[StringName, float] = {}
@export var can_build: bool = false
## Population used by one unit (0 for animals).
@export var population_cost: int = 1
## Hunting: map object left where the animal is taken (empty = not huntable).
@export var harvest_obstacle: StringName = &""

@export_group("Production")
## Paid when the unit is queued (resource id -> amount), refunded in full if cancelled.
@export var cost: Dictionary[StringName, int] = {}
## Seconds of production in a building (GAME_BALANCE §3.2).
@export var train_time: float = 20.0

@export_group("Combat")
## Damage per hit before armour, by type (COMBAT.md §2). Both 0 = cannot attack.
@export var attack_melee: int = 0
@export var attack_pierce: int = 0
@export var armor_melee: int = 0
@export var armor_pierce: int = 0
## Extra damage against targets carrying a tag (tag -> bonus), e.g. spears vs &"cavalry".
@export var attack_bonus: Dictionary[StringName, int] = {}
## Reach in cells, measured between centres; 0 = melee (adjacent cells, diagonals included).
@export var attack_range: float = 0.0
## Targets closer than this (cells, between centres) cannot be shot (area weapons).
@export var attack_min_range: float = 0.0
## Seconds between the starts of two attacks.
@export var attack_cooldown: float = 2.0
## Seconds from the start of an attack to the hit or the release of the projectile.
@export var attack_windup: float = 0.4
## Projectile speed in cells per second (ranged units only).
@export var projectile_speed: float = 0.0
## Area of the hit in cells (0 = single target). Area hits also damage own units.
@export var area_radius: float = 0.0
## Radius in cells within which an idle unit notices enemies.
@export var sight: float = 6.0
## Extra share of the attack while below half hit points (0.25 = +25%).
@export var low_hp_attack_bonus: float = 0.0
## Idle units engage enemies in sight on their own and strike back when hit.
@export var auto_attack: bool = false
## False for units that only attack buildings (rams).
@export var attacks_units: bool = true

@export_group("Support")
## Radius in cells of the unit's support aura (0 = none). Allied units in it
## receive the bonuses below; auras of the same kind do not stack (the
## strongest counts). Applied by the AuraSystem (COMBAT.md §8).
@export var aura_radius: float = 0.0
## Tags a unit needs to receive the aura (any of them); empty = every allied unit.
@export var aura_tags: Array[StringName] = []
## Extra melee attack of the units in the aura.
@export var aura_attack: int = 0
## Extra share of speed of the units in the aura (0.1 = +10%).
@export var aura_speed: float = 0.0
## Extra attack range while within fortified_radius cells of one of its owner's
## completed buildings tagged "fortification".
@export var fortified_range: float = 0.0
@export var fortified_radius: float = 0.0


func can_attack() -> bool:
	return attack_melee + attack_pierce > 0


func is_ranged() -> bool:
	return attack_range > 0.0


## Id of the first unit of its upgrade line.
func line_id() -> StringName:
	return id if line.is_empty() else line


func gather_factor(resource_type: StringName) -> float:
	return gather_multiplier * gather_bonus.get(resource_type, 1.0)


func has_support() -> bool:
	return aura_radius > 0.0 and (aura_attack > 0 or aura_speed > 0.0)
