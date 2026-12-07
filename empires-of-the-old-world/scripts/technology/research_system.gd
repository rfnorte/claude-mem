class_name ResearchSystem
extends SimSystem
## Tick step 2 (TECHNICAL_ARCHITECTURE §7.3): advances the technology at the
## head of every queue; a finished one is added to the player's researched
## list (an age also raises the player's age), the effective defs are rebuilt
## and the player's units, buildings and queues move onto them (ADR-040).
## Units at the head of a queue are left to the ProductionSystem.


func tick(world: World) -> void:
	for building: Building in world.get_buildings():
		if building.complete and not building.queue.is_empty() and world.tech_defs.has_id(building.queue[0]):
			_advance(world, building)


## Ticks one research takes for `player` in `building` (also read by the UI).
static func ticks_to_research(world: World, building: Building, tech_id: StringName) -> int:
	var def: TechDef = world.tech_def_for(building.owner, tech_id)
	return Building.ticks_for(def.research_time, building.def.work_rate)


func _advance(world: World, building: Building) -> void:
	var tech_id: StringName = building.queue[0]
	building.train_ticks += 1
	if building.train_ticks < ticks_to_research(world, building, tech_id):
		return
	building.dequeue(0)
	complete(world, building.owner, tech_id, building.id)


## Applies a finished technology to `player_id` (also used by tests and scenarios).
static func complete(world: World, player_id: int, tech_id: StringName, building_id: int = 0) -> void:
	var player: PlayerState = world.get_player(player_id)
	var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
	if player == null or def == null or player.has_researched(tech_id):
		return
	player.researched.append(tech_id)
	if def is AgeDef:
		var age_def: AgeDef = def
		player.age = maxi(player.age, age_def.age_reached)
	world.refresh_player(player_id)
	world.add_stat(&"techs_researched")
	world.push_event(&"tech_researched", {"tech": String(tech_id), "player": player_id, "building": building_id})
	if def is AgeDef:
		world.push_event(&"age_reached", {"player": player_id, "age": player.age, "tech": String(tech_id)})
