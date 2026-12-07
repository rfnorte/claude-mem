extends GutTest
## Movement scenarios run through the full pipeline (MoveCommand -> handler ->
## path queue -> MovementSystem). The reservation invariants are checked on
## every tick: no two units ever claim the same cell.


func _rows(width: int, height: int) -> PackedStringArray:
	var rows: PackedStringArray = []
	for _y: int in height:
		rows.append(".".repeat(width))
	return rows


func _put(rows: PackedStringArray, cell: Vector2i, character: String) -> void:
	var row: String = rows[cell.y]
	rows[cell.y] = row.substr(0, cell.x) + character + row.substr(cell.x + 1)


func _stat(sim: MatchSimulation, key: StringName) -> float:
	var value: float = sim.world.stats.get(key, 0.0)
	return value


func _run(sim: MatchSimulation, max_ticks: int) -> void:
	var violation: String = NavFixture.run_until_idle(sim, max_ticks)
	assert_eq(violation, "", "reservation invariants")
	assert_true(NavFixture.all_idle(sim.world), "all units finished within %d ticks" % max_ticks)


func test_open_terrain_single_unit() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(32, 32)))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 2)])
	NavFixture.move(sim, ids, Vector2i(20, 2))
	_run(sim, 400)
	assert_eq(sim.world.get_entity(ids[0]).get_cell(), Vector2i(20, 2))
	assert_eq(sim.world.get_entity(ids[0]).position, Vector2(20.5, 2.5))
	# 18 cells at 1.8 cells/s = 10 s = 200 ticks (+1 for the path request, +1 to arrive).
	assert_almost_eq(sim.world.tick_count, 202, 3)
	assert_eq(sim.world.occupancy.destination_owner(Vector2i(20, 2)), UnitOccupancy.NONE, "released on arrival")


func test_with_obstacles_wall_and_trees() -> void:
	var rows: PackedStringArray = _rows(24, 24)
	for y: int in range(0, 20):
		_put(rows, Vector2i(10, y), "#")
	var world_map: WorldMap = NavFixture.map_from_rows(rows)
	world_map.place_obstacle(&"obstacle.tree", Vector2i(12, 21))
	world_map.place_obstacle(&"obstacle.tree", Vector2i(12, 22))
	var sim: MatchSimulation = NavFixture.simulation(world_map)
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 2)])
	NavFixture.move(sim, ids, Vector2i(18, 2))
	_run(sim, 1200)
	assert_eq(sim.world.get_entity(ids[0]).get_cell(), Vector2i(18, 2))


func test_many_units_same_destination() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(40, 40)))
	var cells: Array[Vector2i] = NavFixture.block(Vector2i(2, 2), Vector2i(5, 4))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, cells)
	NavFixture.move(sim, ids, Vector2i(30, 30))
	_run(sim, 1500)
	var final: Dictionary[int, Vector2i] = NavFixture.cells_of(sim.world)
	var seen: Dictionary[Vector2i, bool] = {}
	for unit_id: int in final:
		assert_false(seen.has(final[unit_id]))
		seen[final[unit_id]] = true
		assert_lte((final[unit_id] - Vector2i(30, 30)).length_squared(), 25, "compact around the target")
	assert_true(seen.has(Vector2i(30, 30)))
	gut.p("20 to one target: %d ticks, repaths %d, swaps %d, priority swaps %d, pushes %d, settled %d" % [
			sim.world.tick_count, _stat(sim, &"repaths"), _stat(sim, &"swaps"), _stat(sim, &"priority_swaps"),
			_stat(sim, &"pushes"), _stat(sim, &"settled_near")])
	assert_eq(_stat(sim, &"give_ups"), 0.0, str(sim.world.drain_events().filter(
			func(e: Dictionary) -> bool: return e["type"] == &"unit_stuck")))


func test_groups_crossing_in_opposite_directions() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(40, 24)))
	var left: PackedInt32Array = NavFixture.spawn_at(sim, NavFixture.block(Vector2i(2, 8), Vector2i(3, 4)))
	var right: PackedInt32Array = NavFixture.spawn_at(sim, NavFixture.block(Vector2i(33, 8), Vector2i(3, 4)))
	NavFixture.move(sim, left, Vector2i(35, 10))
	NavFixture.move(sim, right, Vector2i(4, 10))
	_run(sim, 1500)
	for unit_id: int in left:
		assert_gt(sim.world.get_entity(unit_id).get_cell().x, 28, "left group crossed")
	for unit_id: int in right:
		assert_lt(sim.world.get_entity(unit_id).get_cell().x, 10, "right group crossed")
	assert_eq(_stat(sim, &"give_ups"), 0.0)


