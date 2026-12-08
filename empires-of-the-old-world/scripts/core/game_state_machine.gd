class_name GameStateMachine
extends RefCounted
## Pure finite state machine for the application/game lifecycle.
##
## Has no engine-node dependencies, so it is fully testable headless.
## The GameManager autoload owns one instance and reacts to its signals.

signal state_changed(previous: State, current: State)
signal transition_rejected(from: State, to: State)

enum State { BOOT, MAIN_MENU, LOADING, IN_MATCH, PAUSED, GAME_OVER, QUITTING }

const HISTORY_CAPACITY: int = 16

## Allowed transitions. QUITTING is reachable from every non-terminal state
## (window close), so it is handled separately in can_transition_to().
const _TRANSITIONS: Dictionary = {
	State.BOOT: [State.MAIN_MENU],
	State.MAIN_MENU: [State.LOADING],
	State.LOADING: [State.IN_MATCH, State.MAIN_MENU],
	State.IN_MATCH: [State.PAUSED, State.GAME_OVER, State.LOADING],
	State.PAUSED: [State.IN_MATCH, State.MAIN_MENU, State.GAME_OVER, State.LOADING],
	State.GAME_OVER: [State.MAIN_MENU, State.LOADING],
	State.QUITTING: [],
}

var _state: State = State.BOOT
var _history: Array[State] = [State.BOOT]


func get_state() -> State:
	return _state


func is_in(state: State) -> bool:
	return _state == state


## True while a match exists in the foreground (playing or paused).
func is_match_active() -> bool:
	return _state == State.IN_MATCH or _state == State.PAUSED


func can_transition_to(target: State) -> bool:
	if target == State.QUITTING:
		return _state != State.QUITTING
	var allowed: Array = _TRANSITIONS.get(_state, [])
	return allowed.has(target)


## Performs the transition if allowed. Returns false (and emits
## transition_rejected) when the transition is not permitted.
func transition_to(target: State) -> bool:
	if not can_transition_to(target):
		transition_rejected.emit(_state, target)
		return false
	var previous: State = _state
	_state = target
	_history.append(target)
	if _history.size() > HISTORY_CAPACITY:
		_history.remove_at(0)
	state_changed.emit(previous, target)
	return true


## Returns to BOOT without emitting signals. Used when the application shell
## is re-initialised (e.g. between automated tests).
func reset() -> void:
	_state = State.BOOT
	_history.clear()
	_history.append(State.BOOT)


func get_history() -> Array[State]:
	return _history.duplicate()


static func state_name(state: State) -> String:
	var key: Variant = State.find_key(state)
	return str(key) if key != null else "UNKNOWN"
