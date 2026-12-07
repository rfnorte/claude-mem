class_name ResearchOrderHandler
extends RefCounted
## Executes Research commands (CIVILIZATIONS.md §3): the building must be the
## player's, finished and list the technology; the tech tree must allow it
## now (TechTree.tech_status); the player's cost (with its bonuses) is paid.


func register(processor: CommandProcessor) -> void:
	processor.register(ResearchCommand.TYPE, handle_research)


func handle_research(world: World, command: Command) -> CommandResult:
	var research: ResearchCommand = command as ResearchCommand
	if research == null:
		return CommandResult.failure(&"invalid_command")
	var building: Building = world.get_building(research.building_id)
	if building == null or building.owner != research.player or not building.complete \
			or not building.def.researches.has(research.tech_id):
		return CommandResult.failure(&"invalid_building")
	var status: StringName = TechTree.tech_status(world, research.player, research.tech_id)
	if status != TechTree.OK:
		return CommandResult.failure(status)
	if building.queue.size() >= world.rules.production_queue_max:
		return CommandResult.failure(&"queue_full")
	var def: TechDef = world.tech_def_for(research.player, research.tech_id)
	if not world.get_player(research.player).stock.spend(def.cost):
		return CommandResult.failure(&"cannot_afford")
	building.enqueue(def.id, def.cost)
	world.push_event(&"tech_queued", {"building": building.id, "tech": String(def.id), "player": research.player})
	return CommandResult.success(1)
