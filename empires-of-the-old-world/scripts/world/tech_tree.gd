class_name TechTree
extends RefCounted
## What a player may train, build and research now (CIVILIZATIONS.md §3), read
## by the command handlers and the interface alike. Each query returns OK (the
## empty StringName) or the first reason it is not available, in this order:
## another civilization's content, a gap of the civilization's tree, already
## researched or queued, the age, the prerequisites, the buildings an age needs.

const OK: StringName = &""
const OTHER_CIV: StringName = &"other_civilization"
const DISABLED: StringName = &"disabled"
const RESEARCHED: StringName = &"researched"
const QUEUED: StringName = &"queued"
const AGE: StringName = &"age"
const PREREQUISITE: StringName = &"prerequisite"
const BUILDINGS: StringName = &"buildings"
const UNKNOWN: StringName = &"unknown"


## `unit_id` is the first unit of a line (as buildings list it).
static func unit_status(world: World, player_id: int, unit_id: StringName) -> StringName:
	var def: UnitDef = world.unit_defs.get_by_id(unit_id) as UnitDef
	var player: PlayerState = world.get_player(player_id)
	if def == null or player == null:
		return UNKNOWN
	var civ: CivilizationDef = player.stats.civ if player.stats != null else null
	if not def.civ.is_empty() and def.civ != player.civ:
		return OTHER_CIV
	if civ != null and civ.disabled_units.has(unit_id):
		return DISABLED
	return AGE if def.age > player.age else OK


static func building_status(world: World, player_id: int, building_id: StringName) -> StringName:
	var def: BuildingDef = world.map.obstacle_defs.get_by_id(building_id) as BuildingDef
	var player: PlayerState = world.get_player(player_id)
	if def == null or player == null:
		return UNKNOWN
	var civ: CivilizationDef = player.stats.civ if player.stats != null else null
	if not def.civ.is_empty() and def.civ != player.civ:
		return OTHER_CIV
	if civ != null and civ.disabled_buildings.has(building_id):
		return DISABLED
	return AGE if def.age > player.age else OK


static func tech_status(world: World, player_id: int, tech_id: StringName) -> StringName:
	var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
	var player: PlayerState = world.get_player(player_id)
	if def == null or player == null:
		return UNKNOWN
	var visibility: StringName = tech_visibility(world, player, def)
	if visibility != OK:
		return visibility
	if is_queued(world, player_id, tech_id):
		return QUEUED
	if def.age > player.age:
		return AGE
	for required: StringName in def.prerequisites:
		if not player.has_researched(required):
			return PREREQUISITE
	if def is AgeDef:
		var age_def: AgeDef = def
		if age_buildings(world, player_id, age_def.age) < age_def.required_buildings:
			return BUILDINGS
	return OK


## OK while the tech can still be researched by this player at some point.
static func tech_visibility(world: World, player: PlayerState, def: TechDef) -> StringName:
	if not def.civ.is_empty() and def.civ != player.civ:
		return OTHER_CIV
	if player.has_researched(def.id):
		return RESEARCHED
	if is_disabled(world, player, def.id):
		return DISABLED
	return OK


## A gap of the tree, directly or through a prerequisite that is one.
static func is_disabled(world: World, player: PlayerState, tech_id: StringName, depth: int = 0) -> bool:
	var civ: CivilizationDef = player.stats.civ if player.stats != null else null
	if civ != null and civ.disabled_techs.has(tech_id):
		return true
	var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
	if def == null or depth > 8:
		return def == null
	for required: StringName in def.prerequisites:
		if is_disabled(world, player, required, depth + 1):
			return true
	return false


static func is_queued(world: World, player_id: int, tech_id: StringName) -> bool:
	for building: Building in world.get_buildings():
		if building.owner == player_id and building.queue.has(tech_id):
			return true
	return false


## Distinct finished buildings of `age` that count for advancing (GDD §7).
static func age_buildings(world: World, player_id: int, age: int) -> int:
	var kinds: Dictionary[StringName, bool] = {}
	for building: Building in world.get_buildings():
		if building.owner == player_id and building.complete and building.def.counts_for_age and building.def.age == age:
			kinds[building.def.id] = true
	return kinds.size()


## Lines the building trains that the player can ever have (not other civs' nor gaps),
## each as the player's latest upgrade, in the building's order.
static func trainable_at(world: World, building: Building) -> Array[StringName]:
	var result: Array[StringName] = []
	var stats: PlayerStats = world.stats_of(building.owner)
	for line_id: StringName in building.def.trains:
		var status: StringName = unit_status(world, building.owner, line_id)
		if status == OK or status == AGE:
			result.append(stats.current_unit(line_id))
	return result


## Technologies the building offers the player that are not done nor out of
## its reach for good (other civs, gaps), in menu order.
static func researchable_at(world: World, building: Building) -> Array[StringName]:
	var player: PlayerState = world.get_player(building.owner)
	var result: Array[StringName] = []
	if player == null:
		return result
	for tech_id: StringName in building.def.researches:
		var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
		if def != null and tech_visibility(world, player, def) == OK:
			result.append(tech_id)
	return result
