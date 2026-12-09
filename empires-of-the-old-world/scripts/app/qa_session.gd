class_name QASession
extends Node
## Long graphical session of the real game (F11 QA, docs/qa):
##   <game> -- --qa-session=<minutes> [--qa-sample=<minutes>] [--qa-speed=<x>]
## starts a free battle in which both sides are AIs, samples frame rate,
## memory, scene nodes, orphan nodes and objects to the log, and starts a new
## match whenever one ends, so match creation and teardown are exercised too.
## Quits with 1 when objects grow across matches or nodes are orphaned. Runs in
## the exported game as well (the manual Windows check, docs/qa).

const ARG: String = "--qa-session="
const SAMPLE_ARG: String = "--qa-sample="
const SPEED_ARG: String = "--qa-speed="
const LOG_CATEGORY: StringName = &"qa_session"
## Allowed object growth between the first and the last match start.
const LEAK_SLACK: int = 200
const PLAYER_AI_SEED: int = 1000

var minutes: float
var sample_minutes: float = 1.0
var speed: float = 1.0

var _started_msec: int = 0
var _next_sample: float = 0.0
var _worst_frame_ms: float = 0.0
var _matches: int = 0
var _baselines: Array[int] = []


func _init(run_minutes: float) -> void:
	minutes = run_minutes
	name = "QASession"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Minutes requested with --qa-session=<minutes>; 0 when absent.
static func requested_minutes(args: PackedStringArray) -> float:
	return _value(args, ARG, 0.0)


func _ready() -> void:
	sample_minutes = maxf(_value(OS.get_cmdline_user_args(), SAMPLE_ARG, 1.0), 0.05)
	speed = clampf(_value(OS.get_cmdline_user_args(), SPEED_ARG, 1.0), 0.25, 8.0)
	GameManager.randomize_map_seed = false
	Engine.time_scale = speed
	_started_msec = Time.get_ticks_msec()
	_next_sample = sample_minutes
	_say("%.1f min at x%.1f, a sample every %.2f min" % [minutes, speed, sample_minutes])
	_say("| min | match | game min | entities | fps | worst frame ms | static MiB | video MiB | nodes | orphans | objects |")


func _process(delta: float) -> void:
	_worst_frame_ms = maxf(_worst_frame_ms, delta / maxf(Engine.time_scale, 0.001) * 1000.0)
	var state: GameStateMachine.State = GameManager.get_state()
	if state != GameStateMachine.State.IN_MATCH and state != GameStateMachine.State.LOADING and not _start_match():
		_finish()
		return
	var elapsed: float = (Time.get_ticks_msec() - _started_msec) / 60000.0
	if elapsed >= _next_sample:
		_sample(elapsed)
		_next_sample += sample_minutes
		_worst_frame_ms = 0.0
	if elapsed >= minutes:
		_finish()


func _start_match() -> bool:
	if GameManager.get_state() == GameStateMachine.State.GAME_OVER:
		GameManager.return_to_main_menu()
	_baselines.append(_objects())
	if not GameManager.start_new_match():
		_say("FAILED: match %d did not start" % (_matches + 1))
		return false
	_matches += 1
	GameManager.get_session().simulation.add_ai(SessionStart.PLAYER, &"normal", PLAYER_AI_SEED + _matches)
	return true


func _sample(elapsed: float) -> void:
	var session: GameSession = GameManager.get_session()
	var world: World = session.simulation.world if session != null and session.simulation != null else null
	_say("| %.1f | %d | %.1f | %d | %.0f | %.1f | %.1f | %.1f | %d | %d | %d |" % [elapsed, _matches,
		world.tick_count * SimClock.TICK_SECONDS / 60.0 if world != null else 0.0,
		world.entity_count() if world != null else 0, Engine.get_frames_per_second(), _worst_frame_ms,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), _objects()])


## Verdict: no orphan nodes and no object growth across match starts.
func _finish() -> void:
	set_process(false)
	Engine.time_scale = 1.0
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var growth: int = _baselines[_baselines.size() - 1] - _baselines[0] if _baselines.size() > 1 else 0
	var ok: bool = _matches > 0 and orphans == 0 and growth <= LEAK_SLACK
	_say("matches %d · objects at each match start %s · growth %+d · orphan nodes %d" % [_matches, _baselines, growth, orphans])
	_say("PASSED" if ok else "FAILED")
	GameManager.request_quit(0 if ok else 1)


func _say(text: String) -> void:
	Log.info(LOG_CATEGORY, text)


func _objects() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_COUNT))


static func _value(args: PackedStringArray, prefix: String, fallback: float) -> float:
	for arg: String in args:
		if arg.begins_with(prefix):
			return arg.substr(prefix.length()).to_float()
	return fallback
