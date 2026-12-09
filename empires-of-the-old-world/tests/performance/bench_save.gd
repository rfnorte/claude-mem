extends SceneTree
## Save system benchmark (F10, TECHNICAL_ARCHITECTURE §11): an AI-vs-AI match
## (normal vs normal, continental) saved and loaded at several moments, in
## memory (no disk timing): snapshot (to_payload), encode (binary Variant +
## Zstd + SHA-256), decode (checksum, decompress, parse), restore
## (MatchSnapshot.from_payload) and the file size; the restored match must
## have the same state hash. Usage:
##   godot --headless --path . -s res://tests/performance/bench_save.gd -- [--minutes=0,10,20 --size=160 --repeats=3]

var _minutes: PackedInt32Array = [0, 10, 20]
var _size: int = 160
var _repeats: int = 3


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes="):
			_minutes = PackedInt32Array(Array(arg.get_slice("=", 1).split(",")).map(func(text: String) -> int: return text.to_int()))
		elif arg.begins_with("--size="):
			_size = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--repeats="):
			_repeats = maxi(arg.get_slice("=", 1).to_int(), 1)
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(_size, _size), 7)
	var sim: MatchSimulation = MatchStart.ai_match(request, [&"normal", &"normal"], [&"civ.byzantine", &"civ.viking"])
	print("[bench_save] continental %d², normal vs normal, best of %d" % [_size, _repeats])
	print("| Minuto | Entidades | Snapshot (ms) | Codificar (ms) | Descodificar (ms) | Restaurar (ms) | Total gravar (ms) | Total carregar (ms) | Ficheiro (KiB) | Bruto (KiB) |")
	print("|---|---|---|---|---|---|---|---|---|---|")
	var played: int = 0
	var failures: int = 0
	for minute: int in _minutes:
		sim.step((minute - played) * 60 * SimClock.TICK_RATE)
		played = minute
		failures += _measure(sim, request, minute)
	quit(1 if failures > 0 else 0)


## Prints one row; 1 when the restored match differs.
func _measure(sim: MatchSimulation, request: MapRequest, minute: int) -> int:
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.simulation = sim
	snapshot.request = request
	var best: Array[float] = [INF, INF, INF, INF]
	var bytes: PackedByteArray = PackedByteArray()
	var raw_size: int = 0
	var restored: MatchSnapshot = null
	for _i: int in _repeats:
		var started: int = Time.get_ticks_usec()
		var payload: Dictionary = snapshot.to_payload()
		var captured: int = Time.get_ticks_usec()
		bytes = SaveFile.encode(snapshot.make_header(SaveHeader.Kind.MANUAL), payload)
		var encoded: int = Time.get_ticks_usec()
		var read: SaveFile.Result = SaveFile.decode(bytes)
		var decoded: int = Time.get_ticks_usec()
		restored = MatchSnapshot.from_payload(read.payload, null)
		var done: int = Time.get_ticks_usec()
		raw_size = var_to_bytes(payload).size()
		var spans: Array[int] = [captured - started, encoded - captured, decoded - encoded, done - decoded]
		for index: int in 4:
			best[index] = minf(best[index], spans[index] / 1000.0)
	print("| %d | %d | %.1f | %.1f | %.1f | %.1f | %.1f | %.1f | %.0f | %.0f |" % [minute, sim.world.get_entities().size(),
		best[0], best[1], best[2], best[3], best[0] + best[1], best[2] + best[3], bytes.size() / 1024.0, raw_size / 1024.0])
	if restored == null or restored.simulation.world.state_hash() != sim.world.state_hash():
		push_error("[bench_save] minute %d: the restored match differs" % minute)
		return 1
	return 0
