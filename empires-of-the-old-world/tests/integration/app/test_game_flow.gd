extends GutTest
## Drives the real main scene through its buttons: menu -> match -> pause ->
## suspend/continue -> game over -> restart -> quit, plus options apply.
## Pausing steps are kept synchronous so the paused tree never blocks the runner.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")
const S := GameStateMachine.State
const TEST_SETTINGS_PATH: String = "user://test_flow_settings.cfg"

var _root: GameRoot
var _quit_codes: Array[int] = []
var _original_settings: SettingsData
var _original_settings_path: String
var _original_console: bool
var _original_request: MapRequest
var _original_randomize: bool


func before_all() -> void:
	_original_settings = Settings.data.duplicate_data()
	_original_settings_path = Settings.get_storage_path()
	_original_console = Log.console_enabled
	Settings.set_storage_path(TEST_SETTINGS_PATH)
	Log.console_enabled = false  # rejected transitions are logged as warnings on purpose
	_original_request = GameManager.map_request
	_original_randomize = GameManager.randomize_map_seed
	GameManager.map_request = MapRequest.new(MapRequest.Template.TEST_PATTERN, Vector2i(48, 48), 5).without_ai()
	GameManager.randomize_map_seed = false


func after_all() -> void:
	Settings.set_storage_path(_original_settings_path)
	Settings.data = _original_settings
	Settings.apply_all()
	Log.console_enabled = _original_console
	GameManager.map_request = _original_request
	GameManager.randomize_map_seed = _original_randomize
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)


func before_each() -> void:
	GameManager.reset_to_boot()
	_quit_codes.clear()
	GameManager.quit_handler = func(code: int) -> void: _quit_codes.append(code)
	_root = MAIN_SCENE.instantiate() as GameRoot
	add_child_autofree(_root)


func after_each() -> void:
	GameManager.reset_to_boot()
	get_tree().paused = false


func test_boot_enters_main_menu() -> void:
	assert_eq(GameManager.get_state(), S.MAIN_MENU)
	assert_true(_root.get_main_menu().visible)
	assert_false(_root.get_pause_menu().visible)
	assert_true(_root.get_main_menu().continue_button.disabled, "nothing to continue at boot")


func test_credits_page_shows_engine_notices_and_returns_home() -> void:
	var menu: MainMenu = _root.get_main_menu()
	menu.credits_button.pressed.emit()
	assert_true(menu.is_credits_visible())
	assert_false(menu.is_setup_visible())
	assert_true(menu.credits.is_filled(), "the engine notices are filled when the page opens")
	assert_string_contains(menu.credits.component_text(), "Godot Engine")
	assert_string_contains(menu.credits.component_text(), "FreeType")
	menu.credits.back_button.pressed.emit()
	assert_false(menu.is_credits_visible())
	assert_eq(GameManager.get_state(), S.MAIN_MENU)


func test_new_game_starts_match_and_time_advances() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_false(_root.get_main_menu().visible)
	var session: GameSession = GameManager.get_session()
	assert_not_null(session)
	await wait_process_frames(3)
	assert_gt(session.elapsed_seconds, 0.0)


func test_pause_freezes_tree_and_resume_restores() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	assert_true(GameManager.pause_match())
	assert_true(get_tree().paused)
	assert_true(_root.get_pause_menu().visible)
	_root.get_pause_menu().resume_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_false(get_tree().paused)


func test_suspend_and_continue_keeps_same_session() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var session: GameSession = GameManager.get_session()
	GameManager.pause_match()
	_root.get_pause_menu().main_menu_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.MAIN_MENU)
	assert_false(get_tree().paused)
	assert_true(GameManager.can_continue())
	assert_false(_root.get_main_menu().continue_button.disabled)
	_root.get_main_menu().continue_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_same(GameManager.get_session(), session)
	assert_true(session.is_inside_tree())


