class_name ProductionSystem
extends SimSystem
## Tick step after research (TECHNICAL_ARCHITECTURE §7.3): advances the
## first unit of every production queue (technologies belong to ResearchSystem),
## with the owner's effective def and the building's work rate. A finished unit appears on a free
## cell next to the building (south side first) and walks to the rally point.
## It waits, finished, while the owner has no population room or no free cell
## (event production_blocked, once per wait). Buildings in id order.

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func tick(world: World) -> void:
	for building: Building in world.get_buildings():
		if building.complete and not building.queue.is_empty() and world.unit_defs.has_id(building.queue[0]):
			_advance(world, building)


## Ticks needed to produce one unit of `def` in `building` (its work rate).
static func train_ticks_of(def: UnitDef, building: Building = null) -> int:
	return Building.ticks_to_train(def, building.def.work_rate if building != null else 1.0)


func _advance(world: World, building: Building) -> void:
	var def: UnitDef = world.unit_def_for(building.owner, building.queue[0])
	var needed: int = train_ticks_of(def, building)
	if building.train_ticks < needed:
		building.train_ticks += 1
		if building.train_ticks < needed:
			return
	var player: PlayerState = world.get_player(building.owner)
	var unit: Entity = null
	if player != null and player.population_room() >= def.population_cost:
		unit = UnitFactory.spawn(world, def, building.owner, spawn_cell(building))
	if unit == null:
		if building.train_ticks == needed:
			building.train_ticks = needed + 1  # marks the wait so the event is sent once
			world.push_event(&"production_blocked", {"building": building.id, "def": String(def.id),
				"reason": "population" if player == null or player.population_room() < def.population_cost else "space"})
		return
	player.population_used += def.population_cost  # PopulationSystem recounts at the end of the tick
	building.dequeue(0)
	world.add_stat(&"units_trained")
	world.push_event(&"unit_trained", {"unit": unit.id, "def": String(def.id), "building": building.id,
		"player": building.owner})
	if building.rally != Locomotion.NO_CELL:
		var plan: Dictionary[int, Vector2i] = DestinationPlanner.plan(world, [unit], building.rally)
		if plan.has(unit.id):
			navigator.order_move(world, unit, plan[unit.id])


## The cell in front of the building (south-centre, facing the camera).
static func spawn_cell(building: Building) -> Vector2i:
	return building.origin + Vector2i(building.def.footprint.x / 2, building.def.footprint.y)
