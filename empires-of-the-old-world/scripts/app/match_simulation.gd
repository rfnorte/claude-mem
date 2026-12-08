class_name MatchSimulation
extends RefCounted
## Assembles and drives the simulation of a match: World + systems in the tick
## order of TECHNICAL_ARCHITECTURE §7.3 + command pipeline + fixed-step clock.
## Pure (no nodes, no autoloads): tests and benchmarks run it headless.

const TICK_SAMPLES: int = 120

var world: World
var clock: SimClock = SimClock.new()
var navigator: Navigator
var commands: CommandQueue = CommandQueue.new()
var processor: CommandProcessor = CommandProcessor.new()
var command_system: CommandSystem
## Kept alive here: the processor only holds Callables bound to them.
var move_orders: MoveOrderHandler
var gather_orders: GatherOrderHandler
var construction_orders: ConstructionOrderHandler
var combat_orders: CombatOrderHandler
var production_orders: ProductionOrderHandler = ProductionOrderHandler.new()
var research_orders: ResearchOrderHandler = ResearchOrderHandler.new()
var scenario_orders: ScenarioOrderHandler
var combat_system: CombatSystem
var victory: VictorySystem = VictorySystem.new()
## Computer opponents (F7): each acts before the world ticks, only through
## Commands submitted to this simulation's queue.
var ais: Array[AIPlayer] = []
## Campaign mission running on this match (F9; null in free battles): tick step 11.
var mission: MissionRunner = null
var paused: bool = false

## Wall-clock cost of the last ticks in microseconds (diagnostics only).
var _tick_usec: PackedInt32Array = PackedInt32Array()


func _init(match_world: World) -> void:
	world = match_world
	navigator = Navigator.new(world)
	move_orders = MoveOrderHandler.new(navigator)
	move_orders.register(processor)
	gather_orders = GatherOrderHandler.new(navigator)
	gather_orders.register(processor)
	construction_orders = ConstructionOrderHandler.new(navigator)
	construction_orders.register(processor)
	combat_orders = CombatOrderHandler.new(navigator)
	combat_orders.register(processor)
	production_orders.register(processor)
	research_orders.register(processor)
	scenario_orders = ScenarioOrderHandler.new(navigator)
	scenario_orders.register(processor)
	command_system = CommandSystem.new(commands, processor)
	combat_system = CombatSystem.new(navigator)
	world.systems = [
		command_system,
		ResearchSystem.new(),
		ProductionSystem.new(navigator),
		ConstructionSystem.new(navigator),
		EconomySystem.new(navigator),
		PathfindingSystem.new(navigator),
		MovementSystem.new(navigator),
		combat_system,
		AuraSystem.new(combat_system),
		UnitBehaviourSystem.new(),
		PopulationSystem.new(),
		victory,
	]
	PopulationSystem.recount(world)
	# Region labels are computed now rather than inside the first move order's tick.
	world.regions.region_count()


static func create(world_map: WorldMap, unit_defs: DefCatalog) -> MatchSimulation:
	return MatchSimulation.new(World.new(world_map, unit_defs))


func add_player(player_id: int) -> PlayerState:
	var player: PlayerState = world.add_player(player_id)
	PopulationSystem.recount(world)
	return player


## Adds a computer opponent for `player_id` (data/ai_profiles/<difficulty>.tres);
## null when the difficulty is unknown or the player does not exist.
func add_ai(player_id: int, difficulty: StringName, rng_seed: int = 1) -> AIPlayer:
	if world.get_player(player_id) == null or AIPlayer.load_profile(difficulty) == null:
		return null
	var ai: AIPlayer = AIPlayer.new(world, player_id, difficulty, submit, rng_seed)
	ais.append(ai)
	return ai


## Runs `runner` as the last system of every tick (CAMPAIGN.md §3).
func set_mission(runner: MissionRunner) -> void:
	assert(mission == null, "a match runs one mission")
	mission = runner
	world.systems.append(runner)


