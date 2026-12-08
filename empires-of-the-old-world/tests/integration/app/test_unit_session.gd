extends GutTest
## Units inside the real match scene: the start (MatchSetup), views, selection
## (click, box, double click, Shift), right-click orders through the
## CommandQueue, control groups, stop, debug panel spawn (population cap) and
## navigation overlays, pause.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")

var _root: GameRoot
var _original_request: MapRequest
var _original_randomize: bool
var _original_console: bool


func before_all() -> void:
	_original_console = Log.console_enabled
	Log.console_enabled = false
	_original_request = GameManager.map_request
	_original_randomize = GameManager.randomize_map_seed
	GameManager.map_request = MapRequest.new(MapRequest.Template.FLAT, Vector2i(48, 48), 5).without_ai()
	GameManager.randomize_map_seed = false


func after_all() -> void:
	Log.console_enabled = _original_console
	GameManager.map_request = _original_request
	GameManager.randomize_map_seed = _original_randomize


func before_each() -> void:
	GameManager.reset_to_boot()
	GameManager.quit_handler = func(_code: int) -> void: pass
	_root = MAIN_SCENE.instantiate() as GameRoot
	add_child_autofree(_root)
	_root.get_main_menu().new_game_button.pressed.emit()
	await wait_process_frames(2)


func after_each() -> void:
	GameManager.reset_to_boot()
	get_tree().paused = false


func _session() -> GameSession:
	return GameManager.get_session()


## Screen position of a unit's body (a little above the feet).
func _unit_screen(unit_id: int) -> Vector2:
	var view: WorldView = _session().get_world_view()
	view.refresh_units(1.0, 0.0)
	return view.world_to_screen(view.get_unit_layer().get_feet(unit_id) + Vector2(0, -12))


## Units of the local player (the starting villagers come first).
func _own_count() -> int:
	return _session().simulation.world.owned_units(GameSession.PLAYER, _all_ids()).size()


func _all_ids() -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in _session().simulation.world.get_entities():
		ids.append(entity.id)
	return ids