func test_victory_then_restart_creates_new_session() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var first: GameSession = GameManager.get_session()
	first.get_hud().victory_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.GAME_OVER)
	assert_true(get_tree().paused)
	assert_eq(_root.get_game_over_screen().get_outcome(), MatchOutcome.Value.VICTORY)
	_root.get_game_over_screen().restart_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_false(get_tree().paused)
	assert_ne(GameManager.get_session(), first)


func test_surrender_then_main_menu_discards_match() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	GameManager.pause_match()
	_root.get_pause_menu().surrender_button.pressed.emit()
	assert_eq(GameManager.get_last_outcome(), MatchOutcome.Value.SURRENDER)
	_root.get_game_over_screen().main_menu_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.MAIN_MENU)
	assert_null(GameManager.get_session())
	assert_false(GameManager.can_continue())
	assert_true(_root.get_main_menu().continue_button.disabled)


func test_invalid_requests_are_rejected_without_side_effects() -> void:
	assert_false(GameManager.continue_match())
	assert_false(GameManager.pause_match())
	assert_false(GameManager.restart_match())
	assert_false(GameManager.end_match(MatchOutcome.Value.VICTORY))
	assert_eq(GameManager.get_state(), S.MAIN_MENU)
	assert_null(GameManager.get_session())


func test_pause_action_toggles_pause() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var press: InputEventAction = InputEventAction.new()
	press.action = &"pause_menu"
	press.pressed = true
	GameManager._unhandled_input(press)
	assert_eq(GameManager.get_state(), S.PAUSED)
	GameManager._unhandled_input(press)
	assert_eq(GameManager.get_state(), S.IN_MATCH)


func test_quit_button_requests_quit_and_saves_settings() -> void:
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	_root.get_main_menu().quit_button.pressed.emit()
	assert_eq(_quit_codes, [0] as Array[int])
	assert_eq(GameManager.get_state(), S.QUITTING)
	assert_true(FileAccess.file_exists(TEST_SETTINGS_PATH))


func test_options_apply_commits_and_persists() -> void:
	_root.get_main_menu().options_button.pressed.emit()
	var options: OptionsMenu = _root.get_options_menu()
	assert_true(options.visible)
	options.master_slider.value = 0.3
	options.diagnostics_check.button_pressed = true
	options.language_option.select(SettingsData.SUPPORTED_LOCALES.find("en"))
	options.apply_button.pressed.emit()
	assert_almost_eq(Settings.data.get_volume("master_volume"), 0.3, 0.001)
	assert_true(Settings.data.get_show_diagnostics())
	assert_true(_root.get_diagnostics_overlay().visible)
	assert_eq(TranslationServer.get_locale(), "en")
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(TEST_SETTINGS_PATH), OK)
	var saved_volume: float = config.get_value("audio", "master_volume", 0.0)
	assert_almost_eq(saved_volume, 0.3, 0.001)
	options.back_button.pressed.emit()
	assert_false(options.visible)
	Settings.data = _original_settings.duplicate_data()
	Settings.apply_all()


func test_options_back_discards_changes() -> void:
	var before: float = Settings.data.get_volume("music_volume")
	_root.get_main_menu().options_button.pressed.emit()
	_root.get_options_menu().music_slider.value = 0.05
	_root.get_options_menu().back_button.pressed.emit()
	assert_eq(Settings.data.get_volume("music_volume"), before)


## F11: frame limit, edge scrolling and camera speed are offered and reach the
## engine and the running match's camera when applied.
func test_frame_limit_and_camera_options_apply_to_the_match() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	GameManager.pause_match()
	_root.get_pause_menu().options_requested.emit()
	var options: OptionsMenu = _root.get_options_menu()
	assert_true(options.visible)
	options.max_fps_option.select(OptionsMenu.MAX_FPS_VALUES.find(60))
	options.edge_scroll_check.button_pressed = false
	options.pan_speed_option.select(OptionsMenu.PAN_SPEEDS.find(2.0))
	options.apply_button.pressed.emit()
	assert_eq(Engine.max_fps, 60)
	var camera: WorldCamera = GameManager.get_session().get_world_view().get_camera()
	assert_false(camera.edge_scroll_enabled)
	assert_almost_eq(camera.pan_speed, 2.0, 0.001)
	Settings.data = _original_settings.duplicate_data()
	Settings.apply_all()
	assert_eq(Engine.max_fps, _original_settings.get_max_fps(), "restored")


