class_name SelectionController
extends Node
## Player input over the world (TECHNICAL_ARCHITECTURE §8, ECONOMY.md §11):
## left click selects a unit (Shift toggles; double click selects every visible
## unit of the same type) or a building, left drag selects the units whose feet
## are in the box, right click gives the contextual order (attack, gather, hunt,
## build, deposit or move; Shift queues moves; with a production building
## selected it sets the rally point), S stops, R retreats, Ctrl+1..9 assigns a control
## group, 1..9 recalls it (twice quickly: centre the camera).
## Modes: PLACING (a building follows the cursor; left click confirms, Shift
## keeps placing, right click/Esc cancels), GATHER_TARGET (next left click
## picks what to gather) and MOVE_TARGET/ATTACK_TARGET (F8 command grid: next
## left click moves there or attacks what is there). Clicks on empty ground fall back to the CellPicker.
## Orders become Commands in the CommandQueue; the world is never changed here.

signal mode_changed(mode: Mode)
## Translation key of a refusal to show to the player (e.g. REJECT_blocked).
signal feedback(message_key: String)

enum Mode { NORMAL, PLACING, GATHER_TARGET, MOVE_TARGET, ATTACK_TARGET }

const DRAG_THRESHOLD: float = 6.0
const DOUBLE_TAP_MSEC: int = 400
const NO_CELL: Vector2i = CellHighlight.NO_CELL
## World-pixel offsets probed below the cursor to find a building (its sprite rises above the footprint).
const BUILDING_PICK_STEPS: Array[float] = [0.0, 16.0, 32.0, 48.0, 64.0]

var model: SelectionModel = SelectionModel.new()
var player: int = 1

var _view: WorldView = null
var _world: World = null
var _commands: CommandQueue = null
var _picker: CellPicker = null
var _press_position: Vector2 = Vector2.ZERO
var _pressing: bool = false
var _dragging: bool = false
var _last_group: int = 0
var _last_group_msec: int = -DOUBLE_TAP_MSEC
var _mode: Mode = Mode.NORMAL
var _placement: PlacementMode = PlacementMode.new()


func _ready() -> void:
	model.changed.connect(_on_selection_changed)


func setup(view: WorldView, world: World, commands: CommandQueue, picker: CellPicker) -> void:
	_view = view
	_world = world
	_commands = commands
	_picker = picker
	_picker.handle_buttons = false
	_pressing = false
	_dragging = false
	cancel_mode()
	model.prune(world, player)
	_on_selection_changed()


func _unhandled_input(event: InputEvent) -> void:
	if _world == null:
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		_handle_button(button)
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _mode == Mode.PLACING:
		update_placement_at(motion.position)
		return
	if motion != null and _pressing:
		_update_drag(motion.position)
		return
	if _mode != Mode.NORMAL and event.is_action_pressed(&"pause_menu"):
		cancel_mode()  # any Esc source (key or action); consumed so the match does not pause
		get_viewport().set_input_as_handled()
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo:
		_handle_key(key)


# --- Actions (also used by tests and the smoke test) ------------------------------------

## Selects the unit under the cursor; on empty ground, inspects the cell instead.
func click_at(screen_position: Vector2, additive: bool = false, same_type: bool = false) -> void:
	var unit_id: int = _own_unit_at(screen_position)
	if unit_id == 0:
		var building_id: int = building_at(screen_position)
		if building_id != 0 and not additive:
			model.select_building(building_id)
			_picker.select_cell(NO_CELL)
			return
		if not additive:
			model.clear()
		_picker.select_at(screen_position)
		return
	_picker.select_cell(NO_CELL)
	if same_type:
		model.set_ids(_visible_units_like(unit_id))
	elif additive:
		model.toggle(unit_id)
	else:
		model.set_ids(PackedInt32Array([unit_id]))


func box_select(screen_rect: Rect2, additive: bool = false) -> void:
	var world_rect: Rect2 = _to_world_rect(screen_rect)
	var ids: PackedInt32Array = _owned(_view.get_unit_layer().units_in_rect(world_rect))
	if additive:
		model.add_ids(ids)
	else:
		model.set_ids(ids)
	if not ids.is_empty():
		_picker.select_cell(NO_CELL)


## Contextual order for the selection at the cursor (OrderResolver); false when nothing was ordered.
func order_move_at(screen_position: Vector2, queued: bool = false) -> bool:
	var cell: Vector2i = _view.screen_to_cell(screen_position)
	var command: Command = OrderResolver.resolve(_world, player, model.get_ids(), cell, _unit_at(screen_position), queued)
	if command == null and model.is_empty():
		command = OrderResolver.rally_order(_world, player, model.get_building(), cell)
	if command == null:
		return false
	_commands.submit(command)
	_view.get_decals().add_order_marker(IsoMath.cell_to_iso(cell))
	return true


