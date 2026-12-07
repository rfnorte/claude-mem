class_name PopulationSystem
extends SimSystem
## Last tick step: recounts each player's population (ECONOMY.md §7):
## used = population_cost of the player's units; cap = population of the
## player's finished buildings, limited by GameRules.population_max.


func tick(world: World) -> void:
	recount(world)


static func recount(world: World) -> void:
	for player: PlayerState in world.players.values():
		player.population_used = 0
		player.population_cap = 0
	for entity: Entity in world.get_entities():
		var owner: PlayerState = world.get_player(entity.owner)
		if owner != null:
			owner.population_used += entity.def.population_cost
	for building: Building in world.get_buildings():
		var owner: PlayerState = world.get_player(building.owner)
		if owner != null and building.complete:
			owner.population_cap += building.def.population
	for player: PlayerState in world.players.values():
		player.population_cap = mini(player.population_cap, world.rules.population_max)
