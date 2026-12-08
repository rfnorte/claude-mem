extends GutTest
## Drives the real main scene through saving and loading (F10): F5/F9 quick
## save and load, the save screen from the pause menu (name, overwrite
## confirmation, deletion), loading from the main menu, a damaged slot, saving
## refused during a pausing dialogue and the autosave clock.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")
const S := GameStateMachine.State
const DIR: String = "user://test_save_flow"

var _root: GameRoot
var _original_console: bool
var _original_saves: SaveService
var _original_request: MapRequest
var _original_randomize: bool
var _original_settings: SettingsData


func before_all() -> void:
	_original_console = Log.console_enabled
	Log.console_enabled = false
	_original_saves = GameManager.saves
	_original_request = GameManager.map_request
	_original_randomize = GameManager.randomize_map_seed
	_original_settings = Settings.data.duplicate_data()
	GameManager.map_request = MapRequest.new(MapRequest.Template.TEST_PATTERN, Vector2i(48, 48), 5).without_ai()
	GameManager.randomize_map_seed = false


func after_all() -> void:
	Log.console_enabled = _original_console
	GameManager.saves = _original_saves
	GameManager.map_request = _original_request
	GameManager.randomize_map_seed = _original_randomize
	Settings.data = _original_settings


func before_each() -> void:
	GameManager.saves = SaveService.new(DIR)
	_clear()
	GameManager.reset_to_boot()
	_root = MAIN_SCENE.instantiate() as GameRoot
	add_child_autofree(_root)


func after_each() -> void:
	GameManager.reset_to_boot()
	get_tree().paused = false
	_clear()


func test_quick_save_and_quick_load_bring_the_match_back() -> void:
	var session: GameSession = _start()
	session.simulation.step(100)
	session.get_world_view().get_camera().set_zoom_level(2)
	var model: SelectionModel = session.get_selection().model
	var villagers: PackedInt32Array = PackedInt32Array([session.setup.villagers[0].id, session.setup.villagers[1].id])
	model.set_ids(villagers)
	model.assign_group(3)
	session.elapsed_seconds = 42.0
	GameManager._unhandled_input(_key(KEY_F5))
	assert_true(GameManager.saves.slots.exists(SaveSlots.QUICK_SLOT), "F5 wrote the quick save")
	var saved_hash: String = session.simulation.world.state_hash()
	session.simulation.step(200)
	assert_ne(session.simulation.world.state_hash(), saved_hash)
	GameManager._unhandled_input(_key(KEY_F9))
	var loaded: GameSession = GameManager.get_session()
	assert_ne(loaded, session, "a new session")
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_eq(loaded.simulation.world.state_hash(), saved_hash, "the match as it was saved")
	assert_eq(loaded.get_world_view().get_camera().get_zoom_level(), 2, "camera zoom restored")
	assert_eq(loaded.get_selection().model.get_group(3), villagers, "control group restored")
	assert_almost_eq(loaded.elapsed_seconds, 42.0, 0.001, "clock restored")
	assert_string_contains(loaded.get_hud().get_message(), tr("SAVE_SLOT_QUICK"))


func test_pause_menu_saves_with_a_name_and_asks_before_overwriting() -> void:
	_start()
	assert_true(GameManager.pause_match())
	_root.get_pause_menu().save_button.pressed.emit()
	var menu: SaveLoadMenu = _root.get_save_menu()
	assert_true(menu.is_open())
	assert_eq(menu.mode, SaveLoadMenu.Mode.SAVE)
	assert_eq(menu.get_row_count(), SaveSlots.MANUAL_COUNT, "manual slots only")
	var slot: StringName = SaveSlots.manual_slot(2)
	assert_true(menu.select_slot(slot))
	menu.name_edit.text = "Antes da batalha"
	menu.press_action()
	assert_true(GameManager.saves.slots.exists(slot))
	var header: SaveHeader = SaveFile.read_header(GameManager.saves.slots.path_of(slot)).header
	assert_eq(header.title, "Antes da batalha")
	assert_eq(header.mode, SaveHeader.Mode.SKIRMISH)
	assert_eq(header.map_size, Vector2i(48, 48))
	var first_ms: int = header.saved_msec
	menu.press_action()
	assert_eq(SaveFile.read_header(GameManager.saves.slots.path_of(slot)).header.saved_msec, first_ms,
		"the first press on a filled slot only asks")
	assert_eq(menu.action_button.text, "SAVE_ACTION_CONFIRM")
	menu.name_edit.text = "Depois"
	menu.press_action()
	assert_eq(SaveFile.read_header(GameManager.saves.slots.path_of(slot)).header.title, "Depois", "confirmed overwrite")
	assert_eq(menu.status_label.modulate, UISkin.INK_LIGHT, "success is shown")


