class_name ConstructionSystem
extends SimSystem
## Tick step 4: builders walk to their building and work next to it; then each
## unfinished building advances by (n + 2) / (3 * build_time) per second for
## n builders at work (t = t_base * 3 / (n + 2), GAME_BALANCE §1). Stage
## changes and completion notify the views; a finished farm keeps its builder
## as farmer. Deterministic: entities and buildings in id order.

const MAX_ATTEMPTS: int = 40
const COMPLETE_EPSILON: float = 0.000001

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func tick(world: World) -> void:
	var at_work: Dictionary[int, int] = {}
	for entity: Entity in world.get_entities():
		if entity.work.task == Work.Task.BUILD:
			_step(world, entity, at_work)
	for building: Building in world.get_buildings():
		var count: int = at_work.get(building.id, 0)
		if not building.complete and count > 0:
			advance(world, building, count)


## Adds one tick of work by `builder_count` builders.
static func advance(world: World, building: Building, builder_count: int) -> void:
	var before: Building.Stage = building.stage()
	var rate: float = (builder_count + 2.0) / (3.0 * building.def.build_time)
	building.progress = minf(1.0, building.progress + rate * SimClock.TICK_SECONDS)
	if building.progress >= 1.0 - COMPLETE_EPSILON:
		building.progress = 1.0
		building.complete = true
		world.add_stat(&"buildings_completed")
		world.push_event(&"building_completed", {"building": building.id, "def": String(building.def.id),
			"player": building.owner})
	if building.stage() != before:
		world.notify_building_changed(building)


func _step(world: World, entity: Entity, at_work: Dictionary[int, int]) -> void:
	var work: Work = entity.work
	var building: Building = world.get_building(work.target_id)
	if building == null or building.owner != entity.owner:
		work.clear()
		world.push_event(&"worker_idle", {"unit": entity.id})
		return
	if building.complete:
		_after_build(world, entity, building)
		return
	if entity.locomotion.is_active() or entity.locomotion.stepping:
		return
	if Approach.is_at(building.rect(), entity.get_cell(), false):
		work.phase = Work.Phase.WORKING
		work.attempts = 0
		at_work[building.id] = at_work.get(building.id, 0) + 1
		return
	work.phase = Work.Phase.TO_TARGET
	work.attempts += 1
	if work.attempts > MAX_ATTEMPTS:
		work.clear()
		world.push_event(&"worker_idle", {"unit": entity.id})
		return
	navigator.order_approach(world, entity, building.rect(), false)


## A finished farm with room keeps the builder as its farmer; otherwise the builder idles.
func _after_build(world: World, entity: Entity, building: Building) -> void:
	var def: BuildingDef = building.def
	var counts: Dictionary[int, int] = ResourceFinder.gatherer_counts(world)
	var room: bool = def.max_gatherers <= 0 or counts.get(building.id, 0) < def.max_gatherers
	entity.work.clear()
	if def.is_resource() and room and entity.def.carry_capacity > 0:
		entity.work.task = Work.Task.GATHER
		entity.work.target_id = building.id
		entity.work.target_cell = building.origin
		entity.work.resource_type = def.resource_type
		return
	world.push_event(&"worker_idle", {"unit": entity.id})
