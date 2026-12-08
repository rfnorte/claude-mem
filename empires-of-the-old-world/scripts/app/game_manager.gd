extends Node
## Central game state manager (autoload "GameManager").
##
## Owns the GameStateMachine and the lifecycle of the match session
## (create, pause, suspend/continue, end, discard) and the global pause.
## F9: starts campaign missions and records their results in the player's
## profile (CampaignService; `--profile=<id>` picks user://profiles/<id>).
## F10: saves and loads matches (SaveService; F5 quick save, F9 quick load,
## autosave every Settings "autosave_minutes" of play and at a mission start).
## Screens never change state directly: they call this API, which validates the
## transition and broadcasts the result through EventBus.

const SESSION_SCENE: PackedScene = preload("res://scenes/game/game_session.tscn")
const LOG_CATEGORY: StringName = &"game"
const PROFILE_ARG: String = "--profile="
## `--saves=<dir>` keeps match saves elsewhere (tests and captures; default user://saves).
const SAVES_ARG: String = "--saves="
const PAUSING_STATES: Array[GameStateMachine.State] = [
	GameStateMachine.State.PAUSED,
	GameStateMachine.State.GAME_OVER,
]

## Called with the exit code when the application must terminate.
## Replaced by automated tests so that quitting does not stop the test runner.
var quit_handler: Callable = _default_quit
## Map of the next new match. Command-line overrides (--map-template,
## --map-size, --map-seed) are applied at start-up; without --map-seed every
## new match rolls a new seed, while a restart replays the same map.
var map_request: MapRequest = MapRequest.new()
var randomize_map_seed: bool = true
## Folder of the campaign profile (ProfileStore); read when the campaigns are first needed.
var profile_dir: String = ProfileStore.DEFAULT_DIR

var _machine: GameStateMachine = GameStateMachine.new()
var _session_container: Node = null
var _session: GameSession = null
var _session_suspended: bool = false
var _last_outcome: MatchOutcome.Value = MatchOutcome.Value.NONE
var _campaigns: CampaignService = null
var _last_mission_result: MissionResult = null
## Saved matches (F10); tests point it at their own folder.
var saves: SaveService = SaveService.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_machine.state_changed.connect(_on_state_changed)
	_machine.transition_rejected.connect(_on_transition_rejected)
	_configure_map_request(OS.get_cmdline_user_args())
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(PROFILE_ARG) and arg.get_slice("=", 1).is_valid_filename():
			profile_dir = "user://profiles".path_join(arg.get_slice("=", 1))
		elif arg.begins_with(SAVES_ARG) and arg.trim_prefix(SAVES_ARG).begins_with("user://"):
			saves = SaveService.new(arg.trim_prefix(SAVES_ARG))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause_menu") and _machine.is_match_active():
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"quick_save", false, true) and _machine.is_match_active():
		quick_save()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"quick_load", false, true) and _machine.is_match_active():
		quick_load()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _machine.is_in(GameStateMachine.State.IN_MATCH) and saves.autosave_due(_session, Settings.data.get_autosave_minutes()):
		_report(saves.autosave(_session), "SAVE_AUTOSAVED")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()


# --- Queries ------------------------------------------------------------------------

func get_state() -> GameStateMachine.State:
	return _machine.get_state()


func get_state_name() -> String:
	return GameStateMachine.state_name(_machine.get_state())


func get_last_outcome() -> MatchOutcome.Value:
	return _last_outcome


func get_session() -> GameSession:
	return _session


## The campaigns and the player's progress (loaded on first use).
func get_campaigns() -> CampaignService:
	if _campaigns == null:
		_campaigns = CampaignService.new(ProfileStore.new(profile_dir))
	return _campaigns


## Replaces the campaign service (tests: a profile of their own).
func set_campaigns(service: CampaignService) -> void:
	_campaigns = service


## Result of the last mission that ended (null after a free battle).
func get_last_mission_result() -> MissionResult:
	return _last_mission_result


func can_continue() -> bool:
	return _session != null and _session_suspended and _machine.is_in(GameStateMachine.State.MAIN_MENU)


# --- Host registration ------------------------------------------------------------------

## The main scene registers the node where match sessions are attached.
func register_session_container(container: Node) -> void:
	_session_container = container


func unregister_session_container(container: Node) -> void:
	if _session_container != container:
		return
	_discard_session()
	_session_container = null


