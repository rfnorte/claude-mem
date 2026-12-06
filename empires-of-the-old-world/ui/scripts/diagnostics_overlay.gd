class_name DiagnosticsOverlay
extends Control
## Developer diagnostics overlay (toggle with F12 / action "toggle_diagnostics").
## Shows frame timing, memory, node/object counts, draw calls, game state,
## log counters and the most recent log lines.

const REFRESH_INTERVAL: float = 0.25
const LOG_LINES: int = 8

@onready var _stats_label: Label = %StatsLabel
@onready var _log_label: Label = %LogLabel

var _state_name: String = "BOOT"
var _accumulator: float = 0.0


func _ready() -> void:
	EventBus.game_state_changed.connect(_on_game_state_changed)
	visibility_changed.connect(_on_visibility_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_diagnostics"):
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_accumulator += delta
	if _accumulator < REFRESH_INTERVAL:
		return
	_accumulator = 0.0
	refresh()


func refresh() -> void:
	var stats: Dictionary = Log.get_stats()
	var lines: PackedStringArray = [
		"FPS %d  |  frame %.2f ms  |  physics %.2f ms" % [
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		],
		"Memory %.1f MB  |  objects %d  |  nodes %d  |  orphans %d" % [
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		],
		"Draw calls %d  |  viewport %s" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			str(get_viewport().get_visible_rect().size),
		],
		"State %s  |  paused %s" % [_state_name, str(get_tree().paused)],
		"Log  warn %d  error %d  |  engine warn %d  error %d" % [
			stats["warning"], stats["error"], stats["engine_warnings"], stats["engine_errors"],
		],
	]
	_stats_label.text = "\n".join(lines)
	_log_label.text = "\n".join(Log.get_recent_lines(LOG_LINES))


func _on_game_state_changed(_previous: GameStateMachine.State, current: GameStateMachine.State) -> void:
	_state_name = GameStateMachine.state_name(current)


func _on_visibility_changed() -> void:
	if visible:
		refresh()
	EventBus.diagnostics_visibility_changed.emit(visible)