func test_head_on_in_single_lane_corridor() -> void:
	var rows: PackedStringArray = _rows(20, 16)
	for x: int in 20:
		_put(rows, Vector2i(x, 4), "#")
		_put(rows, Vector2i(x, 6), "#")
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.map_from_rows(rows))
	var a: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 5)])
	var b: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(16, 5)])
	NavFixture.move(sim, a, Vector2i(15, 5))
	NavFixture.move(sim, b, Vector2i(3, 5))
	_run(sim, 600)
	assert_eq(sim.world.get_entity(a[0]).get_cell(), Vector2i(15, 5))
	assert_eq(sim.world.get_entity(b[0]).get_cell(), Vector2i(3, 5))
	assert_gt(_stat(sim, &"swaps"), 0.0)


func test_corridor_blocked_by_idle_units() -> void:
	var rows: PackedStringArray = _rows(20, 16)
	for x: int in 20:
		_put(rows, Vector2i(x, 4), "#")
		_put(rows, Vector2i(x, 6), "#")
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.map_from_rows(rows))
	var idle: PackedInt32Array = NavFixture.spawn_at(sim, NavFixture.line(Vector2i(7, 5), 3))
	var walker: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 5)])
	NavFixture.move(sim, walker, Vector2i(16, 5))
	_run(sim, 800)
	assert_eq(sim.world.get_entity(walker[0]).get_cell(), Vector2i(16, 5))
	for i: int in idle.size():
		assert_eq(sim.world.get_entity(idle[i]).get_cell(), Vector2i(7 + i, 5), "pushed unit walked back")
	assert_gt(_stat(sim, &"pushes"), 0.0)


func test_forty_units_through_two_cell_gap() -> void:
	var rows: PackedStringArray = _rows(48, 40)
	for y: int in 40:
		if y != 19 and y != 20:
			_put(rows, Vector2i(24, y), "#")
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.map_from_rows(rows))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, NavFixture.block(Vector2i(4, 15), Vector2i(8, 5)))
	NavFixture.move(sim, ids, Vector2i(38, 20))
	sim.step(1)
	var ideal_ticks: float = _ideal_ticks(sim, ids)
	_run(sim, 3000)
	for unit_id: int in ids:
		assert_gt(sim.world.get_entity(unit_id).get_cell().x, 24, "unit %d crossed the gap" % unit_id)
	gut.p("40 through gap: %d ticks (%.2fx the slowest unobstructed unit, %d), repaths %d, swaps %d, priority swaps %d, settled %d, give_ups %d" % [
			sim.world.tick_count, sim.world.tick_count / ideal_ticks, ideal_ticks, _stat(sim, &"repaths"), _stat(sim, &"swaps"),
			_stat(sim, &"priority_swaps"), _stat(sim, &"settled_near"), _stat(sim, &"give_ups")])
	assert_lt(sim.world.tick_count / ideal_ticks, 3.0, "congestion overhead bounded")
	assert_eq(_stat(sim, &"give_ups"), 0.0)


## Ticks the slowest unit would need alone (its own path to its slot, no other units).
func _ideal_ticks(sim: MatchSimulation, ids: PackedInt32Array) -> float:
	var worst: float = 0.0
	for unit_id: int in ids:
		var entity: Entity = sim.world.get_entity(unit_id)
		var path: Array[Vector2i] = sim.navigator.grid.find_path(entity.get_cell(), entity.locomotion.destination)
		var length: float = 0.0
		for i: int in range(1, path.size()):
			length += Vector2(path[i] - path[i - 1]).length()
		worst = maxf(worst, length / entity.def.speed / SimClock.TICK_SECONDS)
	return worst


func test_unreachable_destination_goes_to_nearest_reachable_cell() -> void:
	var rows: PackedStringArray = _rows(32, 24)
	for y: int in 24:
		for x: int in range(16, 32):
			_put(rows, Vector2i(x, y), "~")
	for y: int in range(8, 13):
		for x: int in range(24, 29):
			_put(rows, Vector2i(x, y), ".")
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.map_from_rows(rows))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 10), Vector2i(2, 11)])
	NavFixture.move(sim, ids, Vector2i(26, 10))
	_run(sim, 800)
	for unit_id: int in ids:
		assert_eq(sim.world.get_entity(unit_id).get_cell().x, 15, "waits on the near shore")
	assert_eq(_stat(sim, &"paths_failed"), 0.0, "never asks A* for the impossible")


func test_enclosed_unit_and_blocked_target_cell() -> void:
	var rows: PackedStringArray = _rows(16, 16)
	for cell: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		_put(rows, cell, "#")
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.map_from_rows(rows))
	var trapped: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(0, 0)])
	var free: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(8, 8)])
	NavFixture.move(sim, trapped, Vector2i(10, 10))
	NavFixture.move(sim, free, Vector2i(1, 1))
	_run(sim, 400)
	assert_eq(sim.world.get_entity(trapped[0]).get_cell(), Vector2i(0, 0), "nothing reachable: stays")
	var free_cell: Vector2i = sim.world.get_entity(free[0]).get_cell()
	assert_true(sim.world.map.is_walkable(free_cell))
	assert_lte((free_cell - Vector2i(1, 1)).length_squared(), 2, "next to the mountain")


