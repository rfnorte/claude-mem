class_name PlacementRules
extends RefCounted
## Validation of a building placement (ECONOMY.md §9), shared by the command
## handler and the placement preview. Returns a reason key ("" = valid):
##   unknown_building, unknown_player, out_of_bounds, bad_terrain, blocked
##   (a map object), units_in_the_way (another player's or an animal),
##   not_enough_resources, and the tech tree's reasons (TechTree: another
##   civilization's building, a gap, the age). The player's own units are
##   moved out instead. Costs are the player's (with its bonuses).

const OK: StringName = &""


static func check(world: World, player: int, def: BuildingDef, origin: Vector2i) -> StringName:
	if def == null or not def.player_buildable:
		return &"unknown_building"
	var state: PlayerState = world.get_player(player)
	if state == null:
		return &"unknown_player"
	var status: StringName = TechTree.building_status(world, player, def.id)
	if status != TechTree.OK:
		return status
	def = world.building_def_for(player, def.id)
	for cell: Vector2i in MapObstacle.footprint_cells(origin, def.footprint):
		var reason: StringName = check_cell(world, player, def, cell)
		if reason != OK:
			return reason
	if not state.stock.can_afford(def.cost):
		return &"not_enough_resources"
	return OK


## Reason a single footprint cell refuses the building ("" when it accepts it).
static func check_cell(world: World, player: int, def: BuildingDef, cell: Vector2i) -> StringName:
	if not world.map.in_bounds(cell):
		return &"out_of_bounds"
	var terrain: TerrainDef = world.map.get_terrain(cell)
	if not terrain.buildable or (not def.allowed_terrains.is_empty() and not def.allowed_terrains.has(terrain.id)):
		return &"bad_terrain"
	if world.map.is_occupied(cell):
		return &"blocked"
	var unit: Entity = world.get_entity(world.occupancy.occupant(cell))
	if unit != null and unit.owner != player:
		return &"units_in_the_way"
	return OK
