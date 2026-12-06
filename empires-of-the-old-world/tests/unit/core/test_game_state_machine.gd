extends GutTest
## GameStateMachine: allowed/rejected transitions, signals, history.

const S := GameStateMachine.State

var _machine: GameStateMachine


func before_each() -> void:
	_machine = GameStateMachine.new()


func test_starts_in_boot() -> void:
	assert_eq(_machine.get_state(), S.BOOT)
	assert_eq(_machine.get_history(), [S.BOOT] as Array[GameStateMachine.State])


func test_full_happy_path() -> void:
	var path: Array[GameStateMachine.State] = [
		S.MAIN_MENU, S.LOADING, S.IN_MATCH, S.PAUSED, S.IN_MATCH, S.GAME_OVER, S.LOADING, S.IN_MATCH,
		S.PAUSED, S.MAIN_MENU,
	]
	for target: GameStateMachine.State in path:
		assert_true(_machine.transition_to(target), "-> %s" % GameStateMachine.state_name(target))
	assert_eq(_machine.get_state(), S.MAIN_MENU)


func test_rejects_skipping_states() -> void:
	assert_false(_machine.transition_to(S.IN_MATCH), "BOOT -> IN_MATCH")
	assert_eq(_machine.get_state(), S.BOOT)
	_machine.transition_to(S.MAIN_MENU)
	assert_false(_machine.transition_to(S.PAUSED), "MAIN_MENU -> PAUSED")
	assert_false(_machine.transition_to(S.GAME_OVER), "MAIN_MENU -> GAME_OVER")
	assert_false(_machine.transition_to(S.MAIN_MENU), "self transition")


func test_in_match_cannot_return_to_menu_without_pausing() -> void:
	_go_to(S.IN_MATCH)
	assert_false(_machine.can_transition_to(S.MAIN_MENU))


func test_quitting_reachable_from_every_state_and_terminal() -> void:
	for state: GameStateMachine.State in [S.BOOT, S.MAIN_MENU, S.LOADING, S.IN_MATCH, S.PAUSED, S.GAME_OVER]:
		var machine: GameStateMachine = GameStateMachine.new()
		_drive(machine, state)
		assert_true(machine.transition_to(S.QUITTING), "%s -> QUITTING" % GameStateMachine.state_name(state))
		for target: GameStateMachine.State in S.values():
			assert_false(machine.can_transition_to(target), "QUITTING is terminal")


func test_emits_state_changed_with_previous_and_current() -> void:
	watch_signals(_machine)
	_machine.transition_to(S.MAIN_MENU)
	assert_signal_emitted_with_parameters(_machine, "state_changed", [S.BOOT, S.MAIN_MENU])


func test_emits_transition_rejected() -> void:
	watch_signals(_machine)
	_machine.transition_to(S.PAUSED)
	assert_signal_emitted_with_parameters(_machine, "transition_rejected", [S.BOOT, S.PAUSED])
	assert_signal_not_emitted(_machine, "state_changed")


func test_is_match_active() -> void:
	_go_to(S.LOADING)
	assert_false(_machine.is_match_active())
	_machine.transition_to(S.IN_MATCH)
	assert_true(_machine.is_match_active())
	_machine.transition_to(S.PAUSED)
	assert_true(_machine.is_match_active())
	_machine.transition_to(S.GAME_OVER)
	assert_false(_machine.is_match_active())


func test_history_is_bounded() -> void:
	_go_to(S.IN_MATCH)
	for i: int in GameStateMachine.HISTORY_CAPACITY:
		_machine.transition_to(S.PAUSED if i % 2 == 0 else S.IN_MATCH)
	assert_eq(_machine.get_history().size(), GameStateMachine.HISTORY_CAPACITY)


func test_reset_returns_to_boot_silently() -> void:
	_go_to(S.PAUSED)
	watch_signals(_machine)
	_machine.reset()
	assert_eq(_machine.get_state(), S.BOOT)
	assert_eq(_machine.get_history().size(), 1)
	assert_signal_not_emitted(_machine, "state_changed")


func test_state_name() -> void:
	assert_eq(GameStateMachine.state_name(S.GAME_OVER), "GAME_OVER")
	assert_eq(GameStateMachine.state_name(99 as GameStateMachine.State), "UNKNOWN")


func _go_to(state: GameStateMachine.State) -> void:
	_drive(_machine, state)


static func _drive(machine: GameStateMachine, state: GameStateMachine.State) -> void:
	var route: Array[GameStateMachine.State] = [S.MAIN_MENU, S.LOADING, S.IN_MATCH, S.PAUSED, S.GAME_OVER]
	if state == S.BOOT:
		return
	for step: GameStateMachine.State in route:
		machine.transition_to(step)
		if step == state:
			return