func test_dynamic_obstacle_forces_repath() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(32, 16)))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 5)])
	NavFixture.move(sim, ids, Vector2i(20, 5))
	sim.step(20)
	for y: int in range(0, 12):
		sim.world.map.set_terrain(Vector2i(12, y), &"terrain.mountain")
	_run(sim, 800)
	assert_eq(sim.world.get_entity(ids[0]).get_cell(), Vector2i(20, 5))
	assert_gt(_stat(sim, &"repaths_static"), 0.0)


func test_destination_blocked_after_order() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(32, 16)))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 5)])
	NavFixture.move(sim, ids, Vector2i(20, 5))
	sim.step(10)
	sim.world.map.place_obstacle(&"obstacle.tree", Vector2i(20, 5))
	_run(sim, 800)
	var cell: Vector2i = sim.world.get_entity(ids[0]).get_cell()
	assert_ne(cell, Vector2i(20, 5))
	assert_lte((cell - Vector2i(20, 5)).length_squared(), 2)


func test_queued_orders_and_stop() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(32, 32)))
	var ids: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 2)])
	NavFixture.move(sim, ids, Vector2i(8, 2))
	NavFixture.move(sim, ids, Vector2i(8, 8), true)
	_run(sim, 800)
	assert_eq(sim.world.get_entity(ids[0]).get_cell(), Vector2i(8, 8))
	NavFixture.move(sim, ids, Vector2i(25, 8))
	sim.step(30)
	sim.submit(StopCommand.new(NavFixture.PLAYER, ids))
	_run(sim, 100)
	var stopped: Entity = sim.world.get_entity(ids[0])
	assert_lt(stopped.get_cell().x, 25)
	assert_gt(stopped.get_cell().x, 8)
	assert_eq(stopped.position, Entity.cell_centre(stopped.get_cell()), "finished the step on a cell centre")


func test_orders_for_other_players_units_are_ignored() -> void:
	var sim: MatchSimulation = NavFixture.simulation(NavFixture.open_map(Vector2i(16, 16)))
	var enemy: PackedInt32Array = NavFixture.spawn_at(sim, [Vector2i(2, 2)], 2)
	NavFixture.move(sim, enemy, Vector2i(10, 10))
	sim.step(5)
	assert_eq(sim.world.get_entity(enemy[0]).get_cell(), Vector2i(2, 2))
	assert_eq(_stat(sim, &"commands_rejected"), 1.0)


func test_faster_unit_type_uses_same_system() -> void:
	var world_map: WorldMap = NavFixture.open_map(Vector2i(32, 16))
	var rider: UnitDef = UnitDef.new()
	rider.id = &"unit.test_rider"
	rider.speed = 3.6
	rider.tags = [&"cavalry"]
	var villager: UnitDef = load("res://data/units/villager.tres")
	var sim: MatchSimulation = MatchSimulation.create(world_map, DefCatalog.from_defs([villager, rider]))
	var slow: Entity = sim.world.add_unit(villager, 1, Vector2i(2, 2))
	var fast: Entity = sim.world.add_unit(rider, 1, Vector2i(2, 6))
	NavFixture.move(sim, PackedInt32Array([slow.id]), Vector2i(20, 2))
	NavFixture.move(sim, PackedInt32Array([fast.id]), Vector2i(20, 6))
	sim.step(110)
	assert_eq(fast.get_cell(), Vector2i(20, 6), "twice as fast: arrives in ~100 ticks")
	assert_lt(slow.get_cell().x, 13)


func test_determinism_and_save_load_mid_run() -> void:
	var first: String = _scripted_run(-1)
	var second: String = _scripted_run(-1)
	assert_eq(first, second, "same inputs, same state")
	for reload_tick: int in [0, 2, 60]:
		assert_eq(_scripted_run(reload_tick), first, "save/load at tick %d does not change the outcome" % reload_tick)


## 30 units in two groups on a generated map; a small path budget keeps the
## request queue busy. Optionally saves and reloads the match at `reload_tick`.
func _scripted_run(reload_tick: int) -> String:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(48, 48), 77)
	var world_map: WorldMap = MapGenerator.new().generate(request)
	var sim: MatchSimulation = NavFixture.simulation(world_map)
	sim.navigator.budget_per_tick = 4
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in sim.spawn_units(NavFixture.VILLAGER, NavFixture.PLAYER, Vector2i(24, 24), 30):
		ids.append(entity.id)
	NavFixture.move(sim, ids.slice(0, 15), Vector2i(8, 10))
	NavFixture.move(sim, ids.slice(15), Vector2i(40, 38))
	for tick: int in 460:
		if tick == reload_tick:
			var data: Dictionary = JSON.parse_string(JSON.stringify(sim.to_dict()))
			sim = MatchSimulation.from_dict(data, world_map.terrains, world_map.obstacle_defs, sim.world.unit_defs)
			sim.navigator.budget_per_tick = 4
		if tick == 60:
			NavFixture.move(sim, ids.slice(0, 10), Vector2i(40, 10))
		sim.step()
	return sim.world.state_hash()