func test_main_menu_loads_a_saved_match_and_delete_asks_first() -> void:
	var session: GameSession = _start()
	session.simulation.step(60)
	assert_true(GameManager.save_game(SaveSlots.manual_slot(1), "Partida"))
	var saved_hash: String = session.simulation.world.state_hash()
	GameManager.pause_match()
	GameManager.return_to_main_menu()
	_root.get_main_menu().load_button.pressed.emit()
	var menu: SaveLoadMenu = _root.get_save_menu()
	assert_eq(menu.mode, SaveLoadMenu.Mode.LOAD)
	assert_eq(menu.selected_slot(), SaveSlots.manual_slot(1), "the only filled slot is selected")
	menu.press_delete()
	assert_true(GameManager.saves.slots.exists(SaveSlots.manual_slot(1)), "the first press only asks")
	menu.press_action()
	assert_false(menu.is_open(), "the screen closes when the match starts")
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_eq(GameManager.get_session().simulation.world.state_hash(), saved_hash)


func test_deleting_a_slot_needs_confirmation() -> void:
	_start()
	assert_true(GameManager.save_game(SaveSlots.manual_slot(4)))
	GameManager.pause_match()
	_root.get_pause_menu().load_button.pressed.emit()
	var menu: SaveLoadMenu = _root.get_save_menu()
	assert_true(menu.select_slot(SaveSlots.manual_slot(4)))
	menu.press_delete()
	assert_true(GameManager.saves.slots.exists(SaveSlots.manual_slot(4)))
	menu.press_delete()
	assert_false(GameManager.saves.slots.exists(SaveSlots.manual_slot(4)), "deleted after confirming")


func test_a_damaged_slot_is_reported_and_set_aside() -> void:
	var slot: StringName = SaveSlots.manual_slot(7)
	DirAccess.make_dir_recursive_absolute(DIR)
	var file: FileAccess = FileAccess.open(GameManager.saves.slots.path_of(slot), FileAccess.WRITE)
	file.store_string("not a save at all")
	file.close()
	_root.get_main_menu().load_button.pressed.emit()
	var menu: SaveLoadMenu = _root.get_save_menu()
	assert_true(menu.select_slot(slot))
	menu.press_action()
	assert_eq(GameManager.get_state(), S.MAIN_MENU, "a damaged file does not load")
	assert_true(FileAccess.file_exists(GameManager.saves.slots.path_of(slot) + ".bad"), "set aside as .bad")
	assert_false(menu.status_label.text.is_empty(), "the player is told")


func test_saving_is_refused_during_a_pausing_dialogue_and_without_a_match() -> void:
	assert_false(GameManager.quick_save(), "no match at the main menu")
	var session: GameSession = _start()
	session.simulation.paused = true  # what a pausing mission dialogue does
	assert_false(GameManager.quick_save())
	assert_false(GameManager.saves.slots.exists(SaveSlots.QUICK_SLOT))
	assert_eq(session.get_hud().get_message(), tr("SAVE_ERROR_DIALOGUE"))


func test_autosave_runs_on_the_game_clock_and_rotates() -> void:
	Settings.data.set_value("gameplay", "autosave_minutes", 2)
	var session: GameSession = _start()
	session.elapsed_seconds = 119.0
	GameManager._process(0.0)
	assert_false(GameManager.saves.slots.exists(SaveSlots.auto_slot(1)), "not before two minutes")
	session.elapsed_seconds = 120.0
	GameManager._process(0.0)
	assert_true(GameManager.saves.slots.exists(SaveSlots.auto_slot(1)))
	session.elapsed_seconds = 240.0
	GameManager._process(0.0)
	assert_true(GameManager.saves.slots.exists(SaveSlots.auto_slot(2)), "the next autosave goes to the next slot")
	Settings.data.set_value("gameplay", "autosave_minutes", 0)
	session.elapsed_seconds = 600.0
	GameManager._process(0.0)
	assert_false(GameManager.saves.slots.exists(SaveSlots.auto_slot(3)), "0 turns autosave off")


func _start() -> GameSession:
	_root.get_main_menu().new_game_button.pressed.emit()
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	return GameManager.get_session()


func _key(keycode: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for file_name: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file_name))