func get_ai(player_id: int) -> AIPlayer:
	for ai: AIPlayer in ais:
		if ai.player_id == player_id:
			return ai
	return null


## Simulation state of the match: the world, the queues that are part of the
## deterministic state (pending commands and path requests, in order) and the
## AIs (F7; absent in older data = no AI).
func to_dict() -> Dictionary:
	var ai_list: Array = []
	for ai: AIPlayer in ais:
		ai_list.append(ai.to_dict())
	var data: Dictionary = {"world": world.to_dict(), "path_queue": navigator.requests.ids(), "commands": commands.to_list(),
		"ai": ai_list}
	if mission != null:
		data["mission"] = mission.to_dict()
	return data


## Null when the data is invalid, or holds a mission other than `mission_def`.
static func from_dict(data: Dictionary, terrains: DefCatalog, obstacles: DefCatalog, unit_defs: DefCatalog,
		mission_def: MissionDef = null) -> MatchSimulation:
	var world_data: Dictionary = data.get("world", {})
	var restored: World = World.from_dict(world_data, terrains, obstacles, unit_defs)
	if restored == null:
		return null
	var sim: MatchSimulation = MatchSimulation.new(restored)
	for entry: Variant in data.get("path_queue", []):
		var entity_id: int = entry
		sim.navigator.requests.push(entity_id)
	# Units waiting for a path that were not in the saved queue (older data).
	for entity: Entity in restored.get_entities():
		if entity.locomotion.status == Locomotion.Status.PATH_PENDING:
			sim.navigator.requests.push(entity.id)
	for entry: Variant in data.get("commands", []):
		var command_data: Dictionary = entry
		var command: Command = CommandCodec.from_dict(command_data)
		if command == null:
			return null
		sim.submit(command)
	for entry: Variant in data.get("ai", []):
		var ai_data: Dictionary = entry
		var ai: AIPlayer = AIPlayer.from_dict(ai_data, restored, sim.submit)
		if ai == null:
			return null
		sim.ais.append(ai)
	if data.has("mission"):
		var mission_data: Dictionary = data["mission"]
		var runner: MissionRunner = MissionRunner.from_dict(mission_data, mission_def, sim.submit)
		if runner == null:
			return null
		sim.set_mission(runner)
	return sim


func submit(command: Command) -> void:
	commands.submit(command)


## Advances real time; runs the due ticks. Returns how many ran.
func advance(delta: float) -> int:
	if paused:
		return 0
	var ticks: int = clock.advance(delta)
	step(ticks)
	return ticks


func step(ticks: int = 1) -> void:
	for _i: int in ticks:
		var started: int = Time.get_ticks_usec()
		for ai: AIPlayer in ais:
			ai.update()
		world.tick()
		_tick_usec.append(Time.get_ticks_usec() - started)
		if _tick_usec.size() > TICK_SAMPLES:
			_tick_usec.remove_at(0)


func get_alpha() -> float:
	return clock.get_alpha()


## Debug/setup spawning (not a Command): ignores costs; with `respect_population`
## it creates at most the owner's free population room.
func spawn_units(def_id: StringName, owner: int, near: Vector2i, count: int, respect_population: bool = false) -> Array[Entity]:
	var def: UnitDef = world.unit_defs.get_by_id(def_id) as UnitDef
	if def == null:
		return []
	var player: PlayerState = world.get_player(owner)
	if respect_population and player != null and def.population_cost > 0:
		count = mini(count, player.population_room() / def.population_cost)
	var spawned: Array[Entity] = UnitFactory.spawn_group(world, def, owner, near, count)
	PopulationSystem.recount(world)
	return spawned


## Average and maximum tick cost (ms) over the last TICK_SAMPLES ticks.
func tick_stats() -> Dictionary:
	var total: int = 0
	var worst: int = 0
	for usec: int in _tick_usec:
		total += usec
		worst = maxi(worst, usec)
	var count: int = maxi(_tick_usec.size(), 1)
	return {"avg_ms": total / 1000.0 / count, "max_ms": worst / 1000.0, "samples": _tick_usec.size()}