func test_ui_scale_reaches_every_ui_root() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var roots: Array[Node] = get_tree().get_nodes_in_group(UIRoot.GROUP)
	assert_gt(roots.size(), 3, "screens + overlays + match HUD")


func test_new_match_builds_the_world() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var session: GameSession = GameManager.get_session()
	assert_not_null(session.world_map)
	assert_eq(session.world_map.get_size(), Vector2i(48, 48))
	assert_eq(session.map_request.describe(), GameManager.map_request.describe())
	assert_eq(session.get_world_view().get_world_map(), session.world_map)
	assert_true(session.get_world_view().get_camera().is_current(), "world camera active")
	assert_string_contains(session.get_hud().world_debug_panel.build_request().describe(), "test_pattern 48x48")


func test_picking_updates_highlight_and_cell_info() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	await wait_process_frames(2)
	var session: GameSession = GameManager.get_session()
	var view: WorldView = session.get_world_view()
	var picker: CellPicker = session.get_cell_picker()
	var target: Vector2i = Vector2i(17, 14)  # inside the 3x3 outcrop of the test pattern
	view.get_camera().center_on(IsoMath.cell_to_iso(target))
	await wait_process_frames(1)
	watch_signals(picker)
	picker.select_at(view.world_to_screen(IsoMath.cell_to_iso(target)))
	assert_eq(picker.get_selected_cell(), target)
	assert_signal_emitted_with_parameters(picker, "selected_cell_changed", [target])
	var info: String = session.get_hud().cell_info_panel.get_details_text()
	assert_string_contains(info, "17, 14")
	assert_string_contains(info, tr("OBSTACLE_OUTCROP"))
	picker.select_at(Vector2(-100000, -100000))
	assert_eq(picker.get_selected_cell(), CellPicker.NO_CELL, "clicking outside the map clears the selection")


func test_debug_panel_drives_overlay_and_regeneration() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var session: GameSession = GameManager.get_session()
	var panel: WorldDebugPanel = session.get_hud().world_debug_panel
	var overlay: WorldDebugOverlay = session.get_world_view().get_debug_overlay()
	panel.flag_toggled.emit(WorldDebugOverlay.Flag.OCCUPANCY, true)
	assert_true(overlay.is_flag_enabled(WorldDebugOverlay.Flag.OCCUPANCY))
	overlay.set_flag(WorldDebugOverlay.Flag.GRID, true)
	assert_true(panel.is_flag_checked(WorldDebugOverlay.Flag.GRID), "panel mirrors F1")
	panel.regenerate_requested.emit(MapRequest.new(MapRequest.Template.FLAT, Vector2i(96, 64), 3).without_ai())
	assert_eq(session.world_map.get_size(), Vector2i(96, 64))
	assert_eq(session.get_world_view().get_terrain_layer().get_used_cells().size(), 96 * 64)
	var world: World = session.simulation.world
	assert_eq(session.get_world_view().get_entity_layer().get_child_count(), world.entity_count() + session.world_map.obstacle_count(),
			"flat map: the start (units, town centre, resources) in the entity layer")
	assert_eq(world.entity_count(), world.rules.start_villagers + MatchSetup.ANIMALS, "a new simulation per map")
	assert_eq(panel.build_request().size, Vector2i(96, 64), "non-preset size shown in the panel")


func test_restart_replays_the_same_map() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var map_hash: String = GameManager.get_session().world_map.state_hash()
	GameManager.end_match(MatchOutcome.Value.VICTORY)
	GameManager.restart_match()
	assert_eq(GameManager.get_session().world_map.state_hash(), map_hash)
	get_tree().paused = false
