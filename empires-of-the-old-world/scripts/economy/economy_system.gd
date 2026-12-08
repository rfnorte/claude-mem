class_name EconomySystem
extends SimSystem
## Tick step 5: the gathering cycle of workers (ECONOMY.md §3).
##   TO_TARGET -> WORKING (harvest into the load) -> TO_DROPOFF (deposit) -> TO_TARGET
## Hunting: the worker walks next to the animal, which becomes a carcass
## (its def's harvest_obstacle) gathered like any other source - there is no
## combat. Resources are conserved: a unit leaves the source exactly when it
## enters the load, and the load enters the stock in one step at the drop-off.
## Entities are processed in id order (deterministic).

## Ticks (or failed approaches) before a worker gives up its target.
const MAX_ATTEMPTS: int = 40

var navigator: Navigator

## Workers assigned to each source, recomputed at the start of each tick.
var _gatherers: Dictionary[int, int] = {}
## Workers already at work on each source this tick (max_gatherers admission).
var _working: Dictionary[int, int] = {}


func _init(nav: Navigator) -> void:
	navigator = nav


func tick(world: World) -> void:
	_gatherers = ResourceFinder.gatherer_counts(world)
	_working = _working_counts(world)
	for entity: Entity in world.get_entities():
		match entity.work.task:
			Work.Task.GATHER:
				_gather(world, entity)
			Work.Task.DEPOSIT:
				_carry_home(world, entity)


# --- Gathering -------------------------------------------------------------------------

func _gather(world: World, entity: Entity) -> void:
	var work: Work = entity.work
	if work.phase == Work.Phase.TO_DROPOFF:
		_carry_home(world, entity)
		return
	if work.target_unit != 0 and not _hunt(world, entity):
		return
	if not ResourceFinder.source_usable(world, entity.owner, work.target_id):
		if not _retarget(world, entity):
			_finish(world, entity)
		return
	var source: MapObstacle = world.map.get_obstacle(work.target_id)
	if work.carry_amount > 0 and (work.carry_type != source.def.resource_type or work.carry_amount >= entity.def.carry_capacity):
		work.phase = Work.Phase.TO_DROPOFF
		return
	var rect: Rect2i = Rect2i(source.origin, source.def.footprint)
	if _moving(entity):
		return
	if work.phase != Work.Phase.WORKING and _is_full(source):
		if not _retarget(world, entity, source.id):
			_finish(world, entity)
		return
	if Approach.is_at(rect, entity.get_cell(), source.def.gather_inside):
		if work.phase != Work.Phase.WORKING:
			_working[source.id] = _working.get(source.id, 0) + 1
		work.phase = Work.Phase.WORKING
		work.attempts = 0
		_harvest(world, entity, source)
		return
	work.phase = Work.Phase.TO_TARGET
	if not _approach(world, entity, rect, source.def.gather_inside) and not _retarget(world, entity, work.target_id):
		_finish(world, entity)


## Adds this tick's work to the load, taking whole units from the source.
func _harvest(world: World, entity: Entity, source: MapObstacle) -> void:
	var work: Work = entity.work
	var capacity: int = entity.def.carry_capacity
	work.carry_type = source.def.resource_type
	var source_def: ObstacleDef = world.source_def(source.id)  # a farm with its owner's bonuses
	work.progress += source_def.gather_rate * entity.def.gather_factor(source_def.resource_type) * SimClock.TICK_SECONDS
	while work.progress >= 1.0 and work.carry_amount < capacity:
		if world.take_resource(source.id, 1) == 0:
			break
		work.progress -= 1.0
		work.carry_amount += 1
		world.add_stat(StringName("gathered_" + String(work.carry_type)))
	if work.carry_amount >= capacity:
		work.progress = 0.0
		work.phase = Work.Phase.TO_DROPOFF


## Hunting step; true when target_id now names the carcass to gather from.
func _hunt(world: World, entity: Entity) -> bool:
	var work: Work = entity.work
	var animal: Entity = world.get_entity(work.target_unit)
	if animal == null:
		var carcass: MapObstacle = world.map.get_obstacle_at(work.target_cell)
		work.target_unit = 0
		work.target_id = carcass.id if carcass != null and carcass.def.resource_type == work.resource_type else 0
		return true
	work.target_cell = animal.get_cell()
	if _moving(entity):
		return false
	var rect: Rect2i = Rect2i(animal.get_cell(), Vector2i.ONE)
	if Approach.is_at(rect, entity.get_cell(), false):
		work.target_unit = 0
		work.target_id = _take_animal(world, animal)
		return true
	if not _approach(world, entity, rect, false):
		work.target_unit = 0
		work.target_id = 0
		return true
	return false


