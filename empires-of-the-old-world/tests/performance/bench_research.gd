extends SceneTree
## Technology benchmark (Phase F6): cost of rebuilding a player's effective
## defs (ADR-040) — set_civilization and refresh_player, as run when a
## civilization is chosen or a research completes — with 0/100/250/500 own
## units and buildings to re-point; plus the time to build the balance snapshot.
##   godot --headless --path . -s res://tests/performance/bench_research.gd [-- --repeats=50]

const MAP_SIZE: int = 128
const COUNTS: Array[int] = [0, 100, 250, 500]
const PLAYER: int = 1
const UNITS: Array[StringName] = [&"unit.villager", &"unit.militia", &"unit.archer", &"unit.knight"]
const CIV: StringName = &"civ.byzantine"
const TECH: StringName = &"tech.forging"

var _repeats: int = 50


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--repeats="):
			_repeats = maxi(1, arg.get_slice("=", 1).to_int())
	_run.call_deferred()


func _run() -> void:
	print("[bench] map %d² · %d repetições por medida" % [MAP_SIZE, _repeats])
	print("| Unidades | Edifícios | set_civilization (ms) | refresh_player (ms) | Defs modificadas |")
	print("|---|---|---|---|---|")
	for count: int in COUNTS:
		_measure(count)
	var started: int = Time.get_ticks_msec()
	BalanceSnapshot.build()
	print("")
	print("BalanceSnapshot.build(): %d ms" % (Time.get_ticks_msec() - started))
	quit()


func _measure(count: int) -> void:
	var sim: MatchSimulation = MatchSimulation.create(WorldMap.create_default(Vector2i(MAP_SIZE, MAP_SIZE)), World.load_unit_defs())
	sim.add_player(PLAYER)
	var world: World = sim.world
	var buildings: int = 0
	for index: int in count / 25:
		var def: BuildingDef = world.map.obstacle_defs.get_by_id(&"building.barracks") as BuildingDef
		if world.add_building(def, PLAYER, Vector2i(4 + (index % 10) * 5, 4 + (index / 10) * 5), true) != null:
			buildings += 1
	for index: int in count:
		sim.spawn_units(UNITS[index % UNITS.size()], PLAYER, Vector2i(64 + index % 20, 64 + index / 20), 1)
	var started: int = Time.get_ticks_usec()
	for _i: int in _repeats:
		world.set_civilization(PLAYER, CIV)
	var civ_ms: float = (Time.get_ticks_usec() - started) / 1000.0 / _repeats
	world.get_player(PLAYER).researched.append(TECH)
	started = Time.get_ticks_usec()
	for _i: int in _repeats:
		world.refresh_player(PLAYER)
	var refresh_ms: float = (Time.get_ticks_usec() - started) / 1000.0 / _repeats
	print("| %d | %d | %.3f | %.3f | %d |" % [count, buildings, civ_ms, refresh_ms, world.stats_of(PLAYER).modified_count()])
