class_name MissionPlaythrough
extends RefCounted
## Plays a campaign mission headless for its "happy path" test (F9,
## CAMPAIGN.md §7): starts it like the game does (MissionStart), advances the
## simulation until a condition holds and gives the player's orders as
## Commands, exactly as the interface would.

const PLAYER: int = 1

var start: MissionStart
var sim: MatchSimulation
var runner: MissionRunner
## Seconds of simulation played.
var seconds: float = 0.0


func _init(mission_id: StringName, difficulty: int = 1) -> void:
	var catalog: CampaignCatalog = CampaignCatalog.load_all()
	start = MissionStart.begin(catalog.get_mission(mission_id), difficulty, World.load_unit_defs())
	sim = start.simulation
	runner = sim.mission if sim != null else null


## Steps until `done` returns true or `max_seconds` pass (or the mission ends); true when `done` held.
func run_until(done: Callable, max_seconds: float) -> bool:
	var limit: int = roundi(max_seconds * SimClock.TICK_RATE)
	for _i: int in limit:
		if done.call():
			return true
		if runner.is_over():
			return done.call()
		sim.step()
		seconds += SimClock.TICK_SECONDS
	return done.call()


func run_for(max_seconds: float) -> void:
	run_until(func() -> bool: return false, max_seconds)


func objective(id: StringName) -> MissionState.Objective:
	return runner.state.objective(id)


func is_completed(id: StringName) -> bool:
	return objective(id) == MissionState.Objective.COMPLETED


## The player's living soldiers (everything that is not a villager).
func army() -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in sim.world.get_entities():
		if entity.owner == PLAYER and entity.hp > 0 and not entity.def.can_build and (entity.def.attack_melee > 0 or entity.def.attack_pierce > 0):
			ids.append(entity.id)
	return ids


func tagged(tag: StringName) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in sim.world.tags.units(sim.world, tag):
		if entity.owner == PLAYER:
			ids.append(entity.id)
	return ids


func move(ids: PackedInt32Array, area_id: StringName) -> void:
	sim.submit(MoveCommand.new(PLAYER, ids, runner.area_cell(area_id)))


## Sends `ids` against every building of `tag`, one after the other; true when all fell.
func raze(ids: PackedInt32Array, tag: StringName, seconds_each: float = 120.0) -> bool:
	for building: Building in sim.world.tags.buildings(sim.world, tag):
		var target: int = building.id
		sim.submit(AttackCommand.new(PLAYER, army() if ids.is_empty() else ids, 0, target))
		if not run_until(_fallen.bind(target), seconds_each):
			return false
	return true


func _fallen(building_id: int) -> bool:
	var building: Building = sim.world.get_building(building_id)
	return building == null or building.hp() <= 0


## Sends the army against every unit of `tag`; true when none is left.
func destroy_units(tag: StringName, max_seconds: float = 120.0) -> bool:
	var targets: Array[Entity] = sim.world.tags.units(sim.world, tag)
	if not targets.is_empty():
		sim.submit(AttackCommand.new(PLAYER, army(), targets[0].id, 0))
	return run_until(_hunt.bind(tag), max_seconds)


## True when no unit of `tag` is left; re-targets the army every 2 s meanwhile.
func _hunt(tag: StringName) -> bool:
	var left: Array[Entity] = sim.world.tags.units(sim.world, tag)
	if not left.is_empty() and sim.world.tick_count % 40 == 0:
		sim.submit(AttackCommand.new(PLAYER, army(), left[0].id, 0))
	return left.is_empty()