## The animal leaves the world and its harvest object takes its cell; returns its id (0 if none).
func _take_animal(world: World, animal: Entity) -> int:
	var cell: Vector2i = animal.get_cell()
	var carcass_id: StringName = animal.def.harvest_obstacle
	world.remove_entity(animal.id)
	var object_id: int = world.map.place_obstacle(carcass_id, cell)
	world.push_event(&"animal_harvested", {"unit": animal.id, "object": object_id, "cell": [cell.x, cell.y]})
	return object_id


## Picks the nearest usable source of the same type around the last target.
func _retarget(world: World, entity: Entity, exclude_id: int = 0) -> bool:
	var work: Work = entity.work
	if work.resource_type.is_empty():
		return false
	var around: Vector2i = work.target_cell if work.target_cell != Locomotion.NO_CELL else entity.get_cell()
	var found: int = ResourceFinder.nearest_source(world, entity.owner, work.resource_type, around,
		world.rules.resource_search_radius, _gatherers, exclude_id)
	if found == 0:
		return false
	var source: MapObstacle = world.map.get_obstacle(found)
	var old_count: int = _gatherers.get(work.target_id, 1)
	var new_count: int = _gatherers.get(found, 0)
	_gatherers[work.target_id] = maxi(old_count - 1, 0)
	_gatherers[found] = new_count + 1
	work.target_id = found
	work.target_cell = source.origin
	work.phase = Work.Phase.TO_TARGET
	work.attempts = 0
	return true


## Nothing left to gather: deliver the load (if any), then stop.
func _finish(world: World, entity: Entity) -> void:
	var work: Work = entity.work
	if work.carry_amount > 0:
		work.task = Work.Task.DEPOSIT
		work.target_id = 0
		work.phase = Work.Phase.TO_DROPOFF
		return
	work.clear()
	world.push_event(&"worker_idle", {"unit": entity.id})


# --- Delivery --------------------------------------------------------------------------

func _carry_home(world: World, entity: Entity) -> void:
	var work: Work = entity.work
	if work.carry_amount <= 0:
		_after_delivery(world, entity)
		return
	# The drop-off is chosen when the worker stops, not on every tick of the walk
	# (the nearest-drop-off search was the economy's hot spot: bench_economy).
	if _moving(entity):
		return
	var dropoff: Building = world.get_building(work.target_id) if work.task == Work.Task.DEPOSIT else null
	if dropoff == null or dropoff.owner != entity.owner or not dropoff.accepts(work.carry_type):
		dropoff = ResourceFinder.nearest_dropoff(world, entity.owner, work.carry_type, entity.position)
	if dropoff == null:
		world.add_stat(&"no_dropoff_ticks")
		return
	if Approach.is_at(dropoff.rect(), entity.get_cell(), false):
		_deposit(world, entity)
		return
	_approach(world, entity, dropoff.rect(), false)


## Moves the whole load into the owner's stock (all or nothing).
func _deposit(world: World, entity: Entity) -> void:
	var work: Work = entity.work
	var player: PlayerState = world.get_player(entity.owner)
	if player == null or not player.stock.add(work.carry_type, work.carry_amount):
		world.add_stat(&"deposits_refused")
		return
	world.add_stat(StringName("deposited_" + String(work.carry_type)), work.carry_amount)
	world.match_stats.add(entity.owner, "gathered_" + String(work.carry_type), work.carry_amount)
	world.push_event(&"resources_deposited", {"unit": entity.id, "player": entity.owner,
		"resource": String(work.carry_type), "amount": work.carry_amount})
	work.carry_amount = 0
	work.carry_type = &""
	work.attempts = 0
	_after_delivery(world, entity)


func _after_delivery(world: World, entity: Entity) -> void:
	var work: Work = entity.work
	if work.task == Work.Task.DEPOSIT:
		work.clear()
		world.push_event(&"worker_idle", {"unit": entity.id})
		return
	work.phase = Work.Phase.TO_TARGET


# --- Helpers ---------------------------------------------------------------------------

## Gatherers in the WORKING phase per source (they keep their place; newcomers wait their turn).
static func _working_counts(world: World) -> Dictionary[int, int]:
	var counts: Dictionary[int, int] = {}
	for entity: Entity in world.get_entities():
		var work: Work = entity.work
		if work.task == Work.Task.GATHER and work.phase == Work.Phase.WORKING:
			counts[work.target_id] = counts.get(work.target_id, 0) + 1
	return counts


func _is_full(source: MapObstacle) -> bool:
	var limit: int = source.def.max_gatherers
	return limit > 0 and _working.get(source.id, 0) >= limit


static func _moving(entity: Entity) -> bool:
	return entity.locomotion.is_active() or entity.locomotion.stepping


## Requests a walk to a work position; false after MAX_ATTEMPTS failures.
func _approach(world: World, entity: Entity, rect: Rect2i, inside: bool) -> bool:
	var work: Work = entity.work
	work.attempts += 1
	if work.attempts > MAX_ATTEMPTS:
		work.attempts = 0
		return false
	navigator.order_approach(world, entity, rect, inside)
	return true
