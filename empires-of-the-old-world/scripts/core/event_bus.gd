extends Node
## Application-wide event hub (autoload "EventBus").
##
## Holds only typed signals — no state and no logic. Modules emit here to notify
## other modules (UI, audio, diagnostics) without depending on them directly.
## Simulation events (from F0.3 onwards) are flushed here at the end of each tick.

# Signals are emitted by other scripts, so the "unused signal" warning does not apply here.
@warning_ignore_start("unused_signal")

## Application / game flow
signal game_state_changed(previous: GameStateMachine.State, current: GameStateMachine.State)
signal match_started(is_new_match: bool)
signal match_suspended
signal match_ended(outcome: MatchOutcome.Value)
signal pause_changed(is_paused: bool)
## A save, load or autosave finished (F10): translated `message`, `ok` false when it failed.
signal save_notice(message: String, ok: bool)

## Settings and presentation
signal settings_applied
signal locale_changed(locale: String)
signal ui_scale_changed(ui_scale: float)

## Diagnostics
signal diagnostics_visibility_changed(is_visible: bool)

@warning_ignore_restore("unused_signal")
