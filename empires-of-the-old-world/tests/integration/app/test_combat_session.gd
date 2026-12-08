extends GutTest
## Combat inside the real match scene (COMBAT.md §8–9): contextual attack and
## retreat, training and cancelling from the command panel, rally point by
## right click, unit information, team colours and the combat feedback (hit
## point bars, corpses, area impacts) driven by the simulation events.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")
const PLAYER: int = GameSession.PLAYER
const ENEMY: int = GameSession.ENEMY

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


## Ticks the simulation and hands its events to the view, as a frame would.
func _advance(ticks: int) -> void:
	_session().simulation.step(ticks)
	_session().flush_events()
	_session().get_world_view().refresh_units(1.0, ticks * SimClock.TICK_SECONDS)


func _select(units: Array[Entity]) -> SelectionController:
	var controller: SelectionController = _session().get_selection()
	var ids: PackedInt32Array = PackedInt32Array()
	for unit: Entity in units:
		ids.append(unit.id)
	controller.model.set_ids(ids)
	return controller


func _free_cell_east_of_town(offset: int) -> Vector2i:
	return _session().nearest_walkable(Vector2i(_session().setup.town_center.centre()) + Vector2i(offset, 0))


func test_right_click_on_an_enemy_attacks_and_shows_the_target() -> void:
	var own: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(6), 2, PLAYER)
	var enemies: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(16), 1, ENEMY)
	var controller: SelectionController = _select(own)
	await wait_process_frames(1)
	var target: Entity = enemies[0]
	assert_true(controller.order_move_at(_screen(target.get_cell())), "ordered")
	_advance(1)
	for unit: Entity in own:
		assert_eq(unit.combat.target_unit, target.id, "attacking the enemy")
		assert_true(unit.combat.ordered)
	assert_gte(_session().get_world_view().get_combat_overlay().bar_count(), 2, "bars of the selection")
	var details: String = _session().get_hud().selection_panel.get_details_text()
	assert_string_contains(details, SelectionPanel.group_text(_world(), CombatFixture.ids(own)), "group composition")
	assert_string_contains(details, tr("SELECTION_GROUP_HINT"))
	controller.model.set_ids(PackedInt32Array([own[0].id]))
	details = _session().get_hud().selection_panel.get_details_text()
	for line: String in SelectionPanel.combat_lines(_world(), own[0]):
		assert_string_contains(details, line)


func test_battle_feedback_bars_corpses_impacts_and_team_colours() -> void:
	var own: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(6), 8, PLAYER)
	var enemies: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(12), 8, ENEMY)
	var units: UnitLayer = _session().get_world_view().get_unit_layer()
	assert_eq(units.get_sprite(own[0].id).material, TeamColours.material_for(PLAYER))
	assert_eq(units.get_sprite(enemies[0].id).material, TeamColours.material_for(ENEMY))
	assert_ne(TeamColours.material_for(PLAYER), TeamColours.material_for(ENEMY))
	var overlay: CombatOverlay = _session().get_world_view().get_combat_overlay()
	var decals: GroundDecals = _session().get_world_view().get_decals()
	var saw_bars: bool = false
	var saw_corpse: bool = false
	var saw_impact: bool = false
	for step: int in 150:
		_advance(4)
		saw_bars = saw_bars or overlay.bar_count() > 0
		saw_corpse = saw_corpse or units.corpse_count() > 0
		saw_impact = saw_impact or decals.scar_count() > 0
		if saw_bars and saw_corpse and saw_impact:
			break
	assert_true(saw_bars, "hit units show their bars")
	assert_true(saw_corpse, "the dead leave a fading body")
	assert_true(saw_impact, "catapult stones mark their area")
	_advance(80)
	assert_eq(units.corpse_count(), 0, "bodies fade out")


func test_train_cancel_and_rally_from_the_interface() -> void:
	_session().add_debug_resources()
	var barracks: Building = CombatFixture.building(_session().simulation, CombatFixture.BARRACKS, PLAYER,
		_free_cell_east_of_town(8))
	var controller: SelectionController = _session().get_selection()
	controller.model.select_building(barracks.id)
	var panel: CommandPanel = _session().get_hud().command_panel
	assert_true(panel.visible)
	var train: Button = panel.get_train_button(CombatFixture.MILITIA)
	assert_not_null(train, "train button for each unit of the building")
	assert_not_null(panel.get_train_button(CombatFixture.SPEARMAN))
	train.pressed.emit()
	train.pressed.emit()
	_advance(1)
	assert_eq(barracks.queue.size(), 2)
	panel.refresh()
	assert_eq(panel.get_queue_buttons().size(), 2, "queue shown")
	panel.get_queue_buttons()[1].pressed.emit()
	_advance(1)
	assert_eq(barracks.queue.size(), 1, "second one cancelled")
	var rally: Vector2i = _free_cell_east_of_town(14)
	assert_true(controller.order_move_at(_screen(rally)), "right click sets the rally point")
	_advance(1)
	assert_eq(barracks.rally, rally)
	var before: int = _world().entity_count()
	_advance(Building.ticks_to_train(CombatFixture.unit_def(_session().simulation, CombatFixture.MILITIA)))
	assert_eq(_world().entity_count(), before + 1, "trained")


func test_retreat_button_sends_the_selection_home() -> void:
	var own: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(10), 2, PLAYER)
	_select(own)
	var panel: CommandPanel = _session().get_hud().command_panel
	assert_true(panel.get_button_texts().has(tr("COMMAND_RETREAT")))
	_session().get_selection().retreat_selected()
	_advance(1)
	for unit: Entity in own:
		assert_true(unit.combat.retreating, "falling back")


## F8 command grid: Move and Attack wait for a left click on the map.
func test_move_and_attack_orders_from_the_grid() -> void:
	var own: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(10), 2, PLAYER)
	var enemy: Array[Entity] = _session().spawn_army(_free_cell_east_of_town(16), 1, CombatFixture.ENEMY)
	var controller: SelectionController = _select(own)
	var panel: CommandPanel = _session().get_hud().command_panel
	panel.get_slot(CommandPanel.SLOT_MOVE).pressed.emit()
	assert_eq(controller.get_mode(), SelectionController.Mode.MOVE_TARGET)
	var target: Vector2i = _free_cell_east_of_town(12)
	assert_true(controller.target_at(_screen(target)))
	assert_eq(controller.get_mode(), SelectionController.Mode.NORMAL, "one click, one order")
	_advance(1)
	assert_eq(own[0].locomotion.destination, target, "moving there")
	panel.get_slot(CommandPanel.SLOT_ATTACK).pressed.emit()
	assert_eq(controller.get_mode(), SelectionController.Mode.ATTACK_TARGET)
	assert_false(controller.target_at(_screen(_free_cell_east_of_town(4))), "empty ground is no attack target")
	assert_eq(_session().get_hud().get_message(), tr("REJECT_invalid_target"))
	assert_true(controller.target_at(_screen(enemy[0].get_cell())))
	_advance(1)
	assert_eq(own[0].combat.target_unit, enemy[0].id, "attacking the enemy")
