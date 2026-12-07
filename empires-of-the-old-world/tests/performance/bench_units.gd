extends SceneTree
## Unit simulation benchmark (Phase F1★b): tick cost with N units moving on a
## generated map, measured, not assumed (rules/performance.md).
##   godot --headless --path . -s res://tests/performance/bench_units.gd [-- --ticks=600]
## Scenarios:
##  - "dispersos": units in 10 clusters, new random destinations every 5 s;
##  - "massa": every unit ordered to one point at once (worst case for the path queue).

const MAP_SIZE: int = 160
const SEED: int = 2024
const COUNTS: Array[int] = [100, 250, 500]
const CLUSTERS: int = 10
const REORDER_TICKS: int = 100

var _ticks: int = 600
var _budget: int = Navigator.DEFAULT_BUDGET


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--ticks="):
			_ticks = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--budget="):
			_budget = arg.get_slice("=", 1).to_int()
	_run.call_deferred()


func _run() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(MAP_SIZE, MAP_SIZE), SEED)
	var world_map: WorldMap = MapGenerator.new().generate(request)
	var started: int = Time.get_ticks_usec()
	var probe: MatchSimulation = MatchSimulation.create(world_map, World.load_unit_defs())
	var regions: int = probe.world.regions.region_count()
	print("[bench] map %d² · NavGrid+World build %.1f ms (%d regions) · %d ticks per run (%.0f s of game) · path budget %d/tick" % [
			MAP_SIZE, (Time.get_ticks_usec() - started) / 1000.0, regions, _ticks, _ticks * SimClock.TICK_SECONDS, _budget])
	print("| Cenário | Unidades | Tick médio (ms) | Tick p95 (ms) | Tick máx (ms) | Caminhos | A* médio (ms) | A* máx (ms) | Repaths | Trocas | Desistências |")
	print("|---|---|---|---|---|---|---|---|---|---|---|")
	for count: int in COUNTS:
		_scenario("dispersos", count, false)
		_scenario("massa", count, true)
	quit()


func _scenario(label: String, count: int, single_target: bool) -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(MAP_SIZE, MAP_SIZE), SEED)
	var sim: MatchSimulation = MatchSimulation.create(MapGenerator.new().generate(request), World.load_unit_defs())
	sim.navigator.budget_per_tick = _budget
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED + count
	var groups: Array[PackedInt32Array] = _spawn_clusters(sim, count, rng)
	var samples: PackedFloat64Array = PackedFloat64Array()
	for tick: int in _ticks:
		if tick % REORDER_TICKS == 0 and (not single_target or tick == 0):
			_order(sim, groups, rng, single_target)
		var tick_started: int = Time.get_ticks_usec()
		sim.step()
		samples.append((Time.get_ticks_usec() - tick_started) / 1000.0)
	_report(label, sim, samples)


func _spawn_clusters(sim: MatchSimulation, count: int, rng: RandomNumberGenerator) -> Array[PackedInt32Array]:
	var groups: Array[PackedInt32Array] = []
	var per_cluster: int = ceili(float(count) / CLUSTERS)
	var spawned: int = 0
	while spawned < count:
		var centre: Vector2i = _random_walkable(sim.world, rng)
		var ids: PackedInt32Array = PackedInt32Array()
		for entity: Entity in sim.spawn_units(&"unit.villager", 1, centre, mini(per_cluster, count - spawned)):
			ids.append(entity.id)
		spawned += ids.size()
		groups.append(ids)
	return groups


func _order(sim: MatchSimulation, groups: Array[PackedInt32Array], rng: RandomNumberGenerator, single: bool) -> void:
	var shared: Vector2i = Vector2i(MAP_SIZE / 2, MAP_SIZE / 2)
	for ids: PackedInt32Array in groups:
		sim.submit(MoveCommand.new(1, ids, shared if single else _random_walkable(sim.world, rng)))


func _random_walkable(world: World, rng: RandomNumberGenerator) -> Vector2i:
	for _attempt: int in 1000:
		var cell: Vector2i = Vector2i(rng.randi_range(4, MAP_SIZE - 5), rng.randi_range(4, MAP_SIZE - 5))
		if world.map.is_walkable(cell) and world.regions.region_count() > 0:
			return cell
	return Vector2i(MAP_SIZE / 2, MAP_SIZE / 2)


func _report(label: String, sim: MatchSimulation, samples: PackedFloat64Array) -> void:
	var sorted: PackedFloat64Array = samples.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in samples:
		total += value
	var nav: Navigator = sim.navigator
	var stats: Dictionary[StringName, float] = sim.world.stats
	print("| %s | %d | %.2f | %.2f | %.2f | %d | %.3f | %.2f | %d | %d | %d |" % [
		label, sim.world.entity_count(), total / samples.size(), sorted[int(sorted.size() * 0.95)],
		sorted[sorted.size() - 1], nav.paths_computed, nav.path_usec_total / 1000.0 / maxi(nav.paths_computed, 1),
		nav.path_usec_max / 1000.0, stats.get(&"repaths", 0.0), stats.get(&"swaps", 0.0) + stats.get(&"priority_swaps", 0.0)
		+ stats.get(&"pushes", 0.0), stats.get(&"give_ups", 0.0),
	])
