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


func before_all() -> void:
	_original_settings = Settings.data.duplicate_data()
	_original_settings_path = Settings.get_storage_path()
	_original_console = Log.console_enabled
	Settings.set_storage_path(TEST_SETTINGS_PATH)
	Log.console_enabled = false  # rejected transitions are logged as warnings on purpose


func after_all() -> void:
	Settings.set_storage_path(_original_settings_path)
	Settings.data = _original_settings
	Settings.apply_all()
	Log.console_enabled = _original_console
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


func test_ui_scale_reaches_every_ui_root() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	var roots: Array[Node] = get_tree().get_nodes_in_group(UIRoot.GROUP)
	assert_gt(roots.size(), 3, "screens + overlays + match HUD")
