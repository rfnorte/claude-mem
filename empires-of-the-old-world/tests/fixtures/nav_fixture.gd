class_name NavFixture
extends RefCounted
## Builds small deterministic maps and simulations for navigation tests.
## Map strings: '.' grass, '#' mountain (blocked), '~' water (blocked), 's' sand.

const VILLAGER: StringName = &"unit.villager"
const PLAYER: int = 1


## Map from rows of characters (all rows the same width, at least 16x16 after padding with grass).
static func map_from_rows(rows: PackedStringArray, size: Vector2i = Vector2i.ZERO) -> WorldMap:
	var map_size: Vector2i = size
	if map_size == Vector2i.ZERO:
		map_size = Vector2i(maxi(rows[0].length(), WorldMap.MIN_SIZE), maxi(rows.size(), WorldMap.MIN_SIZE))
	var world_map: WorldMap = WorldMap.create_default(map_size)
	for y: int in rows.size():
		for x: int in rows[y].length():
			match rows[y][x]:
				"#":
					world_map.set_terrain(Vector2i(x, y), &"terrain.mountain")
				"~":
					world_map.set_terrain(Vector2i(x, y), &"terrain.water")
				"s":
					world_map.set_terrain(Vector2i(x, y), &"terrain.sand")
	return world_map


static func open_map(size: Vector2i) -> WorldMap:
	return WorldMap.create_default(size)


static func simulation(world_map: WorldMap) -> MatchSimulation:
	return MatchSimulation.create(world_map, World.load_unit_defs())


static func spawn_at(sim: MatchSimulation, cells: Array[Vector2i], player: int = PLAYER) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	var def: UnitDef = sim.world.unit_defs.get_by_id(VILLAGER) as UnitDef
	for cell: Vector2i in cells:
		ids.append(sim.world.add_unit(def, player, cell).id)
	return ids


static func move(sim: MatchSimulation, ids: PackedInt32Array, target: Vector2i, queued: bool = false) -> void:
	sim.submit(MoveCommand.new(PLAYER, ids, target, queued))


## Runs until every unit is idle (or max_ticks). Checks the reservation
## invariants every tick; returns the first violation found, or "".
static func run_until_idle(sim: MatchSimulation, max_ticks: int) -> String:
	for _i: int in max_ticks:
		sim.step()
		var violation: String = check_invariants(sim.world)
		if not violation.is_empty():
			return "tick %d: %s" % [sim.world.tick_count, violation]
		if all_idle(sim.world):
			return ""
	return ""


static func all_idle(world: World) -> bool:
	for entity: Entity in world.get_entities():
		if entity.locomotion.is_active() or entity.locomotion.stepping:
			return false
	return true


## Every unit holds exactly the cell it claims (current cell, or step target),
## no two units claim the same cell and nobody stands on a blocked cell.
static func check_invariants(world: World) -> String:
	var claimed: Dictionary[Vector2i, int] = {}
	for entity: Entity in world.get_entities():
		var loco: Locomotion = entity.locomotion
		var cell: Vector2i = loco.step_to if loco.stepping else entity.get_cell()
		if claimed.has(cell):
			return "units %d and %d both claim %s" % [claimed[cell], entity.id, cell]
		claimed[cell] = entity.id
		if world.occupancy.occupant(cell) != entity.id:
			return "unit %d claims %s but occupancy says %d" % [entity.id, cell, world.occupancy.occupant(cell)]
		if not loco.stepping and not world.map.is_walkable(cell):
			return "unit %d stands on blocked cell %s" % [entity.id, cell]
	return ""


static func cells_of(world: World) -> Dictionary[int, Vector2i]:
	var result: Dictionary[int, Vector2i] = {}
	for entity: Entity in world.get_entities():
		result[entity.id] = entity.get_cell()
	return result


static func line(from: Vector2i, count: int, step: Vector2i = Vector2i(1, 0)) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i: int in count:
		cells.append(from + step * i)
	return cells


static func block(origin: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			cells.append(origin + Vector2i(x, y))
	return cells
