class_name SelectionPanel
extends PanelContainer
## Shows the current unit selection: count, and for a single unit its type,
## id, state, cell, destination, speed and hit points. Reads the World; the
## session refreshes it when the selection changes and a few times per second.

var _world: World = null
var _ids: PackedInt32Array = PackedInt32Array()

@onready var _title_label: Label = %TitleLabel
@onready var _details_label: Label = %DetailsLabel


func set_world(world: World) -> void:
	_world = world
	show_selection(PackedInt32Array())


func show_selection(unit_ids: PackedInt32Array) -> void:
	_ids = unit_ids
	refresh()


func refresh() -> void:
	visible = _world != null and not _ids.is_empty()
	if not visible:
		return
	_title_label.text = tr("SELECTION_COUNT") % _ids.size()
	_details_label.text = get_details_text()


func get_details_text() -> String:
	if _world == null or _ids.is_empty():
		return ""
	if _ids.size() > 1:
		return tr("SELECTION_GROUP_HINT")
	var entity: Entity = _world.get_entity(_ids[0])
	if entity == null:
		return ""
	var loco: Locomotion = entity.locomotion
	var lines: PackedStringArray = [
		tr("SELECTION_UNIT") % [tr(entity.def.name_key), entity.id],
		tr("SELECTION_STATE") % tr("UNIT_STATE_" + Entity.STATE_NAMES[entity.state].to_upper()),
		tr("SELECTION_CELL") % _cell_text(entity.get_cell()),
		tr("SELECTION_DESTINATION") % (_cell_text(loco.destination) if loco.is_active() else tr("CELL_INFO_NONE_SHORT")),
		tr("SELECTION_STATS") % [entity.def.max_hp, entity.def.max_hp, entity.def.speed],
	]
	return "\n".join(lines)


static func _cell_text(cell: Vector2i) -> String:
	return "(%d, %d)" % [cell.x, cell.y]
