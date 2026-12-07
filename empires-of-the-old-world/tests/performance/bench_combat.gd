extends SceneTree
## Combat benchmark (Phase F5): tick cost of battles between two mixed armies,
## measured, not assumed (rules/performance.md). Budgets: TECHNICAL_ARCHITECTURE §12.
##   godot --headless --path . -s res://tests/performance/bench_combat.gd [-- --ticks=1200]
## Armies (each side, open 128² map, 6 cells apart): 30% militia, 15% spearmen,
## 20% archers, 10% skirmishers, 10% scouts, 10% knights, 5% catapults. Every
## unit fights from tick 1 (attack orders on the nearest enemy, then automatic
## acquisition). Each run also prints the mean cost of every system (ms).

const MAP_SIZE: int = 128
const TOTALS: Array[int] = [100, 200, 250, 500]
const MIX: Array[Array] = [
	[&"unit.militia", 0.30], [&"unit.spearman", 0.15], [&"unit.archer", 0.20], [&"unit.skirmisher", 0.10],
	[&"unit.scout", 0.10], [&"unit.knight", 0.10], [&"unit.catapult", 0.05],
]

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
	print("[bench] map %d² · até %d ticks por batalha (%.0f s de jogo)" % [MAP_SIZE, _ticks, _ticks * SimClock.TICK_SECONDS])
	print("| Unidades | Ticks de combate | Tick médio (ms) | Tick p95 (ms) | Tick máx (ms) | Projéteis (pico) | Mortes | Sobreviventes | Sobreposições |")
	print("|---|---|---|---|---|---|---|---|---|")
	for total: int in TOTALS:
		_battle(total)
	print("")
	print("Custo médio por sistema (ms/tick): " + ", ".join(_systems_header()))
	for line: String in _breakdown:
		print(line)
	quit()


func _systems_header() -> PackedStringArray:
	var names: PackedStringArray = []
	for system: SimSystem in _new_simulation().world.systems:
		var script: Script = system.get_script()
		names.append(script.get_global_name())
	return names


func _new_simulation() -> MatchSimulation:
	var sim: MatchSimulation = MatchSimulation.create(WorldMap.create_default(Vector2i(MAP_SIZE, MAP_SIZE)), World.load_unit_defs())
	sim.add_player(1)
	sim.add_player(2)
	return sim


func _battle(total: int) -> void:
	var sim: MatchSimulation = _new_simulation()
	var side: int = total / 2
	var columns: int = maxi(10, ceili(sqrt(side * 2.0)))
	_lay_army(sim, 1, Vector2i(64 - 3 - columns, 64 - side / columns / 2), side, columns, false)
	_lay_army(sim, 2, Vector2i(64 + 3, 64 - side / columns / 2), side, columns, true)
	_order_charge(sim)
	_measure(total, sim)


## Rows of the mix, front rows (melee) facing the enemy.
func _lay_army(sim: MatchSimulation, owner: int, origin: Vector2i, count: int, columns: int, mirrored: bool) -> void:
	var placed: int = 0
	for entry: Array in MIX:
		var def_id: StringName = entry[0]
		var share: float = entry[1]
		var amount: int = count - placed if entry == MIX.back() else roundi(count * share)
		var def: UnitDef = sim.world.unit_defs.get_by_id(def_id) as UnitDef
		for i: int in amount:
			var slot: int = placed + i
			var column: int = slot / ceili(count / float(columns))
			var row: int = slot % ceili(count / float(columns))
			var x: int = origin.x + (column if mirrored else columns - 1 - column)
			sim.world.add_unit(def, owner, Vector2i(x, origin.y + row))
		placed += amount


func _order_charge(sim: MatchSimulation) -> void:
	for entity: Entity in sim.world.get_entities():
		var nearest: Entity = null
		for other: Entity in sim.world.get_entities():
			if other.owner != entity.owner and (nearest == null or
					entity.position.distance_squared_to(other.position) < entity.position.distance_squared_to(nearest.position)):
				nearest = other
		if entity.def.attacks_units and nearest != null:
			sim.submit(AttackCommand.new(entity.owner, PackedInt32Array([entity.id]), nearest.id))


func _measure(total: int, sim: MatchSimulation) -> void:
	PopulationSystem.recount(sim.world)
	var timed: Array[TimedSystem] = []
	var wrapped: Array[SimSystem] = []
	for system: SimSystem in sim.world.systems:
		timed.append(TimedSystem.new(system))
		wrapped.append(timed.back())
	sim.world.systems = wrapped
	var samples: PackedFloat64Array = PackedFloat64Array()
	var peak: int = 0
	var deaths: int = 0
	var overlaps: int = 0
	for _tick: int in _ticks:
		var started: int = Time.get_ticks_usec()
		sim.step()
		samples.append((Time.get_ticks_usec() - started) / 1000.0)
		peak = maxi(peak, sim.world.projectiles.size())
		for event: Dictionary in sim.world.drain_events():
			deaths += 1 if event["type"] == &"unit_died" else 0
		overlaps += 0 if _cells_exclusive(sim.world) else 1
		if _alive(sim, 1) == 0 or _alive(sim, 2) == 0:
			break
	var sorted: PackedFloat64Array = samples.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for value: float in samples:
		sum += value
	print("| %d | %d | %.2f | %.2f | %.2f | %d | %d | %d / %d | %d |" % [total, samples.size(), sum / samples.size(),
		sorted[int(sorted.size() * 0.95)], sorted[sorted.size() - 1], peak, deaths, _alive(sim, 1), _alive(sim, 2), overlaps])
	var costs: PackedStringArray = []
	for system: TimedSystem in timed:
		costs.append("%.2f" % (system.usec / 1000.0 / samples.size()))
	_breakdown.append("- %d unidades: %s" % [total, " · ".join(costs)])


func _alive(sim: MatchSimulation, owner: int) -> int:
	var count: int = 0
	for entity: Entity in sim.world.get_entities():
		count += 1 if entity.owner == owner else 0
	return count


func _cells_exclusive(world: World) -> bool:
	var seen: Dictionary[Vector2i, bool] = {}
	for entity: Entity in world.get_entities():
		var cell: Vector2i = entity.locomotion.step_to if entity.locomotion.stepping else entity.get_cell()
		if seen.has(cell):
			return false
		seen[cell] = true
	return true