## Map object (building first) under the cursor: 0 when none.
func building_at(screen_position: Vector2) -> int:
	var world_point: Vector2 = _view.screen_to_world(screen_position)
	for step: float in BUILDING_PICK_STEPS:
		var obstacle: MapObstacle = _world.map.get_obstacle_at(IsoMath.iso_to_cell(world_point + Vector2(0.0, step)))
		if obstacle != null and _world.get_building(obstacle.id) != null:
			return obstacle.id
	return 0


func get_mode() -> Mode:
	return _mode


## Selected own units able to build (ascending id).
func selected_builders() -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in _world.owned_units(player, model.get_ids()):
		if entity.def.can_build:
			ids.append(entity.id)
	return ids


## Starts placing `building_id` with the selected builders; false when it cannot start.
func begin_placement(building_id: StringName) -> bool:
	cancel_mode()
	if selected_builders().is_empty() or not _placement.begin(_world, building_id):
		return false
	_set_mode(Mode.PLACING)
	update_placement_at(_view.get_viewport().get_mouse_position())
	return true


func update_placement_at(screen_position: Vector2) -> void:
	if _mode != Mode.PLACING:
		return
	var verdicts: Array[bool] = _placement.update(_world, player, _view.screen_to_cell(screen_position))
	_view.get_placement_ghost().show_building(_placement.def.id, _placement.origin, verdicts)


## Places the building at the cursor; `keep` stays in placement mode (Shift). False when refused.
func confirm_placement_at(screen_position: Vector2, keep: bool = false) -> bool:
	if _mode != Mode.PLACING:
		return false
	update_placement_at(screen_position)
	if not _placement.is_valid():
		feedback.emit("REJECT_" + String(_placement.reason))
		return false
	_commands.submit(_placement.command(player, selected_builders()))
	if not keep:
		cancel_mode()
	return true


func begin_gather_targeting() -> bool:
	cancel_mode()
	if model.is_empty():
		return false
	_set_mode(Mode.GATHER_TARGET)
	return true


## Gathers from (or hunts) what is under the cursor; false when it is not a source.
func gather_at(screen_position: Vector2) -> bool:
	var cell: Vector2i = _view.screen_to_cell(screen_position)
	var command: Command = OrderResolver.resolve(_world, player, model.get_ids(), cell, _unit_at(screen_position))
	if not command is GatherCommand:
		feedback.emit("REJECT_invalid_target")
		return false
	_commands.submit(command)
	_view.get_decals().add_order_marker(IsoMath.cell_to_iso(cell))
	cancel_mode()
	return true


## Command grid orders (F8): the next left click moves (or attacks) there.
func begin_order_targeting(attack: bool) -> bool:
	cancel_mode()
	if model.is_empty():
		return false
	_set_mode(Mode.ATTACK_TARGET if attack else Mode.MOVE_TARGET)
	return true


## Moves to, or attacks what is at, the cursor; false (with feedback) when the target does not fit.
func target_at(screen_position: Vector2) -> bool:
	var cell: Vector2i = _view.screen_to_cell(screen_position)
	var command: Command = null
	if _mode == Mode.MOVE_TARGET and _world.map.in_bounds(cell):
		command = MoveCommand.new(player, model.get_ids(), cell)
	elif _mode == Mode.ATTACK_TARGET:
		command = OrderResolver.resolve(_world, player, model.get_ids(), cell, _unit_at(screen_position))
		command = command if command is AttackCommand else null
	if command == null:
		feedback.emit("REJECT_invalid_target")
		return false
	_commands.submit(command)
	_view.get_decals().add_order_marker(IsoMath.cell_to_iso(cell))
	cancel_mode()
	return true


func cancel_mode() -> void:
	_placement.cancel()
	if _view != null:
		_view.get_placement_ghost().clear()
	_set_mode(Mode.NORMAL)


func stop_selected() -> void:
	if not model.is_empty():
		_commands.submit(StopCommand.new(player, model.get_ids()))


## Retreat order (COMBAT.md §5): back to the nearest own building, ignoring enemies.
func retreat_selected() -> void:
	if not model.is_empty():
		_commands.submit(RetreatCommand.new(player, model.get_ids()))