func _first_ids(count: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in _session().simulation.world.get_entities().slice(0, count):
		ids.append(entity.id)
	return ids


func test_match_spawns_villagers_with_views() -> void:
	var session: GameSession = _session()
	var world: World = session.simulation.world
	assert_eq(_own_count(), world.rules.start_villagers, "starting villagers")
	assert_eq(world.entity_count(), world.rules.start_villagers + MatchSetup.ANIMALS, "plus the huntable animals")
	assert_eq(session.get_world_view().get_unit_layer().view_count(), world.entity_count())
	for entity: Entity in world.get_entities():
		var sprite: Sprite2D = session.get_world_view().get_unit_layer().get_sprite(entity.id)
		assert_eq(sprite.get_parent(), session.get_world_view().get_entity_layer(), "y-sorted with the map objects")
		assert_eq(sprite.position, IsoMath.logic_to_iso(entity.position))
	var ticks_before: int = world.tick_count
	await wait_until(func() -> bool: return world.tick_count > ticks_before, 2.0)  # real time: frames can be faster than a tick
	assert_gt(world.tick_count, ticks_before, "the session advances the fixed tick")


func test_click_and_shift_click_select_units() -> void:
	var controller: SelectionController = _session().get_selection()
	var ids: PackedInt32Array = _first_ids(2)
	controller.click_at(_unit_screen(ids[0]))
	assert_eq(controller.model.get_ids(), PackedInt32Array([ids[0]]))
	assert_true(_session().get_hud().selection_panel.visible)
	assert_string_contains(_session().get_hud().selection_panel.get_details_text(), "#%d" % ids[0])
	controller.click_at(_unit_screen(ids[1]), true)
	assert_eq(controller.model.count(), 2, "Shift adds")
	controller.click_at(_unit_screen(ids[1]), true)
	assert_eq(controller.model.get_ids(), PackedInt32Array([ids[0]]), "Shift on a selected unit removes it")
	var view: WorldView = _session().get_world_view()
	view.get_camera().center_on(view.get_unit_layer().get_feet(ids[0]))
	controller.click_at(_unit_screen(ids[0]), false, true)
	var visible: PackedInt32Array = view.get_unit_layer().units_in_rect(view.get_camera().get_visible_world_rect())
	var own_visible: int = _session().simulation.world.owned_units(GameSession.PLAYER, visible).size()
	assert_gt(own_visible, 1)
	assert_eq(controller.model.count(), own_visible, "double click: every visible own villager")


func test_click_on_empty_ground_inspects_the_cell() -> void:
	var controller: SelectionController = _session().get_selection()
	controller.click_at(_unit_screen(_first_ids(1)[0]))
	var view: WorldView = _session().get_world_view()
	var empty: Vector2 = view.world_to_screen(IsoMath.cell_to_iso(Vector2i(2, 2)))
	controller.click_at(empty)
	assert_true(controller.model.is_empty())
	assert_eq(_session().get_cell_picker().get_selected_cell(), Vector2i(2, 2))


func test_box_select_and_right_click_move_through_real_input() -> void:
	var session: GameSession = _session()
	var view: WorldView = session.get_world_view()
	view.refresh_units(1.0, 0.0)
	var rect: Rect2 = Rect2(view.world_to_screen(Vector2(-100000, -100000)), Vector2.ZERO).expand(view.world_to_screen(Vector2(100000, 100000)))
	_push_mouse(MOUSE_BUTTON_LEFT, true, rect.position)
	_push_motion(rect.end)
	_push_mouse(MOUSE_BUTTON_LEFT, false, rect.end)
	var controller: SelectionController = session.get_selection()
	assert_eq(controller.model.count(), _own_count(), "drag box selects every own unit inside")
	var selected: PackedInt32Array = controller.model.get_ids()
	var target: Vector2i = Vector2i(10, 10)
	_push_mouse(MOUSE_BUTTON_RIGHT, true, view.world_to_screen(IsoMath.cell_to_iso(target)))
	assert_eq(view.get_decals().marker_count(), 1, "order marker shown")
	session.simulation.step(1)
	var command_log: Array[Dictionary] = session.simulation.command_system.history
	var last: Dictionary = command_log[command_log.size() - 1]
	var data: Dictionary = last["command"]
	var command_type: String = data["type"]
	assert_eq(command_type, "move", "right click became a MoveCommand")
	session.simulation.step(600)
	for entity: Entity in session.simulation.world.owned_units(GameSession.PLAYER, selected):
		assert_lte((entity.get_cell() - target).length_squared(), 9, "unit %d arrived around the target" % entity.id)
		assert_eq(entity.state, Entity.State.IDLE)


func test_control_groups_and_stop() -> void:
	var controller: SelectionController = _session().get_selection()
	var ids: PackedInt32Array = _first_ids(3)
	controller.model.set_ids(ids)
	controller.handle_group(1, true)
	controller.model.clear()
	controller.handle_group(1, false)
	assert_eq(controller.model.get_ids(), ids, "group 1 recalled")
	assert_true(controller.order_move_at(_session().get_world_view().world_to_screen(IsoMath.cell_to_iso(Vector2i(40, 40)))))
	_session().simulation.step(10)
	controller.stop_selected()
	_session().simulation.step(30)
	for unit_id: int in ids:
		var entity: Entity = _session().simulation.world.get_entity(unit_id)
		assert_false(entity.locomotion.is_active(), "stopped")
		assert_lt(entity.get_cell().x, 30, "stopped long before the target")


func test_debug_panel_spawns_and_nav_overlays_toggle() -> void:
	var session: GameSession = _session()
	var panel: WorldDebugPanel = session.get_hud().world_debug_panel
	var start: int = session.simulation.world.entity_count()
	var room: int = session.simulation.world.get_player(GameSession.PLAYER).population_room()
	panel.spawn_spin.value = 25
	panel.spawn_button.pressed.emit()
	assert_eq(session.simulation.world.entity_count(), start + room, "debug spawning stops at the population cap")
	assert_eq(session.get_hud().get_message(), tr("REJECT_population_cap"))
	panel.ignore_population_check.button_pressed = true
	panel.spawn_button.pressed.emit()
	start += room + 25
	assert_eq(session.simulation.world.entity_count(), start, "the debug bypass ignores the cap")
	assert_eq(session.get_world_view().get_unit_layer().view_count(), start)
	var overlay: WorldDebugOverlay = session.get_world_view().get_debug_overlay()
	for flag: WorldDebugOverlay.Flag in [WorldDebugOverlay.Flag.PATHS, WorldDebugOverlay.Flag.RESERVATIONS, WorldDebugOverlay.Flag.REGIONS]:
		panel.flag_toggled.emit(flag, true)
		assert_true(overlay.is_flag_enabled(flag))
	await wait_process_frames(3)
	session.update_stats()
	assert_string_contains(panel.get_nav_stats(), "%d" % start)


func test_regenerate_rebinds_units_and_pause_freezes_the_simulation() -> void:
	var session: GameSession = _session()
	var old_world: World = session.simulation.world
	session.get_selection().model.set_ids(_first_ids(2))
	session.regenerate(MapRequest.new(MapRequest.Template.FLAT, Vector2i(32, 32), 9).without_ai())
	assert_ne(session.simulation.world, old_world)
	assert_eq(session.get_world_view().get_entity_layer().get_child_count(),
		session.simulation.world.entity_count() + session.world_map.obstacle_count(), "old views freed")
	GameManager.pause_match()
	var frozen_tick: int = session.simulation.world.tick_count
	await wait_process_frames(6)
	assert_eq(session.simulation.world.tick_count, frozen_tick)


func _push_mouse(button_index: MouseButton, pressed: bool, at: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button_index
	event.pressed = pressed
	event.position = at
	event.global_position = at
	get_viewport().push_input(event)


func _push_motion(at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	get_viewport().push_input(event)
