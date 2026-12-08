extends SceneTree
## Campaign benchmark (F9): cost of the MissionRunner (tick step 11) on each
## chapter I mission, measured, not assumed (rules/performance.md).
##   godot --headless --path . -s res://tests/performance/bench_campaign.gd [-- --seconds=300 --repeats=3]
## Each mission is set up (MissionStart) and played without player orders for
## `--seconds` of game time or until it ends (the attack waves still come);
## the runner is wrapped to time it apart from the rest of the tick.

var _seconds: float = 300.0
var _repeats: int = 3


## Wraps a system of the tick to accumulate its wall-clock cost (measurement only).
class TimedSystem extends SimSystem:
	var inner: SimSystem
	var samples: PackedFloat32Array = []

	func _init(wrapped: SimSystem) -> void:
		inner = wrapped

	func tick(world: World) -> void:
		var started: int = Time.get_ticks_usec()
		inner.tick(world)
		samples.append((Time.get_ticks_usec() - started) / 1000.0)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--repeats="):
			_repeats = maxi(arg.get_slice("=", 1).to_int(), 1)
	_run.call_deferred()


func _run() -> void:
	var catalog: CampaignCatalog = CampaignCatalog.load_all()
	var units: DefCatalog = World.load_unit_defs()
	print("[bench] até %.0f s de jogo por missão, sem ordens do jogador; melhor de %d repetições" % [_seconds, _repeats])
	print("| Missão | Preparação (ms) | Ticks | Tick médio (ms) | Tick p95 (ms) | Runner médio (ms) | Runner p99 (ms) | Runner máx (ms) | Peso do runner | Fim |")
	print("|---|---|---|---|---|---|---|---|---|---|")
	for mission: MissionDef in catalog.all_missions():
		var best: Dictionary = {}
		var best_mean: float = INF
		for _i: int in _repeats:
			var row: Dictionary = _measure(mission, units)
			var mean: float = row["tick_mean"]
			if mean < best_mean:
				best = row
				best_mean = mean
		var tick_mean: float = best["tick_mean"]
		var runner_mean: float = best["runner_mean"]
		print("| %s | %.1f | %d | %.3f | %.3f | %.4f | %.4f | %.3f | %.1f%% | %s |" % [mission.id, best["setup"], best["ticks"],
			tick_mean, best["tick_p95"], runner_mean, best["runner_p99"], best["runner_max"],
			100.0 * runner_mean / maxf(tick_mean, 0.0001), best["end"]])
	quit()


func _measure(mission: MissionDef, units: DefCatalog) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var start: MissionStart = MissionStart.begin(mission, 1, units)
	var setup_ms: float = (Time.get_ticks_usec() - started) / 1000.0
	var sim: MatchSimulation = start.simulation
	var systems: Array[SimSystem] = sim.world.systems.duplicate()
	var timed: TimedSystem = TimedSystem.new(sim.mission)
	systems[systems.find(sim.mission)] = timed
	sim.world.systems = systems
	var ticks: PackedFloat32Array = []
	var limit: int = roundi(_seconds * SimClock.TICK_RATE)
	while ticks.size() < limit and not sim.mission.is_over():
		var tick_started: int = Time.get_ticks_usec()
		sim.step(1)
		ticks.append((Time.get_ticks_usec() - tick_started) / 1000.0)
		sim.world.drain_events()
	var runner: PackedFloat32Array = timed.samples.duplicate()
	runner.sort()
	var sorted_ticks: PackedFloat32Array = ticks.duplicate()
	sorted_ticks.sort()
	return {"setup": setup_ms, "ticks": ticks.size(), "tick_mean": _mean(ticks), "tick_p95": _at(sorted_ticks, 0.95),
		"runner_mean": _mean(runner), "runner_p99": _at(runner, 0.99), "runner_max": runner[runner.size() - 1],
		"end": MissionState.OUTCOME_NAMES[sim.mission.state.outcome]}


static func _mean(values: PackedFloat32Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / maxf(values.size(), 1)


static func _at(sorted: PackedFloat32Array, share: float) -> float:
	return sorted[clampi(int(share * sorted.size()), 0, sorted.size() - 1)]
