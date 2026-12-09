class_name CivCapture
extends RefCounted
## F6 visual QA scene for WorldCapture: one row per civilization (owners 1–4),
## each with a barracks, a house, its own buildings (drawn in its architecture)
## and its unique units and a horse archer in front. Pure set-up; WorldCapture shoots it.

const CIVS: Array[StringName] = [&"civ.byzantine", &"civ.viking", &"civ.mongol", &"civ.chinese"]
const AREA: Vector2i = Vector2i(20, 22)
const ROW_STEP: int = 5
const UNITS_PER_ROW: int = 4
const COMMON: Array[StringName] = [&"building.barracks", &"building.house"]
## A common unit shown after the unique ones (F10: the new horse archer line).
const SHOWN_COMMON_UNIT: StringName = &"unit.horse_archer"


## Builds the rows near `near`; returns the top-left cell of the area, or
## Locomotion.NO_CELL when there is no room.
static func build_showcase(session: GameSession, near: Vector2i) -> Vector2i:
	var world: World = session.simulation.world
	var site: Vector2i = MatchSetup.find_site(world, AREA, near)
	if site == Locomotion.NO_CELL:
		return site
	for index: int in CIVS.size():
		var owner_id: int = index + 1
		if world.get_player(owner_id) == null:
			session.simulation.add_player(owner_id)
		world.set_civilization(owner_id, CIVS[index])
		_build_row(session, owner_id, site + Vector2i(0, index * ROW_STEP))
	return site


static func centre_of(site: Vector2i) -> Vector2:
	return Vector2(site) + Vector2(AREA) * 0.5


static func _build_row(session: GameSession, owner_id: int, row: Vector2i) -> void:
	var world: World = session.simulation.world
	var civ: CivilizationDef = world.civ_defs.get_by_id(world.get_player(owner_id).civ) as CivilizationDef
	var x: int = 0
	var buildings: Array[StringName] = COMMON.duplicate()
	buildings.append_array(civ.unique_buildings)
	for building_id: StringName in buildings:
		var def: BuildingDef = world.stats_of(owner_id).building(building_id)
		if def == null:
			continue
		world.add_building(def, owner_id, row + Vector2i(x, 0), true)
		x += def.footprint.x + 1
	var units: Array[StringName] = civ.unique_units.duplicate()
	units.append(SHOWN_COMMON_UNIT)
	for index: int in UNITS_PER_ROW:
		var unit_id: StringName = units[index % units.size()]
		session.simulation.spawn_units(unit_id, owner_id, row + Vector2i(x + index, 1), 1)
