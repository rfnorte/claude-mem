extends SceneTree
## Economy benchmark (Phase F4): tick cost with N villagers working, measured,
## not assumed (rules/performance.md). Also checks, at the end of every run,
## that no resource was created or lost (stock + loads + sources constant) and
## that nothing went negative.
##   godot --headless --path . -s res://tests/performance/bench_economy.gd [-- --ticks=1200]
## Each run also prints the mean cost of every system of the tick (ms).
## Scenarios (open 128² map, one player):
##  - "recolha": 45% wood (forest with lanes, 4 lumber camps), 20% gold and 10%
##    stone (mines + mining camps), 25% fields (one farmer each, 4 mills);
##  - "construção": one house foundation per 5 villagers, 5 builders each.

const MAP_SIZE: int = 128
const COUNTS: Array[int] = [100, 250, 500]
const PLAYER: int = 1
const VILLAGER: StringName = &"unit.villager"
const TYPES: Array[StringName] = [&"food", &"wood", &"stone", &"gold"]

var _ticks: int = 1200
var _breakdown: PackedStringArray = PackedStringArray()


## Wraps a system of the tick to accumulate its wall-clock cost (measurement only).
class TimedSystem extends SimSystem:
	var inner: SimSystem
	var usec: int = 0

	func _init(wrapped: SimSystem) -> void:
		inner = wrapped

	func tick(world: World) -> void:
		var started: int = Time.get_ticks_usec()
		inner.tick(world)
		usec += Time.get_ticks_usec() - started


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ticks="):
			_ticks = arg.get_slice("=", 1).to_int()
	_run.call_deferred()


func _run() -> void:
	print("[bench] map %d² · %d ticks per run (%.0f s of game)" % [MAP_SIZE, _ticks, _ticks * SimClock.TICK_SECONDS])
	print("| Cenário | Aldeões | Tick médio (ms) | Tick p95 (ms) | Tick máx (ms) | Comida | Madeira | Pedra | Ouro | Edifícios concluídos | Conservação |")
	print("|---|---|---|---|---|---|---|---|---|---|---|")
	for count: int in COUNTS:
		_gather_scenario(count)
		_build_scenario(count)
	print("")
	print("Custo médio por sistema (ms/tick): " + ", ".join(_systems_header()))
	for line: String in _breakdown:
		print(line)
	quit()


func _systems_header() -> PackedStringArray:
	var names: PackedStringArray = []
	for system: SimSystem in _new_simulation().world.systems:
		names.append(_system_name(system))
	return names


func _system_name(system: SimSystem) -> String:
	var script: Script = system.get_script()
	return script.get_global_name() if not script.get_global_name().is_empty() else script.resource_path.get_file()


func _new_simulation() -> MatchSimulation:
	var sim: MatchSimulation = MatchSimulation.create(WorldMap.create_default(Vector2i(MAP_SIZE, MAP_SIZE)), World.load_unit_defs())
	sim.add_player(PLAYER)
	_place(sim, &"building.town_center", Vector2i(60, 60), true)
	return sim


func _place(sim: MatchSimulation, def_id: StringName, origin: Vector2i, complete: bool) -> Building:
	var def: BuildingDef = sim.world.map.obstacle_defs.get_by_id(def_id) as BuildingDef
	return sim.world.add_building(def, PLAYER, origin, complete)


func _gather_scenario(count: int) -> void:
	var sim: MatchSimulation = _new_simulation()
	var targets: Array[int] = []  # one source id per gatherer, filled by the layouts below
	var spawn_cells: Array[Vector2i] = []
	_lay_forest(sim, int(count * 0.45), targets, spawn_cells)
	_lay_mines(sim, &"obstacle.gold_mine", Vector2i(2, 2), 4, int(count * 0.2), targets, spawn_cells)
	_lay_mines(sim, &"obstacle.stone_mine", Vector2i(2, 1), 90, count - targets.size() - int(count * 0.25), targets, spawn_cells)
	_lay_fields(sim, count - targets.size(), targets, spawn_cells)
	for i: int in targets.size():
		var unit: Entity = sim.spawn_units(VILLAGER, PLAYER, spawn_cells[i], 1)[0]
		sim.submit(GatherCommand.new(PLAYER, PackedInt32Array([unit.id]), targets[i]))
	_measure("recolha", sim)


func _build_scenario(count: int) -> void:
	var sim: MatchSimulation = _new_simulation()
	for i: int in count / 5:
		var house: Building = _place(sim, &"building.house", Vector2i(64 + (i % 20) * 3, 40 + (i / 20) * 3), false)
		var ids: PackedInt32Array = PackedInt32Array()
		for unit: Entity in sim.spawn_units(VILLAGER, PLAYER, house.origin + Vector2i(0, 2), 5):
			ids.append(unit.id)
		sim.submit(BuildCommand.new(PLAYER, ids, house.id))
	_measure("construção", sim)


