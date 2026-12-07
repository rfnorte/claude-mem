class_name PlayerStats
extends RefCounted
## Effective defs of one player (TECHNICAL_ARCHITECTURE §6.3, ADR-040): the
## base defs with the civilization's bonuses and the researched technologies
## applied (ModifierMath), plus the non-stat effects and the unit upgrades.
## Derived state, never saved: rebuilt from the civilization and the
## researched list whenever they change, so systems read plain defs at no
## extra cost per tick. Defs no modifier touches are the shared base defs.

var civ: CivilizationDef = null

var _units: Dictionary[StringName, UnitDef] = {}
var _buildings: Dictionary[StringName, BuildingDef] = {}
var _techs: Dictionary[StringName, TechDef] = {}
## Unit id -> the unit it was upgraded to (one step; current_unit follows the chain).
var _upgrades: Dictionary[StringName, StringName] = {}
## EffectDef.Type -> summed value.
var _effects: Dictionary[int, float] = {}
## Base catalogs (not the World itself: the World owns this object, a
## reference back would be a cycle and leak).
var _unit_defs: DefCatalog
var _building_defs: DefCatalog
var _tech_defs: DefCatalog


func _init(world: World) -> void:
	_unit_defs = world.unit_defs
	_building_defs = world.map.obstacle_defs
	_tech_defs = world.tech_defs


## Recomputes everything from `civ_def` (may be null) and the researched techs, in order.
func rebuild(civ_def: CivilizationDef, researched: Array[StringName]) -> void:
	civ = civ_def
	_units.clear()
	_buildings.clear()
	_techs.clear()
	_upgrades.clear()
	_effects.clear()
	var modifiers: Array[ModifierDef] = []
	var effects: Array[EffectDef] = []
	if civ != null:
		modifiers.append_array(civ.modifiers)
		effects.append_array(civ.effects)
	for tech_id: StringName in researched:
		var tech_def: TechDef = _tech_defs.get_by_id(tech_id) as TechDef
		if tech_def != null:
			modifiers.append_array(tech_def.modifiers)
			effects.append_array(tech_def.effects)
	for gained: EffectDef in effects:
		if gained.type == EffectDef.Type.UPGRADE_UNIT:
			_upgrades[gained.from_id] = gained.to_id
		else:
			_effects[gained.type] = _effects.get(gained.type, 0.0) + gained.value
	if modifiers.is_empty():
		return
	_apply_all(_unit_defs, &"unit", modifiers, _units)
	_apply_all(_building_defs, &"building", modifiers, _buildings)
	_apply_all(_tech_defs, &"tech", modifiers, _techs)


func unit(unit_id: StringName) -> UnitDef:
	var effective: UnitDef = _units.get(unit_id)
	return effective if effective != null else _unit_defs.get_by_id(unit_id) as UnitDef


func building(building_id: StringName) -> BuildingDef:
	var effective: BuildingDef = _buildings.get(building_id)
	return effective if effective != null else _building_defs.get_by_id(building_id) as BuildingDef


func tech(tech_id: StringName) -> TechDef:
	var effective: TechDef = _techs.get(tech_id)
	return effective if effective != null else _tech_defs.get_by_id(tech_id) as TechDef


## The latest upgrade of `unit_id` the player has (itself when none).
func current_unit(unit_id: StringName) -> StringName:
	var current: StringName = unit_id
	var guard: int = 0
	while _upgrades.has(current) and guard < 8:
		current = _upgrades[current]
		guard += 1
	return current


func is_upgraded(unit_id: StringName) -> bool:
	return _upgrades.has(unit_id)


## Summed value of the non-stat effects of `type` (0 when the player has none).
func effect(type: EffectDef.Type) -> float:
	return _effects.get(type, 0.0)


## Number of defs changed by modifiers (diagnostics and tests).
func modified_count() -> int:
	return _units.size() + _buildings.size() + _techs.size()


static func _apply_all(catalog: DefCatalog, kind: StringName, modifiers: Array[ModifierDef], into: Dictionary) -> void:
	for def_id: StringName in catalog.ids():
		var def: Resource = catalog.get_by_id(def_id)
		if kind == &"building" and not def is BuildingDef:
			continue
		var matching: Array[ModifierDef] = ModifierMath.matching(modifiers, kind, def)
		if not matching.is_empty():
			into[def_id] = ModifierMath.apply(def, matching)
