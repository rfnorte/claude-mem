class_name AICapture
extends RefCounted
## F7 visual QA for WorldCapture (`--capture=<dir> --capture-ai`): the match
## against the AI is played on with the player idle, and WorldCapture shoots
## the AI's base when its economy is under way and the player's base when the
## first attack has arrived. Pure stepping helpers; WorldCapture shoots.

const ARG: String = "--capture-ai"
## Match times (s) of the shots: the AI's base, then its attack on the idle player.
const BASE_SECONDS: float = 600.0
const ATTACK_SECONDS: float = 1260.0
## Ticks simulated between two event flushes (keeps the views in step).
const STEP_TICKS: int = 200


static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


## Plays the match on until `seconds` of match time, delivering the events to the views.
static func advance_to(session: GameSession, seconds: float) -> void:
	var target: int = roundi(seconds / SimClock.TICK_SECONDS)
	while session.simulation.world.tick_count < target:
		session.simulation.step(mini(STEP_TICKS, target - session.simulation.world.tick_count))
		session.flush_events()
	# The HUD clock counts frames, not ticks: show the match time the shot is at.
	session.elapsed_seconds = seconds
	session.update_stats()


## Centre of the first AI's town centre (or of its base).
static func ai_centre(session: GameSession) -> Vector2:
	var ai: AIPlayer = session.simulation.ais[0]
	var town_centre: Building = ai.ctx.census.town_center
	return town_centre.centre() if town_centre != null else ai.ctx.census.base_centre()