## Forest in the north-west: 2x2 clumps of trees with one-cell lanes; four lumber camps below it.
func _lay_forest(sim: MatchSimulation, gatherers: int, targets: Array[int], spawns: Array[Vector2i]) -> void:
	var trees: Array[int] = []
	for y: int in range(4, 40):
		for x: int in range(4, 56):
			if x % 3 != 2 and y % 3 != 2:
				trees.append(sim.world.map.place_obstacle(&"obstacle.tree", Vector2i(x, y)))
	for i: int in 4:
		_place(sim, &"building.lumber_camp", Vector2i(8 + i * 12, 42), true)
	for i: int in gatherers:
		targets.append(trees[trees.size() - 1 - (i * 7) % trees.size()])  # bottom rows first, spread out
		spawns.append(Vector2i(8 + (i % 4) * 12, 45))


## Rows of mines starting at `top` in the east, with mining camps just below.
func _lay_mines(sim: MatchSimulation, def_id: StringName, size: Vector2i, top: int, gatherers: int,
		targets: Array[int], spawns: Array[Vector2i]) -> void:
	var mines: Array[int] = []
	for row: int in 4:
		for column: int in 9:
			mines.append(sim.world.map.place_obstacle(def_id, Vector2i(72 + column * 6, top + row * 5)))
	for i: int in 4:
		_place(sim, &"building.mining_camp", Vector2i(75 + i * 12, top + 21), true)
	for i: int in gatherers:
		targets.append(mines[i % mines.size()])
		spawns.append(Vector2i(75 + (i % 4) * 12, top + 24))
	assert(size.x > 0)


## Fields in the south-west (one farmer each), four mills above them.
func _lay_fields(sim: MatchSimulation, farmers: int, targets: Array[int], spawns: Array[Vector2i]) -> void:
	for i: int in 4:
		_place(sim, &"building.mill", Vector2i(10 + i * 12, 78), true)
	for i: int in farmers:
		var field: Building = _place(sim, &"building.farm", Vector2i(4 + (i % 13) * 4, 84 + (i / 13) * 4), true)
		targets.append(field.id)
		spawns.append(field.origin + Vector2i(1, -1))


func _measure(label: String, sim: MatchSimulation) -> void:
	PopulationSystem.recount(sim.world)
	var timed: Array[TimedSystem] = []
	var wrapped: Array[SimSystem] = []
	for system: SimSystem in sim.world.systems:
		timed.append(TimedSystem.new(system))
		wrapped.append(timed.back())
	sim.world.systems = wrapped
	var before: Dictionary[StringName, int] = _totals(sim.world)
	var stock_before: Dictionary[StringName, int] = _stock(sim.world)
	var samples: PackedFloat64Array = PackedFloat64Array()
	for _tick: int in _ticks:
		var started: int = Time.get_ticks_usec()
		sim.step()
		samples.append((Time.get_ticks_usec() - started) / 1000.0)
	var stock_after: Dictionary[StringName, int] = _stock(sim.world)
	var conserved: bool = _totals(sim.world) == before and _no_negatives(sim.world)
	var sorted: PackedFloat64Array = samples.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in samples:
		total += value
	var completed: int = 0
	for building: Building in sim.world.get_buildings():
		completed += 1 if building.complete and building.def.id == &"building.house" else 0
	print("| %s | %d | %.2f | %.2f | %.2f | %d | %d | %d | %d | %d | %s |" % [label, sim.world.entity_count(),
		total / samples.size(), sorted[int(sorted.size() * 0.95)], sorted[sorted.size() - 1],
		stock_after[&"food"] - stock_before[&"food"], stock_after[&"wood"] - stock_before[&"wood"],
		stock_after[&"stone"] - stock_before[&"stone"], stock_after[&"gold"] - stock_before[&"gold"],
		completed, "ok" if conserved else "FALHOU"])
	var costs: PackedStringArray = []
	for system: TimedSystem in timed:
		costs.append("%.2f" % (system.usec / 1000.0 / _ticks))
	_breakdown.append("- %s %d: %s" % [label, sim.world.entity_count(), " · ".join(costs)])


func _stock(world: World) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	for resource_type: StringName in TYPES:
		amounts[resource_type] = world.get_player(PLAYER).stock.amount(resource_type)
	return amounts


## Stock + loads + what is left in the sources, per type.
func _totals(world: World) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = _stock(world)
	for entity: Entity in world.get_entities():
		if amounts.has(entity.work.carry_type):
			amounts[entity.work.carry_type] += entity.work.carry_amount
	for obstacle: MapObstacle in world.map.get_obstacles():
		if amounts.has(obstacle.def.resource_type):
			amounts[obstacle.def.resource_type] += world.resource_left(obstacle.id)
	return amounts


func _no_negatives(world: World) -> bool:
	for resource_type: StringName in TYPES:
		if world.get_player(PLAYER).stock.amount(resource_type) < 0:
			return false
	for entity: Entity in world.get_entities():
		if entity.work.carry_amount < 0:
			return false
	for obstacle: MapObstacle in world.map.get_obstacles():
		if world.resource_left(obstacle.id) < 0:
			return false
	return true