# --- Flow API -----------------------------------------------------------------------------

func boot_completed() -> bool:
	return _machine.transition_to(GameStateMachine.State.MAIN_MENU)


func start_new_match() -> bool:
	if randomize_map_seed:
		map_request.rng_seed = randi_range(0, MapRequest.MAX_SEED)
	return _start_match(map_request)


## Starts the campaign mission `mission_id` at `difficulty` (0 easy, 1 normal, 2 hard).
func start_mission(mission_id: StringName, difficulty: int) -> bool:
	var mission: MissionDef = get_campaigns().catalog.get_mission(mission_id)
	if mission == null:
		Log.warning(LOG_CATEGORY, "unknown mission %s" % mission_id)
		return false
	return _start_match(map_request, mission, clampi(difficulty, 0, MissionRunner.DIFFICULTIES.size() - 1))


## After a won mission: the next one of its campaign at the same difficulty.
func start_next_mission() -> bool:
	if _last_mission_result == null:
		return false
	var next: MissionDef = get_campaigns().next_after(_last_mission_result.mission_id)
	return next != null and start_mission(next.id, _last_mission_result.difficulty)


func continue_match() -> bool:
	if not can_continue():
		Log.warning(LOG_CATEGORY, "continue requested but there is no suspended match")
		return false
	_machine.transition_to(GameStateMachine.State.LOADING)
	_session_container.add_child(_session)
	_session_suspended = false
	_machine.transition_to(GameStateMachine.State.IN_MATCH)
	EventBus.match_started.emit(false)
	return true


## Saves the running match to `slot` (a manual slot, the quick slot or an autosave slot).
func save_game(slot: StringName, title: String = "") -> bool:
	if not _machine.is_match_active():
		return _report(SaveService.failure(slot, "SAVE_ERROR_NO_MATCH"))
	return _report(saves.save(_session, slot, title))


## Replaces whatever is running with the match saved in `slot`.
func load_game(slot: StringName) -> bool:
	if not _machine.can_transition_to(GameStateMachine.State.LOADING):
		return _report(SaveService.failure(slot, "SAVE_ERROR_NOT_NOW"))
	var outcome: SaveService.SaveOutcome = saves.load_slot(slot, get_campaigns().catalog)
	if not outcome.ok:
		return _report(outcome)
	var snapshot: MatchSnapshot = outcome.snapshot
	if not _start_match(snapshot.request, snapshot.mission, snapshot.difficulty, snapshot):
		return _report(SaveService.failure(slot, "SAVE_ERROR_NOT_NOW"))
	return _report(outcome)


func quick_save() -> bool:
	return save_game(SaveSlots.QUICK_SLOT)


func quick_load() -> bool:
	return load_game(SaveSlots.QUICK_SLOT)


func pause_match() -> bool:
	return _machine.transition_to(GameStateMachine.State.PAUSED)


func resume_match() -> bool:
	return _machine.transition_to(GameStateMachine.State.IN_MATCH)


func toggle_pause() -> bool:
	if _machine.is_in(GameStateMachine.State.PAUSED):
		return resume_match()
	return pause_match()


func end_match(outcome: MatchOutcome.Value) -> bool:
	if not _machine.can_transition_to(GameStateMachine.State.GAME_OVER):
		_machine.transition_to(GameStateMachine.State.GAME_OVER)  # reports the rejection
		return false
	_last_outcome = outcome
	if _session != null and _session.mission_def != null and _session.simulation != null:
		_last_mission_result = get_campaigns().record(_session.simulation.mission)
	_machine.transition_to(GameStateMachine.State.GAME_OVER)
	EventBus.match_ended.emit(outcome)
	return true


func surrender() -> bool:
	return end_match(MatchOutcome.Value.SURRENDER)


func restart_match() -> bool:
	if not _machine.is_in(GameStateMachine.State.GAME_OVER):
		Log.warning(LOG_CATEGORY, "restart is only available after a match ends")
		return false
	if _session != null and _session.mission_def != null:
		return _start_match(_session.map_request, _session.mission_def, _session.mission_difficulty)
	return _start_match(_session.map_request if _session != null else map_request)


