extends GutTest
## UnitFactory: free walkable cells near a point, same region, behaviour state.


func test_spawns_on_free_walkable_cells() -> void:
	var world: World = World.new(WorldMap.create_default(Vector2i(16, 16)), World.load_unit_defs())
	world.map.set_terrain(Vector2i(5, 5), &"terrain.water")
	var def: UnitDef = world.unit_defs.get_by_id(&"unit.villager") as UnitDef
	var units: Array[Entity] = UnitFactory.spawn_group(world, def, 1, Vector2i(5, 5), 9)
	assert_eq(units.size(), 9)
	var seen: Dictionary[Vector2i, bool] = {}
	for entity: Entity in units:
		var cell: Vector2i = entity.get_cell()
		assert_true(world.map.is_walkable(cell))
		assert_false(seen.has(cell))
		seen[cell] = true
		assert_lte(absi(cell.x - 5), 2)


func test_respects_region_and_limits() -> void:
	var world: World = World.new(WorldMap.create_default(Vector2i(16, 16)), World.load_unit_defs())
	for y: int in 16:
		world.map.set_terrain(Vector2i(3, y), &"terrain.mountain")
	var def: UnitDef = world.unit_defs.get_by_id(&"unit.villager") as UnitDef
	var units: Array[Entity] = UnitFactory.spawn_group(world, def, 1, Vector2i(1, 8), 60, 4)
	for entity: Entity in units:
		assert_lt(entity.get_cell().x, 3, "stays on the spawn side")
	assert_eq(units.size(), 27, "3 columns x 9 rows within radius 4")


func test_behaviour_state_follows_locomotion() -> void:
	var entity: Entity = Entity.new(1, UnitDef.new(), 1, Vector2i.ZERO)
	assert_eq(UnitBehaviourSystem.state_of(entity), Entity.State.IDLE)
	entity.locomotion.status = Locomotion.Status.WAITING
	assert_eq(UnitBehaviourSystem.state_of(entity), Entity.State.WAITING)
	entity.locomotion.status = Locomotion.Status.FOLLOWING
	assert_eq(UnitBehaviourSystem.state_of(entity), Entity.State.MOVING)
	entity.locomotion.status = Locomotion.Status.IDLE
	entity.locomotion.stepping = true
	assert_eq(UnitBehaviourSystem.state_of(entity), Entity.State.MOVING)