## Ctrl+N assigns; N recalls (a second N within DOUBLE_TAP_MSEC centres the camera).
func handle_group(group: int, assign: bool) -> void:
	if assign:
		model.assign_group(group)
		return
	var now: int = Time.get_ticks_msec()
	var double_tap: bool = group == _last_group and now - _last_group_msec <= DOUBLE_TAP_MSEC
	_last_group = group
	_last_group_msec = now
	if model.recall_group(group) and double_tap:
		_center_on_selection()


# --- Internals -------------------------------------------------------------------------

func _handle_button(button: InputEventMouseButton) -> void:
	if _mode != Mode.NORMAL and button.pressed:
		_handle_mode_button(button)
		get_viewport().set_input_as_handled()
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_pressing = true
			_dragging = false
			_press_position = button.position
			if button.double_click:
				_pressing = false
				click_at(button.position, false, true)
		elif _pressing:
			_pressing = false
			if _dragging:
				box_select(Rect2(_press_position, Vector2.ZERO).expand(button.position), button.shift_pressed)
				_view.get_decals().set_drag_rect(Rect2())
			else:
				click_at(button.position, button.shift_pressed)
		get_viewport().set_input_as_handled()
	elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		if not order_move_at(button.position, button.shift_pressed):
			_picker.select_cell(NO_CELL)
		get_viewport().set_input_as_handled()


func _handle_mode_button(button: InputEventMouseButton) -> void:
	if button.button_index == MOUSE_BUTTON_RIGHT:
		cancel_mode()
	elif button.button_index == MOUSE_BUTTON_LEFT and _mode == Mode.PLACING:
		confirm_placement_at(button.position, button.shift_pressed)
	elif button.button_index == MOUSE_BUTTON_LEFT and _mode == Mode.GATHER_TARGET:
		gather_at(button.position)
	elif button.button_index == MOUSE_BUTTON_LEFT:
		target_at(button.position)


func _update_drag(screen_position: Vector2) -> void:
	if not _dragging and screen_position.distance_to(_press_position) < DRAG_THRESHOLD:
		return
	_dragging = true
	_view.get_decals().set_drag_rect(_to_world_rect(Rect2(_press_position, Vector2.ZERO).expand(screen_position)))


func _handle_key(key: InputEventKey) -> void:
	if key.is_action_pressed(&"unit_stop"):
		stop_selected()
		get_viewport().set_input_as_handled()
		return
	if key.is_action_pressed(&"unit_retreat"):
		retreat_selected()
		get_viewport().set_input_as_handled()
		return
	for group: int in range(1, SelectionModel.GROUP_COUNT + 1):
		if key.is_action_pressed(StringName("control_group_%d" % group)):
			handle_group(group, key.ctrl_pressed or key.meta_pressed)
			get_viewport().set_input_as_handled()
			return


func _own_unit_at(screen_position: Vector2) -> int:
	var unit_id: int = _unit_at(screen_position)
	var entity: Entity = _world.get_entity(unit_id)
	return unit_id if entity != null and entity.owner == player else 0


func _unit_at(screen_position: Vector2) -> int:
	return _view.get_unit_layer().pick(_view.screen_to_world(screen_position))


func _visible_units_like(unit_id: int) -> PackedInt32Array:
	var def: UnitDef = _world.get_entity(unit_id).def
	var visible: Rect2 = _view.get_camera().get_visible_world_rect()
	var result: PackedInt32Array = PackedInt32Array([unit_id])
	for candidate: int in _owned(_view.get_unit_layer().units_in_rect(visible)):
		if candidate != unit_id and _world.get_entity(candidate).def == def:
			result.append(candidate)
	return result


func _owned(unit_ids: PackedInt32Array) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for unit_id: int in unit_ids:
		var entity: Entity = _world.get_entity(unit_id)
		if entity != null and entity.owner == player:
			result.append(unit_id)
	return result


func _to_world_rect(screen_rect: Rect2) -> Rect2:
	var a: Vector2 = _view.screen_to_world(screen_rect.position)
	var b: Vector2 = _view.screen_to_world(screen_rect.end)
	return Rect2(a, Vector2.ZERO).expand(b)


func _center_on_selection() -> void:
	var total: Vector2 = Vector2.ZERO
	var ids: PackedInt32Array = model.get_ids()
	for unit_id: int in ids:
		total += _view.get_unit_layer().get_feet(unit_id)
	_view.get_camera().center_on(total / ids.size())


func _set_mode(mode: Mode) -> void:
	if mode == _mode:
		return
	_mode = mode
	mode_changed.emit(mode)


func _on_selection_changed() -> void:
	if _view != null:
		_view.get_decals().set_selected(model.get_ids())
		_view.get_decals().set_selected_building(model.get_building())
	if _mode == Mode.PLACING and _world != null and selected_builders().is_empty():
		cancel_mode()