## From PAUSED the match is suspended (can be continued); from GAME_OVER it is discarded.
func return_to_main_menu() -> bool:
	var from_state: GameStateMachine.State = _machine.get_state()
	if not _machine.can_transition_to(GameStateMachine.State.MAIN_MENU):
		_machine.transition_to(GameStateMachine.State.MAIN_MENU)  # reports the rejection
		return false
	if from_state == GameStateMachine.State.PAUSED:
		_suspend_session()
	else:
		_discard_session()
	return _machine.transition_to(GameStateMachine.State.MAIN_MENU)


func request_quit(exit_code: int = 0) -> void:
	if _machine.is_in(GameStateMachine.State.QUITTING):
		return
	_machine.transition_to(GameStateMachine.State.QUITTING)
	_discard_session()
	Settings.save_to_disk()
	Log.info(LOG_CATEGORY, "quitting (exit code %d)" % exit_code)
	quit_handler.call(exit_code)


## Returns the shell to BOOT, discarding any session. Used when the main scene
## is re-created (automated tests); not part of normal gameplay.
func reset_to_boot() -> void:
	_discard_session()
	_machine.reset()
	_last_outcome = MatchOutcome.Value.NONE
	get_tree().paused = false
	quit_handler = _default_quit


# --- Internals ---------------------------------------------------------------------

## A new session on `request`, playing `mission` when one is given, or continuing `snapshot` (F10).
func _start_match(request: MapRequest, mission: MissionDef = null, difficulty: int = 1,
		snapshot: MatchSnapshot = null) -> bool:
	if _session_container == null:
		Log.error(LOG_CATEGORY, "cannot start a match: no session container registered")
		return false
	if not _machine.can_transition_to(GameStateMachine.State.LOADING):
		_machine.transition_to(GameStateMachine.State.LOADING)  # reports the rejection
		return false
	_discard_session()
	_machine.transition_to(GameStateMachine.State.LOADING)
	_session = SESSION_SCENE.instantiate() as GameSession
	_session.configure(request)
	if mission != null:
		_session.configure_mission(mission, difficulty)
		_session.codex = get_campaigns().catalog.codex
	if snapshot != null:
		_session.configure_snapshot(snapshot)
	_session.outcome_requested.connect(end_match)
	_session_container.add_child(_session)
	_last_outcome = MatchOutcome.Value.NONE
	_last_mission_result = null
	_machine.transition_to(GameStateMachine.State.IN_MATCH)
	EventBus.match_started.emit(true)
	saves.reset_autosave(_session)
	if mission != null and snapshot == null and Settings.data.get_autosave_minutes() > 0:
		_report(saves.autosave(_session), "SAVE_AUTOSAVED")
	return true


## Tells the player how a save or load went; `done_key` replaces the message of a success.
func _report(outcome: SaveService.SaveOutcome, done_key: String = "") -> bool:
	EventBus.save_notice.emit(SaveService.message(outcome, done_key), outcome.ok)
	return outcome.ok


func _configure_map_request(args: PackedStringArray) -> void:
	for issue: String in map_request.apply_args(args):
		Log.warning(LOG_CATEGORY, issue)
	for arg: String in args:
		if arg.begins_with("--map-seed=") and arg.get_slice("=", 1).is_valid_int():
			randomize_map_seed = false


func _suspend_session() -> void:
	if _session == null:
		return
	_session_container.remove_child(_session)
	_session_suspended = true
	EventBus.match_suspended.emit()


func _discard_session() -> void:
	if _session == null:
		return
	if _session.is_inside_tree():
		_session.get_parent().remove_child(_session)
	_session.free()
	_session = null
	_session_suspended = false


func _on_state_changed(previous: GameStateMachine.State, current: GameStateMachine.State) -> void:
	Log.info(LOG_CATEGORY, "state %s -> %s" % [
		GameStateMachine.state_name(previous), GameStateMachine.state_name(current)])
	var should_pause: bool = PAUSING_STATES.has(current)
	if get_tree().paused != should_pause:
		get_tree().paused = should_pause
		EventBus.pause_changed.emit(should_pause)
	EventBus.game_state_changed.emit(previous, current)


func _on_transition_rejected(from: GameStateMachine.State, to: GameStateMachine.State) -> void:
	Log.warning(LOG_CATEGORY, "rejected transition %s -> %s" % [
		GameStateMachine.state_name(from), GameStateMachine.state_name(to)])


func _default_quit(exit_code: int) -> void:
	Log.shutdown()
	get_tree().quit(exit_code)
