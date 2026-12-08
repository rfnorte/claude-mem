class_name MatchStart
extends RefCounted
## Start of a two-player match (F7): both starts on land joined by a path
## (MatchSetup.start_cells), each with its town centre, villagers and nearby
## resources (MatchSetup.set_up_player, the opponent with its own seed).
## Used by GameSession for player vs AI and by the AI soak runner and tests
## for AI vs AI. Setup, not a Command: runs once before the first tick.

## Seed offset of the second start's resource scatter (different but reproducible).
const SECOND_SEED_OFFSET: int = 7919

var setups: Array[MatchSetup] = []
## Cells the starts were placed around (same order as the players).
var cells: Array[Vector2i] = []


## Sets up `first` and `second`; null when the map has no two connected starts.
## `mirrored` (F10, point-symmetric map types): the second start is the mirror
## image of the first (MatchSetup.mirror_of), so both are identical.
static func two_players(sim: MatchSimulation, first: int, second: int, rng_seed: int,
		mirrored: bool = false) -> MatchStart:
	var start: MatchStart = MatchStart.new()
	start.cells = MatchSetup.start_cells(sim.world)
	if start.cells.size() < 2:
		return null
	var players: Array[int] = [first, second]
	for index: int in players.size():
		var setup: MatchSetup = MatchSetup.new(sim.world, rng_seed + index * SECOND_SEED_OFFSET)
		var placed: bool = setup.mirror_of(players[index], start.setups[0]) if mirrored and index == 1 \
			else setup.set_up_player(players[index], start.cells[index])
		if not placed:
			return null
		start.setups.append(setup)
	PopulationSystem.recount(sim.world)
	return start


## A headless AI vs AI match on a generated map (soak test, benchmarks, tests).
## `levels` and `civs` are per player (1 and 2). Null when the map has no starts.
static func ai_match(request: MapRequest, levels: Array[StringName], civs: Array[StringName]) -> MatchSimulation:
	var world_map: WorldMap = MapGenerator.new().generate(request)
	var sim: MatchSimulation = MatchSimulation.create(world_map, World.load_unit_defs())
	if two_players(sim, 1, 2, request.rng_seed, MapGenerator.is_symmetric(request.template)) == null:
		return null
	for index: int in 2:
		sim.world.set_civilization(index + 1, civs[index])
		if sim.add_ai(index + 1, levels[index], request.rng_seed + index) == null:
			return null
	return sim
