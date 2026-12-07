class_name CombatFixture
extends RefCounted
## Battles for the F5 tests: an open grass map, players 1 and 2, armies
## placed in blocks facing each other, and helpers to run a fight to its end.

const PLAYER: int = 1
const ENEMY: int = 2
const MILITIA: StringName = &"unit.militia"
const SPEARMAN: StringName = &"unit.spearman"
const ARCHER: StringName = &"unit.archer"
const SKIRMISHER: StringName = &"unit.skirmisher"
const SCOUT: StringName = &"unit.scout"
const KNIGHT: StringName = &"unit.knight"
const RAM: StringName = &"unit.ram"
const CATAPULT: StringName = &"unit.catapult"
const VILLAGER: StringName = &"unit.villager"
const BARRACKS: StringName = &"building.barracks"
const HOUSE: StringName = &"building.house"
const TOWN_CENTER: StringName = &"building.town_center"


## Both players start in the last age (F6): the F5 battles are sandboxes of
## the whole roster; the age rules have their own tests (test_research).
static func simulation(size: Vector2i = Vector2i(48, 48), age: int = PlayerState.LAST_AGE) -> MatchSimulation:
	var sim: MatchSimulation = MatchSimulation.create(WorldMap.create_default(size), World.load_unit_defs())
	sim.add_player(PLAYER)
	sim.add_player(ENEMY)
	sim.world.get_player(PLAYER).age = age
	sim.world.get_player(ENEMY).age = age
	return sim


static func unit_def(sim: MatchSimulation, def_id: StringName) -> UnitDef:
	return sim.world.unit_defs.get_by_id(def_id) as UnitDef


static func unit(sim: MatchSimulation, def_id: StringName, owner: int, cell: Vector2i) -> Entity:
	var entity: Entity = sim.world.add_unit(unit_def(sim, def_id), owner, cell)
	PopulationSystem.recount(sim.world)
	return entity


## `count` units in a block `columns` wide whose top-left cell is `origin`,
## filled row by row from the left (from the right when `mirrored`, so two
## armies facing each other have the same shape).
static func army(sim: MatchSimulation, def_id: StringName, owner: int, origin: Vector2i, count: int,
		columns: int = 5, mirrored: bool = false) -> Array[Entity]:
	var units: Array[Entity] = []
	for i: int in count:
		var column: int = columns - 1 - i % columns if mirrored else i % columns
		units.append(unit(sim, def_id, owner, origin + Vector2i(column, i / columns)))
	return units


## How many units of `def_id` a budget buys (total cost of one unit).
static func count_for(sim: MatchSimulation, def_id: StringName, budget: int) -> int:
	var total: int = 0
	for amount: int in unit_def(sim, def_id).cost.values():
		total += amount
	return ceili(budget / float(total))


static func building(sim: MatchSimulation, def_id: StringName, owner: int, origin: Vector2i, complete: bool = true) -> Building:
	var def: BuildingDef = sim.world.map.obstacle_defs.get_by_id(def_id) as BuildingDef
	var placed: Building = sim.world.add_building(def, owner, origin, complete)
	PopulationSystem.recount(sim.world)
	return placed


static func ids(units: Array[Entity]) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for entity: Entity in units:
		result.append(entity.id)
	return result


static func alive(sim: MatchSimulation, owner: int) -> int:
	var count: int = 0
	for entity: Entity in sim.world.get_entities():
		count += 1 if entity.owner == owner else 0
	return count


## Steps until one side has no units left (or `max_ticks`); returns the events seen.
static func fight(sim: MatchSimulation, max_ticks: int = 4000) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for _tick: int in max_ticks:
		sim.step()
		events.append_array(sim.world.drain_events())
		if alive(sim, PLAYER) == 0 or alive(sim, ENEMY) == 0:
			break
	return events


## Like fight(), but survivors that stand idle out of sight of every enemy for
## `quiet` ticks are ordered to attack the nearest enemy (sight is not the
## subject of the counter tests).
static func battle(sim: MatchSimulation, max_ticks: int = 6000, quiet: int = 40) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var calm: int = 0
	for _tick: int in max_ticks:
		sim.step()
		var drained: Array[Dictionary] = sim.world.drain_events()
		events.append_array(drained)
		calm = 0 if not events_of(drained, &"unit_damaged").is_empty() else calm + 1
		if alive(sim, PLAYER) == 0 or alive(sim, ENEMY) == 0:
			break
		if calm >= quiet:
			engage(sim)
			calm = 0
	return events


## Orders every unit without a target to attack the nearest enemy unit.
static func engage(sim: MatchSimulation) -> void:
	for entity: Entity in sim.world.get_entities():
		if entity.owner <= 0 or entity.combat.has_target() or not entity.def.attacks_units:
			continue
		var nearest: Entity = null
		for other: Entity in sim.world.get_entities():
			if other.owner > 0 and other.owner != entity.owner and (nearest == null or
					entity.position.distance_to(other.position) < entity.position.distance_to(nearest.position)):
				nearest = other
		if nearest != null:
			sim.submit(AttackCommand.new(entity.owner, PackedInt32Array([entity.id]), nearest.id))


static func events_of(events: Array[Dictionary], type: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in events:
		if event["type"] == type:
			found.append(event)
	return found


## True when no two units hold the same cell (ADR-019 occupancy invariant).
static func cells_exclusive(world: World) -> bool:
	var seen: Dictionary[Vector2i, int] = {}
	for entity: Entity in world.get_entities():
		var cell: Vector2i = entity.locomotion.step_to if entity.locomotion.stepping else entity.get_cell()
		if seen.has(cell):
			return false
		seen[cell] = entity.id
	return true
