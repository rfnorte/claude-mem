extends SceneTree
## F11 long sessions (docs/qa): AI vs AI matches played for a fixed time of
## game (default 60 min, also after a winner, so the session really lasts),
## rotating the map types. Every few seconds QAInvariants checks the world;
## every SAMPLE_MINUTES it prints memory, objects, entities and tick cost; at
## the end of each match the simulation is dropped and the object count must
## come back to the baseline (no leaked RefCounted cycles). Exit code 1 on any
## finding, leak or engine error. Usage:
##   godot --headless --path . -s res://tests/ai_soak/run_long_sessions.gd -- \
##     [--matches=6] [--minutes=60] [--size=128] [--seed=1] [--sample=5]

const TEMPLATES: Array[MapRequest.Template] = [
	MapRequest.Template.DANUBE_PLAINS, MapRequest.Template.FJORDS, MapRequest.Template.YELLOW_RIVER,
	MapRequest.Template.ANATOLIAN_HILLS, MapRequest.Template.ARENA, MapRequest.Template.CONTINENTAL]
const LEVELS: Array[Array] = [[&"normal", &"normal"], [&"hard", &"easy"], [&"hard", &"hard"],
	[&"easy", &"normal"], [&"normal", &"hard"], [&"easy", &"easy"]]
const CIVS: Array[StringName] = [&"civ.byzantine", &"civ.viking", &"civ.mongol", &"civ.chinese"]
const CHECK_TICKS: int = 40
## Objects allowed to survive a match (engine caches, interned strings).
const LEAK_SLACK: int = 50

var matches: int = 6
var minutes: float = 60.0
var map_size: int = 128
var first_seed: int = 1
var sample_minutes: float = 5.0


func _init() -> void:
	_read_options()
	var failures: int = 0
	var baseline: int = _objects()
	for index: int in matches:
		failures += _session(index)
		var after: int = _objects()
		print("  objects after match %d: %d (baseline %d, %+d)" % [index + 1, after, baseline, after - baseline])
		if after - baseline > LEAK_SLACK:
			print("  LEAK: %d objects survive the match" % (after - baseline))
			failures += 1
	print("summary: %d sessions of %.0f min, %d failed" % [matches, minutes, failures])
	quit(1 if failures > 0 else 0)


func _read_options() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--matches="):
			matches = value.to_int()
		elif arg.begins_with("--minutes="):
			minutes = value.to_float()
		elif arg.begins_with("--size="):
			map_size = value.to_int()
		elif arg.begins_with("--seed="):
			first_seed = value.to_int()
		elif arg.begins_with("--sample="):
			sample_minutes = value.to_float()


## Plays one session; returns 1 when it had findings.
func _session(index: int) -> int:
	var template: MapRequest.Template = TEMPLATES[index % TEMPLATES.size()]
	var levels: Array[StringName] = []
	levels.assign(LEVELS[index % LEVELS.size()])
	var match_seed: int = first_seed + index
	var civs: Array[StringName] = [CIVS[index % CIVS.size()], CIVS[(index + 1) % CIVS.size()]]
	var sim: MatchSimulation = MatchStart.ai_match(MapRequest.new(template, Vector2i(map_size, map_size), match_seed), levels, civs)
	if sim == null:
		print("session %d: no match on %s" % [index + 1, MapRequest.template_name(template)])
		return 1
	print("session %d: %s %d², %s %s vs %s %s, seed %d" % [index + 1, MapRequest.template_name(template), map_size,
		levels[0], civs[0], levels[1], civs[1], match_seed])
	print("  | min | entities | buildings | tick ms (mean/max) | static MiB | objects | resources |")
	var invariants: QAInvariants = QAInvariants.new()
	var limit: int = roundi(minutes * 60.0 / SimClock.TICK_SECONDS)
	var sample_ticks: int = roundi(sample_minutes * 60.0 / SimClock.TICK_SECONDS)
	var window_usec: int = 0
	var window_max: int = 0
	var winner_text: String = "none"
	for tick: int in range(1, limit + 1):
		var started: int = Time.get_ticks_usec()
		sim.step(1)
		var spent: int = Time.get_ticks_usec() - started
		window_usec += spent
		window_max = maxi(window_max, spent)
		if tick % CHECK_TICKS == 0:
			for event: Dictionary in sim.world.drain_events():
				if event["type"] == &"match_ended":
					winner_text = "P%d at %s" % [event["winner"], _clock(tick * SimClock.TICK_SECONDS)]
			for finding: String in invariants.check(sim):
				print("  FINDING ", finding)
		if tick % sample_ticks == 0:
			print("  | %d | %d | %d | %.2f / %.1f | %.1f | %d | %d |" % [roundi(tick * SimClock.TICK_SECONDS / 60.0),
				sim.world.entity_count(), sim.world.get_buildings().size(), window_usec / 1000.0 / sample_ticks,
				window_max / 1000.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, _objects(),
				Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
			window_usec = 0
			window_max = 0
	print("  winner %s · defects %d · notices %d %s" % [winner_text, invariants.total(), invariants.notices(), invariants.counts])
	return 1 if invariants.total() > 0 else 0


func _objects() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_COUNT))


func _clock(seconds: float) -> String:
	return "%d:%02d" % [floori(seconds / 60.0), floori(seconds) % 60]
