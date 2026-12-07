class_name CellInfoPanel
extends PanelContainer
## Shows the logical state of the selected cell (terrain, passability, cost,
## occupant and, for resource sources, what is left) and the cell under the
## cursor. Read-only view of the WorldMap (and of the World for resources).

const NO_CELL: Vector2i = CellHighlight.NO_CELL

var _world_map: WorldMap = null
var _world: World = null
var _selected: Vector2i = NO_CELL
var _hovered: Vector2i = NO_CELL

@onready var _details_label: Label = %DetailsLabel
@onready var _hover_label: Label = %HoverLabel


func _ready() -> void:
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh()


func set_world_map(world_map: WorldMap) -> void:
	_world_map = world_map
	_selected = NO_CELL
	_hovered = NO_CELL
	_refresh()


## World whose resource amounts are shown (optional).
func set_world(world: World) -> void:
	_world = world
	_refresh()


func show_selected(cell: Vector2i) -> void:
	_selected = cell
	_refresh()


func show_hovered(cell: Vector2i) -> void:
	_hovered = cell
	_refresh()


func get_details_text() -> String:
	return _details_label.text


func _refresh() -> void:
	if not is_node_ready():
		return
	_hover_label.text = tr("CELL_INFO_CURSOR") % _cell_text(_hovered)
	if _world_map == null or not _world_map.in_bounds(_selected):
		_details_label.text = tr("CELL_INFO_NONE")
		return
	var terrain: TerrainDef = _world_map.get_terrain(_selected)
	var obstacle: MapObstacle = _world_map.get_obstacle_at(_selected)
	var cost: float = _world_map.move_cost(_selected)
	var lines: PackedStringArray = [
		tr("CELL_INFO_COORDS") % _cell_text(_selected),
		tr("CELL_INFO_TERRAIN") % tr(terrain.name_key),
		tr("CELL_INFO_WALKABLE") % _yes_no(_world_map.is_walkable(_selected)),
		tr("CELL_INFO_BUILDABLE") % _yes_no(_world_map.is_buildable(_selected)),
		tr("CELL_INFO_COST") % ("—" if is_inf(cost) else "%.2f" % cost),
		tr("CELL_INFO_OCCUPANT") % (tr("CELL_INFO_FREE") if obstacle == null else
			"%s #%d (%d×%d)" % [tr(obstacle.def.name_key), obstacle.id, obstacle.get_footprint().x, obstacle.get_footprint().y]),
	]
	if obstacle != null and obstacle.def.is_resource() and _world != null and _world.map == _world_map:
		lines.append(tr("CELL_INFO_RESOURCE") % [_world.resource_left(obstacle.id),
			tr("RESOURCE_NAME_" + String(obstacle.def.resource_type).to_upper())])
	_details_label.text = "\n".join(lines)


func _cell_text(cell: Vector2i) -> String:
	if _world_map == null or not _world_map.in_bounds(cell):
		return "—"
	return "%d, %d" % [cell.x, cell.y]


func _yes_no(value: bool) -> String:
	return tr("COMMON_YES") if value else tr("COMMON_NO")
