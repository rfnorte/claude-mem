class_name WorldCamera
extends Camera2D
## RTS camera: keyboard (arrows), screen-edge and middle-drag panning, integer
## zoom (wheel, +/-) around the cursor, map limits and pixel snapping.
## Settings (edge scroll, speed) are pushed by the application shell.

signal view_changed

var edge_scroll_enabled: bool = true
var pan_speed: float = 1.0

var _map_size: Vector2i = Vector2i(WorldMap.MIN_SIZE, WorldMap.MIN_SIZE)
var _zoom_index: int = 0
var _dragging: bool = false


func _ready() -> void:
	set_zoom_level(DisplayMath.default_world_zoom(int(get_viewport_rect().size.y)))


func _process(delta: float) -> void:
	var direction: Vector2 = Input.get_vector(&"camera_pan_left", &"camera_pan_right", &"camera_pan_up", &"camera_pan_down")
	if direction == Vector2.ZERO and _edge_scroll_active():
		direction = CameraMath.edge_direction(get_viewport().get_mouse_position(), get_viewport_rect().size)
	if direction != Vector2.ZERO:
		move_by(CameraMath.pan_offset(direction, pan_speed, get_zoom_level(), delta))


func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = button.pressed
		get_viewport().set_input_as_handled()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		move_by(-motion.relative / get_zoom_level())
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"camera_zoom_in"):
		_zoom_step(1, _cursor_offset(event))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"camera_zoom_out"):
		_zoom_step(-1, _cursor_offset(event))
		get_viewport().set_input_as_handled()


func set_map_size(map_size: Vector2i) -> void:
	_map_size = map_size
	_apply_position(IsoMath.logic_to_iso(Vector2(map_size) * 0.5), true)


func get_zoom_level() -> int:
	return CameraMath.ZOOM_LEVELS[_zoom_index]


func set_zoom_level(level: int) -> void:
	_zoom_index = CameraMath.zoom_index_for(level)
	zoom = Vector2.ONE * get_zoom_level()
	_apply_position(position, true)


func center_on(world_position: Vector2) -> void:
	_apply_position(world_position)


func move_by(world_offset: Vector2) -> void:
	_apply_position(position + world_offset)


## Visible area in world (iso) pixels.
func get_visible_world_rect() -> Rect2:
	var size: Vector2 = get_viewport_rect().size / get_zoom_level()
	return Rect2(position - size * 0.5, size)


func _zoom_step(steps: int, anchor_from_center: Vector2) -> void:
	var old_zoom: int = get_zoom_level()
	_zoom_index = CameraMath.step_zoom_index(_zoom_index, steps)
	var new_zoom: int = get_zoom_level()
	if new_zoom == old_zoom:
		return
	zoom = Vector2.ONE * new_zoom
	_apply_position(CameraMath.zoom_around(position, anchor_from_center, old_zoom, new_zoom), true)


func _cursor_offset(event: InputEvent) -> Vector2:
	var mouse: InputEventMouse = event as InputEventMouse
	if mouse == null:
		return Vector2.ZERO
	return mouse.position - get_viewport_rect().size * 0.5


func _apply_position(target: Vector2, force_signal: bool = false) -> void:
	var view_size: Vector2 = get_viewport_rect().size / get_zoom_level()
	var clamped: Vector2 = CameraMath.clamp_center(target, _map_size, view_size)
	var snapped: Vector2 = CameraMath.snap_to_pixel(clamped, get_zoom_level())
	if snapped == position and not force_signal:
		return
	position = snapped
	view_changed.emit()


func _edge_scroll_active() -> bool:
	if not edge_scroll_enabled or _dragging or DisplayServer.get_name() == "headless":
		return false
	var window: Window = get_window()
	return window.has_focus() and get_viewport_rect().has_point(get_viewport().get_mouse_position())
