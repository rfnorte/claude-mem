class_name SessionStart
extends RefCounted
## How a played match begins (F7). Against an AI (MapRequest.has_ai): both
## players get a town centre, villagers and resources on connected land
## (MatchStart), the enemy its civilization and an AIPlayer of the requested
## difficulty. Without one (`--ai=none`): the player alone at the map centre,
## the sandbox of F4–F6. Setup, not a Command: runs once before the first tick.

const PLAYER: int = 1
const ENEMY: int = 2

## The player's start (null when no site fitted a town centre).
var setup: MatchSetup = null
## The opponent (null without one).
var ai: AIPlayer = null
## Why the requested opponent could not be set up ("" when it was, or none was asked).
var problem: String = ""


static func begin(sim: MatchSimulation, request: MapRequest) -> SessionStart:
	var start: SessionStart = SessionStart.new()
	if request.has_ai():
		start._begin_versus_ai(sim, request)
		if start.setup != null:
			return start
	var alone: MatchSetup = MatchSetup.new(sim.world, request.rng_seed)
	if alone.set_up_player(PLAYER, sim.world.map.get_size() / 2):
		start.setup = alone
	return start


func _begin_versus_ai(sim: MatchSimulation, request: MapRequest) -> void:
	var match_start: MatchStart = MatchStart.two_players(sim, PLAYER, ENEMY, request.rng_seed,
		MapGenerator.is_symmetric(request.template))
	if match_start == null:
		problem = "no two connected starts on %s; playing without an opponent" % request.describe()
		return
	setup = match_start.setups[0]
	if not sim.world.set_civilization(ENEMY, request.enemy_civ):
		problem = "unknown enemy civilization %s" % request.enemy_civ
	ai = sim.add_ai(ENEMY, request.ai_difficulty, request.rng_seed + ENEMY)
	if ai == null:
		problem = "unknown AI difficulty %s" % request.ai_difficulty
