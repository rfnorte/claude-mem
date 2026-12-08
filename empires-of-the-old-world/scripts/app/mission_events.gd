class_name MissionEvents
extends RefCounted
## Turns the events of a campaign mission into what the player sees (F9,
## CAMPAIGN.md §4): objectives and their changes (with a notification),
## dialogues (a pausing one holds the simulation until it is closed), history
## cards, camera moves, Codex unlocks, the mission timer; and the end of the
## mission into the match outcome. The session owns it while a mission runs.

const OBJECTIVE_NOTICES: Dictionary[String, String] = {
	"active": "MISSION_OBJECTIVE_NEW", "completed": "MISSION_OBJECTIVE_DONE", "failed": "MISSION_OBJECTIVE_FAILED",
}

var simulation: MatchSimulation
var runner: MissionRunner
## Codex of the campaigns (titles of unlocked entries; may be null).
var codex: DefCatalog = null
## Open dialogues that hold the simulation.
var pausing: int = 0

var _hud: MatchHud
var _focus: Callable


## `focus` is called with a cell to move the camera there.
func _init(sim: MatchSimulation, hud: MatchHud, focus: Callable, codex_catalog: DefCatalog = null) -> void:
	simulation = sim
	runner = sim.mission
	_hud = hud
	_focus = focus
	codex = codex_catalog
	_hud.mission_overlay.set_mission(runner.mission)
	_hud.mission_overlay.dialogue_closed.connect(_on_dialogue_closed)
	_hud.mission_overlay.set_objectives(runner.objective_states())


## Shows `event`; returns the match outcome it decides (NONE for most events).
func present(event: Dictionary) -> MatchOutcome.Value:
	var type: StringName = event["type"]
	var overlay: MissionOverlay = _hud.mission_overlay
	match type:
		&"mission_started":
			overlay.set_objectives(runner.objective_states())
		&"objective_changed":
			overlay.set_objectives(runner.objective_states())
			_notify_objective(event)
		&"mission_dialogue":
			var pause: bool = event.get("pause", false)
			if pause:
				pausing += 1
				simulation.paused = true
			overlay.play_dialogue(StringName(str(event.get("dialogue", ""))), pause)
		&"mission_history":
			overlay.show_history(StringName(str(event.get("note", ""))))
		&"mission_camera":
			var cell: Array = event.get("cell", [0, 0])
			var x: int = cell[0]
			var y: int = cell[1]
			_focus.call(Vector2i(x, y))
		&"codex_unlocked":
			var entry: CodexEntryDef = codex.get_by_id(StringName(str(event.get("entry", "")))) as CodexEntryDef \
				if codex != null else null
			var title: String = TranslationServer.translate(entry.title_key) if entry != null else ""
			var text: String = TranslationServer.translate("MISSION_CODEX_UNLOCKED") % title
			_hud.notify(text, &"book", UISkin.INK_GOLD)
		&"mission_ended":
			return MatchOutcome.Value.VICTORY if str(event.get("outcome", "")) == "victory" else MatchOutcome.Value.DEFEAT
	return MatchOutcome.Value.NONE


## Mission timer: the one that ends first, in seconds left (hidden when none runs).
func refresh() -> void:
	var soonest: int = -1
	var label: String = ""
	for timer_id: StringName in runner.state.timers:
		var end_tick: int = runner.state.timer_end(timer_id)
		if end_tick >= 0 and (soonest < 0 or end_tick < soonest):
			soonest = end_tick
			label = str(runner.state.timers[timer_id][1])
	var left: int = ceili((soonest - simulation.world.tick_count) / float(SimClock.TICK_RATE)) if soonest >= 0 else 0
	_hud.mission_overlay.set_timer(label if soonest >= 0 else "", left)


func _notify_objective(event: Dictionary) -> void:
	var state: String = str(event.get("state", ""))
	var objective: ObjectiveDef = runner.mission.get_objective(StringName(str(event.get("objective", ""))))
	if objective == null or not OBJECTIVE_NOTICES.has(state):
		return
	var text: String = TranslationServer.translate(OBJECTIVE_NOTICES[state]) % TranslationServer.translate(objective.text_key)
	var colour: Color = UISkin.INK_RED if state == "failed" else (UISkin.INK_GREEN if state == "completed" else UISkin.INK_GOLD)
	_hud.notify(text, &"star" if state == "completed" else &"chevron", colour)


func _on_dialogue_closed(_dialogue_id: StringName, pause: bool) -> void:
	if not pause:
		return
	pausing = maxi(pausing - 1, 0)
	if pausing == 0:
		simulation.paused = false
