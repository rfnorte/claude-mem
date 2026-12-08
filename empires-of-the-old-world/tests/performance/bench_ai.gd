extends SceneTree
## AI benchmark (Phase F7): CPU cost of each difficulty in a headless match
## against itself (AI.md §8: ≤ 1 ms/tick per AI on average, ≤ 4 ms p99 per
## working update), its share of the whole simulation tick and the cost of each
## phase of a decision (knowledge, census, economy, builder, military...).
##   godot --headless --path . -s res://tests/performance/bench_ai.gd [-- --minutes=20 --seed=1]

const LEVELS: Array[StringName] = [&"easy", &"normal", &"hard"]
const CIVS: Array[StringName] = [&"civ.byzantine", &"civ.viking"]
const MAP_SIZE: int = 96

var _minutes: int = 20
var _seed: int = 1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes="):
			_minutes = maxi(1, arg.get_slice("=", 1).to_int())
		elif arg.begins_with("--seed="):
			_seed = arg.get_slice("=", 1).to_int()
	_run.call_deferred()


func _run() -> void:
	print("[bench] mapa continental %d² · semente %d · %d min por nível (o nível contra si próprio)" % [MAP_SIZE, _seed, _minutes])
	print("| Nível | IA ms/tick (média) | ms/atualização | p99 atualização | máx | Atualizações/s | Peso das 2 IAs no tick | Fases mais caras (ms/min) |")
	print("|---|---|---|---|---|---|---|---|")
	for level: StringName in LEVELS:
		_measure(level)
	quit()


func _measure(level: StringName) -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(MAP_SIZE, MAP_SIZE), _seed)
	var sim: MatchSimulation = MatchStart.ai_match(request, [level, level], CIVS)
	if sim == null:
		print("| %s | sem posições iniciais |" % level)
		return
	var ticks: int = roundi(_minutes * 60.0 / SimClock.TICK_SECONDS)
	var started: int = Time.get_ticks_usec()
	sim.step(ticks)
	var sim_usec: int = Time.get_ticks_usec() - started
	var ai: AIPlayer = sim.get_ai(1)
	var metrics: AIMetrics = ai.metrics
	var costs: PackedInt32Array = metrics.costs.duplicate()
	costs.sort()
	var p99: float = costs[mini(costs.size() - 1, floori(costs.size() * 0.99))] / 1000.0 if not costs.is_empty() else 0.0
	var per_tick: float = metrics.usec_total / 1000.0 / ticks
	var per_update: float = metrics.usec_total / 1000.0 / maxi(metrics.updates, 1)
	var both: int = metrics.usec_total + sim.get_ai(2).metrics.usec_total
	var share: float = both * 100.0 / maxf(sim_usec, 1.0)  # both AIs in the whole simulation time
	print("| %s | %.3f | %.3f | %.2f | %.2f | %.2f | %.1f%% | %s |" % [level, per_tick, per_update, p99,
		metrics.usec_max / 1000.0, metrics.updates / (_minutes * 60.0), share, _phases(metrics)])


## The three most expensive phases, in ms per minute of match.
func _phases(metrics: AIMetrics) -> String:
	var names: Array[StringName] = metrics.phase_usec.keys()
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return metrics.phase_usec[a] > metrics.phase_usec[b])
	var parts: PackedStringArray = []
	for phase: StringName in names.slice(0, 3):
		parts.append("%s %.1f" % [phase, metrics.phase_usec[phase] / 1000.0 / _minutes])
	return ", ".join(parts)
