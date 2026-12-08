extends GutTest
## Economy and construction inside the real match scene (ECONOMY.md §11):
## resource bar, command panel, placement mode (confirm, Shift, refuse, Esc,
## right click), building selection and cancel, gather targeting, contextual
## right click, building views by stage, refused-order messages.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")
const PLAYER: int = GameSession.PLAYER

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


func _world() -> World:
	return _session().simulation.world


func _screen(cell: Vector2i) -> Vector2:
	return _session().get_world_view().world_to_screen(IsoMath.cell_to_iso(cell))


func _select_villagers() -> SelectionController:
	var controller: SelectionController = _session().get_selection()
	var ids: PackedInt32Array = PackedInt32Array()
	for villager: Entity in _session().setup.villagers:
		ids.append(villager.id)
	controller.model.set_ids(ids)
	return controller


func _last_command_type() -> String:
	var history: Array[Dictionary] = _session().simulation.command_system.history
	if history.is_empty():
		return ""
	var data: Dictionary = history.back()["command"]
	return str(data["type"])


func _stage(object_id: int) -> int:
	var stage: int = _session().get_world_view().get_object_node(object_id).get_meta(&"stage")
	return stage


func test_resource_bar_shows_stock_and_population() -> void:
	var hud: MatchHud = _session().get_hud()
	var player: PlayerState = _world().get_player(PLAYER)
	assert_eq(hud.resource_bar.get_text(&"wood"), str(player.stock.amount(&"wood")))
	assert_eq(hud.resource_bar.get_text(&"population"), "3/5")
	player.stock.add(&"gold", 5)
	_session().update_stats()
	assert_eq(hud.resource_bar.get_text(&"gold"), str(player.stock.amount(&"gold")))


func test_command_panel_lists_buildings_with_affordability() -> void:
	var panel: CommandPanel = _session().get_hud().command_panel
	assert_false(panel.visible, "nothing selected")
	_select_villagers()
	assert_true(panel.visible)
	assert_eq(panel.get_button_texts(), PackedStringArray([tr("COMMAND_BUILD"), tr("COMMAND_GATHER"), tr("COMMAND_MOVE"),
		tr("COMMAND_RETREAT"), tr("COMMAND_ATTACK"), tr("COMMAND_STOP")]), "F8 grid: villager orders in their slots")
	assert_eq(panel.get_slot(CommandPanel.SLOT_STOP).hotkey, KEY_S)
	panel.toggle_build_list()
	# F6: the list follows the player's tree (its civilization's building, not the others').
	assert_eq(panel.get_button_texts().size(), CommandPanel.buildable_defs(_world(), 1).size() + 1, "the buildings + Back")
	assert_not_null(panel.get_build_button(&"building.hippodrome"), "the default civilization is Byzantine")
	assert_null(panel.get_build_button(&"building.longhall"), "another civilization's building")
	assert_true(panel.get_build_button(&"building.archery_range").disabled, "an Expansion building")
	assert_string_contains(panel.get_build_button(&"building.archery_range").tooltip_text, tr("REQUIRES_AGE") % tr("AGE_EXPANSION"))
	assert_false(panel.get_build_button(&"building.house").disabled)
	assert_true(panel.get_build_button(&"building.town_center").disabled, "275 wood + 100 stone is too much")


func test_place_a_house_from_the_command_panel() -> void:
	var controller: SelectionController = _select_villagers()
	var panel: CommandPanel = _session().get_hud().command_panel
	var wood: int = _world().get_player(PLAYER).stock.amount(&"wood")
	panel.toggle_build_list()
	panel.get_build_button(&"building.house").pressed.emit()
	assert_eq(controller.get_mode(), SelectionController.Mode.PLACING)
	var ghost: PlacementGhost = _session().get_world_view().get_placement_ghost()
	controller.update_placement_at(_screen(Vector2i(6, 30)))
	assert_true(ghost.is_active() and ghost.is_valid())
	assert_true(controller.confirm_placement_at(_screen(Vector2i(6, 30)), true), "Shift: keep placing")
	assert_eq(controller.get_mode(), SelectionController.Mode.PLACING)
	assert_true(controller.confirm_placement_at(_screen(Vector2i(9, 30))))
	assert_eq(controller.get_mode(), SelectionController.Mode.NORMAL)
	assert_false(ghost.is_active())
	_session().simulation.step(1)
	assert_not_null(_world().get_building(_world().map.get_obstacle_at(Vector2i(6, 30)).id))
	assert_not_null(_world().get_building(_world().map.get_obstacle_at(Vector2i(9, 30)).id))
	assert_eq(_world().get_player(PLAYER).stock.amount(&"wood"), wood - 60)


func test_refused_placement_shows_the_reason_and_keeps_the_mode() -> void:
	var controller: SelectionController = _select_villagers()
	assert_true(controller.begin_placement(&"building.house"))
	var town_centre: Building = _session().setup.town_center
	assert_false(controller.confirm_placement_at(_screen(town_centre.origin + Vector2i.ONE)))
	assert_eq(_session().get_hud().get_message(), tr("REJECT_blocked"))
	assert_eq(controller.get_mode(), SelectionController.Mode.PLACING)
	assert_false(_session().get_world_view().get_placement_ghost().is_valid())


