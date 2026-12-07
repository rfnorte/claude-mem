class_name PlacementMode
extends RefCounted
## State of "place a building" (ECONOMY.md §9, §11): the building being placed
## follows the cursor (centred on it); every move re-validates each footprint
## cell for the preview and the whole placement (resources included) for the
## confirmation. Pure: produces the PlaceBuilding command, never changes the world.

var def: BuildingDef = null
var origin: Vector2i = Vector2i.ZERO
## Result of PlacementRules.check for `origin` ("" = valid).
var reason: StringName = &"unknown_building"


func begin(world: World, building_id: StringName) -> bool:
	def = world.map.obstacle_defs.get_by_id(building_id) as BuildingDef
	if def == null or not def.player_buildable:
		def = null
		return false
	return true


func is_active() -> bool:
	return def != null


func cancel() -> void:
	def = null
	reason = &"unknown_building"


## Origin that centres the footprint on `cursor_cell`.
func origin_for(cursor_cell: Vector2i) -> Vector2i:
	return cursor_cell - (def.footprint - Vector2i.ONE) / 2


## Moves the building under `cursor_cell`; returns the per-cell verdicts (footprint row order).
func update(world: World, player: int, cursor_cell: Vector2i) -> Array[bool]:
	var verdicts: Array[bool] = []
	if not is_active():
		return verdicts
	origin = origin_for(cursor_cell)
	for cell: Vector2i in MapObstacle.footprint_cells(origin, def.footprint):
		verdicts.append(PlacementRules.check_cell(world, player, def, cell) == PlacementRules.OK)
	reason = PlacementRules.check(world, player, def, origin)
	return verdicts


func is_valid() -> bool:
	return is_active() and reason == PlacementRules.OK


func command(player: int, builders: PackedInt32Array) -> PlaceBuildingCommand:
	return PlaceBuildingCommand.new(player, builders, def.id, origin)
