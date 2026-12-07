class_name CellPicker
extends Node
## Translates mouse input over the world into hovered / selected map cells
## (left click selects, right click clears). Input not over the map is ignored
## so the UI and the camera keep their own handling. With units in the match
## the SelectionController owns the mouse buttons (`handle_buttons = false`)
## and calls select_at() for clicks on empty ground.

signal hovered_cell_changed(cell: Vector2i)
signal selected_cell_changed(cell: Vector2i)

const NO_CELL: Vector2i = CellHighlight.NO_CELL

## When false, only hover is handled here (buttons belong to the SelectionController).
var handle_buttons: bool = true
var _view: WorldView = null
var _hovered: Vector2i = NO_CELL
var _selected: Vector2i = NO_CELL


func setup(view: WorldView) -> void:
	_view = view
	_hovered = NO_CELL
	_selected = NO_CELL
	_view.get_highlight().set_hovered(NO_CELL)
	_view.get_highlight().set_selected(NO_CELL)
	if not _view.get_camera().view_changed.is_connected(_refresh_hover):
		_view.get_camera().view_changed.connect(_refresh_hover)


func get_hovered_cell() -> Vector2i:
	return _hovered


func get_selected_cell() -> Vector2i:
	return _selected


func _unhandled_input(event: InputEvent) -> void:
	if _view == null or _view.get_world_map() == null:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		hover_at(motion.position)
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed or not handle_buttons:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		select_at(button.position)
		get_viewport().set_input_as_handled()
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		select_cell(NO_CELL)
		get_viewport().set_input_as_handled()


## Hovers the cell under a screen position (NO_CELL outside the map).
func hover_at(screen_position: Vector2) -> void:
	var cell: Vector2i = _cell_or_none(screen_position)
	if cell == _hovered:
		return
	_hovered = cell
	_view.get_highlight().set_hovered(cell)
	hovered_cell_changed.emit(cell)


func select_at(screen_position: Vector2) -> void:
	select_cell(_cell_or_none(screen_position))


func select_cell(cell: Vector2i) -> void:
	if _view.get_world_map() != null and not _view.get_world_map().in_bounds(cell):
		cell = NO_CELL
	if cell == _selected:
		return
	_selected = cell
	_view.get_highlight().set_selected(cell)
	selected_cell_changed.emit(cell)


func _refresh_hover() -> void:
	if _view != null and _view.is_inside_tree():
		hover_at(_view.get_viewport().get_mouse_position())


func _cell_or_none(screen_position: Vector2) -> Vector2i:
	var cell: Vector2i = _view.screen_to_cell(screen_position)
	return cell if _view.get_world_map().in_bounds(cell) else NO_CELL