func test_escape_and_right_click_cancel_placement_without_pausing() -> void:
	var controller: SelectionController = _select_villagers()
	controller.begin_placement(&"building.house")
	var escape: InputEventAction = InputEventAction.new()
	escape.action = &"pause_menu"
	escape.pressed = true
	Input.parse_input_event(escape)
	await wait_process_frames(2)
	assert_eq(controller.get_mode(), SelectionController.Mode.NORMAL, "Esc cancels")
	assert_eq(GameManager.get_state(), GameStateMachine.State.IN_MATCH, "Esc did not pause")
	controller.begin_placement(&"building.house")
	var right: InputEventMouseButton = InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = _screen(Vector2i(6, 30))
	Input.parse_input_event(right)
	await wait_process_frames(2)
	assert_eq(controller.get_mode(), SelectionController.Mode.NORMAL, "right click cancels")
	assert_true(_world().get_buildings().size() == 1, "nothing placed")


func test_select_a_foundation_and_cancel_it_from_the_panel() -> void:
	var house: Building = _world().add_building(_world().map.obstacle_defs.get_by_id(&"building.house") as BuildingDef,
		PLAYER, Vector2i(6, 30))
	_world().get_player(PLAYER).stock.add(&"wood", 0)
	var controller: SelectionController = _session().get_selection()
	controller.click_at(_screen(Vector2i(7, 31)))
	assert_eq(controller.model.get_building(), house.id, "click selects the building")
	assert_eq(_session().get_world_view().get_decals().get_selected_building(), house.id, "outlined")
	var hud: MatchHud = _session().get_hud()
	assert_string_contains(hud.selection_panel.get_details_text(), tr("BUILDING_STAGE_FOUNDATION"))
	var wood: int = _world().get_player(PLAYER).stock.amount(&"wood")
	var texts: PackedStringArray = hud.command_panel.get_button_texts()
	assert_eq(texts.size(), 1)
	hud.command_panel.cancel_building_requested.emit(house.id)
	_session().simulation.step(1)
	assert_null(_world().get_building(house.id))
	assert_eq(_world().get_player(PLAYER).stock.amount(&"wood"), wood + 30, "full refund before any work")


func test_gather_button_then_click_on_a_tree() -> void:
	var controller: SelectionController = _select_villagers()
	var tree: int = _world().map.place_obstacle(&"obstacle.tree", Vector2i(30, 30))
	_session().get_hud().command_panel.gather_requested.emit()
	assert_eq(controller.get_mode(), SelectionController.Mode.GATHER_TARGET)
	assert_false(controller.gather_at(_screen(Vector2i(2, 40))), "ground is not a source")
	assert_eq(_session().get_hud().get_message(), tr("REJECT_invalid_target"))
	assert_true(controller.gather_at(_screen(Vector2i(30, 30))))
	assert_eq(controller.get_mode(), SelectionController.Mode.NORMAL)
	_session().simulation.step(1)
	assert_eq(_last_command_type(), "gather")
	for villager: Entity in _session().setup.villagers:
		assert_eq(villager.work.target_id, tree)


func test_right_click_is_contextual() -> void:
	var controller: SelectionController = _select_villagers()
	_world().map.place_obstacle(&"obstacle.tree", Vector2i(30, 30))
	assert_true(controller.order_move_at(_screen(Vector2i(30, 30))))
	_session().simulation.step(1)
	assert_eq(_last_command_type(), "gather")
	_world().add_building(_world().map.obstacle_defs.get_by_id(&"building.house") as BuildingDef, PLAYER, Vector2i(6, 30))
	assert_true(controller.order_move_at(_screen(Vector2i(6, 30))))
	_session().simulation.step(1)
	assert_eq(_last_command_type(), "build")
	assert_true(controller.order_move_at(_screen(Vector2i(2, 40))))
	_session().simulation.step(1)
	assert_eq(_last_command_type(), "move")


func test_building_views_follow_the_construction_stage() -> void:
	var world: World = _world()
	var view: WorldView = _session().get_world_view()
	var house: Building = world.add_building(world.map.obstacle_defs.get_by_id(&"building.house") as BuildingDef, PLAYER, Vector2i(6, 30))
	var node: Node2D = view.get_object_node(house.id)
	assert_eq(node.get_parent(), view.get_entity_layer())
	assert_eq(_stage(house.id), Building.Stage.FOUNDATION)
	ConstructionSystem.advance(world, house, 1)
	assert_eq(_stage(house.id), Building.Stage.FOUNDATION, "no stage change yet")
	house.progress = 0.333
	ConstructionSystem.advance(world, house, 1)
	assert_eq(_stage(house.id), Building.Stage.FRAME)
	house.progress = 0.99999
	ConstructionSystem.advance(world, house, 1)
	assert_eq(_stage(house.id), Building.Stage.COMPLETE)
	var field: Building = world.add_building(world.map.obstacle_defs.get_by_id(&"building.farm") as BuildingDef, PLAYER, Vector2i(10, 36))
	assert_eq(view.get_object_node(field.id).get_parent(), view.get_ground_objects(), "fields lie under the units")
	world.remove_building(field.id)
	await wait_process_frames(1)
	assert_null(view.get_object_node(field.id))
	assert_eq(_stage(_session().setup.town_center.id), Building.Stage.COMPLETE)


func test_animals_use_their_own_atlas() -> void:
	var deer: Entity = _session().setup.animals[0]
	var sprite: Sprite2D = _session().get_world_view().get_unit_layer().get_sprite(deer.id)
	assert_eq(sprite.texture.resource_path, UnitVisuals.atlas_path(&"deer"))


func test_rejected_commands_are_shown_to_the_player() -> void:
	_session().simulation.submit(CancelBuildingCommand.new(PLAYER, _session().setup.town_center.id))
	_session().simulation.step(1)
	_session()._process(0.0)
	assert_eq(_session().get_hud().get_message(), tr("REJECT_already_complete"))
