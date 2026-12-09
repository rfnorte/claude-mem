class_name GameRoot
extends Node
## Main scene script: boot sequence and screen routing.
##
## Boot: logs the diagnostic report, registers the session container with the
## GameManager, wires UI screens to the GameManager/Settings API and enters the
## main menu. Afterwards it only reacts to EventBus notifications to show the
## screen that matches the current game state.
## `-- --smoke-test` attaches SmokeTest, which drives the whole flow and quits;
## `-- --capture=<dir>` attaches WorldCapture (screenshots for visual QA);
## `-- --qa-session=<minutes>` attaches QASession (long AI vs AI session, F11).

const LOG_CATEGORY: StringName = &"boot"
const SMOKE_TEST_ARG: String = "--smoke-test"

## The last match shown was a campaign mission (the menu then opens on the campaigns).
var _previous_was_mission: bool = false

@onready var _session_container: Node2D = %SessionContainer
@onready var _main_menu: MainMenu = %MainMenu
@onready var _game_over_screen: GameOverScreen = %GameOverScreen
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _options_menu: OptionsMenu = %OptionsMenu
@onready var _diagnostics: DiagnosticsOverlay = %DiagnosticsOverlay
@onready var _save_menu: SaveLoadMenu = %SaveLoadMenu


func _ready() -> void:
	Log.info(LOG_CATEGORY, "Empires of the Old World v%s starting" % str(ProjectSettings.get_setting("application/config/version")))
	for line: String in Diagnostics.format_report(Diagnostics.build_report()):
		Log.info(&"diagnostics", line)
	_wire_screens()
	EventBus.game_state_changed.connect(_on_game_state_changed)
	EventBus.settings_applied.connect(refresh_ui_scale)
	EventBus.match_started.connect(_on_match_started)
	EventBus.save_notice.connect(_on_save_notice)
	get_viewport().size_changed.connect(refresh_ui_scale)
	GameManager.register_session_container(_session_container)
	_diagnostics.visible = Settings.data.get_show_diagnostics()
	_options_menu.hide()
	refresh_ui_scale()
	_show_screen_for(GameManager.get_state())
	if not GameManager.boot_completed():
		Log.error(LOG_CATEGORY, "boot could not enter the main menu (state %s)" % GameManager.get_state_name())
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has(SMOKE_TEST_ARG):
		add_child(SmokeTest.new(self))
	elif QASession.requested_minutes(args) > 0.0:
		add_child(QASession.new(QASession.requested_minutes(args)))
	elif not WorldCapture.requested_dir(args).is_empty() and CampaignCapture.requested(args):
		add_child(CampaignCapture.new(WorldCapture.requested_dir(args), self))
	elif not WorldCapture.requested_dir(args).is_empty() and UICapture.requested(args):
		add_child(UICapture.new(WorldCapture.requested_dir(args), self))
	elif not WorldCapture.requested_dir(args).is_empty():
		add_child(WorldCapture.new(WorldCapture.requested_dir(args)))


func _exit_tree() -> void:
	GameManager.unregister_session_container(_session_container)


# --- Accessors (used by SmokeTest and integration tests) -----------------------------------

func get_main_menu() -> MainMenu:
	return _main_menu


func get_pause_menu() -> PauseMenu:
	return _pause_menu


func get_game_over_screen() -> GameOverScreen:
	return _game_over_screen


func get_options_menu() -> OptionsMenu:
	return _options_menu


func get_diagnostics_overlay() -> DiagnosticsOverlay:
	return _diagnostics


func get_save_menu() -> SaveLoadMenu:
	return _save_menu


## Opens the save/load screen on the current slots (F10).
func open_saves(mode: SaveLoadMenu.Mode) -> void:
	_save_menu.open(mode, _save_rows(mode))


## Pushes the effective UI scale to every UIRoot (menus, overlays, match HUD).
func refresh_ui_scale() -> void:
	var viewport_height: int = int(get_viewport().get_visible_rect().size.y)
	var ui_scale: float = DisplayMath.effective_ui_scale(Settings.data.get_ui_scale(), viewport_height)
	get_tree().call_group(UIRoot.GROUP, &"set_ui_scale", ui_scale)
	EventBus.ui_scale_changed.emit(ui_scale)


# --- Wiring -------------------------------------------------------------------------------

func _wire_screens() -> void:
	_main_menu.new_game_requested.connect(GameManager.start_new_match)
	_main_menu.set_civilizations(GameManager.map_request.player_civ, GameManager.map_request.enemy_civ)
	_main_menu.civilizations_changed.connect(func(player_civ: StringName, enemy_civ: StringName) -> void:
		GameManager.map_request.player_civ = player_civ
		GameManager.map_request.enemy_civ = enemy_civ)
	_main_menu.set_ai(GameManager.map_request.ai_difficulty)
	_main_menu.ai_changed.connect(func(level: StringName) -> void: GameManager.map_request.ai_difficulty = level)
	var request: MapRequest = GameManager.map_request
	_main_menu.set_map(request.template, request.size.x, -1 if GameManager.randomize_map_seed else request.rng_seed)
	_main_menu.map_changed.connect(_on_map_changed)
	_main_menu.continue_requested.connect(GameManager.continue_match)
	_main_menu.options_requested.connect(_open_options)
	_main_menu.credits_shown.connect(_fill_credits)
	_main_menu.quit_requested.connect(GameManager.request_quit)
	_main_menu.campaigns_requested.connect(open_campaigns)
	_main_menu.mission_requested.connect(GameManager.start_mission)
	_pause_menu.resume_requested.connect(GameManager.resume_match)
	_pause_menu.options_requested.connect(_open_options)
	_pause_menu.save_requested.connect(open_saves.bind(SaveLoadMenu.Mode.SAVE))
	_pause_menu.load_requested.connect(open_saves.bind(SaveLoadMenu.Mode.LOAD))
	_main_menu.load_requested.connect(open_saves.bind(SaveLoadMenu.Mode.LOAD))
	_save_menu.save_requested.connect(func(slot: StringName, title: String) -> void:
		if GameManager.save_game(slot, title):
			_save_menu.set_rows(_save_rows(_save_menu.mode)))
	_save_menu.load_requested.connect(func(slot: StringName) -> void:
		if not GameManager.load_game(slot):
			_save_menu.set_rows(_save_rows(_save_menu.mode)))
	_save_menu.delete_requested.connect(_on_delete_requested)
	_save_menu.closed.connect(_focus_current_screen)
	_pause_menu.main_menu_requested.connect(GameManager.return_to_main_menu)
	_pause_menu.surrender_requested.connect(GameManager.surrender)
	_game_over_screen.restart_requested.connect(GameManager.restart_match)
	_game_over_screen.main_menu_requested.connect(GameManager.return_to_main_menu)
	_game_over_screen.next_mission_requested.connect(GameManager.start_next_mission)
	_options_menu.applied.connect(_on_options_applied)
	_options_menu.closed.connect(_on_options_closed)


## Map chosen in the battle set-up; a negative seed rolls a new one per battle.
func _on_map_changed(template: int, map_size: int, map_seed: int) -> void:
	var request: MapRequest = GameManager.map_request
	request.template = template as MapRequest.Template
	request.size = Vector2i(map_size, map_size)
	GameManager.randomize_map_seed = map_seed < 0
	if map_seed >= 0:
		request.rng_seed = mini(map_seed, MapRequest.MAX_SEED)


## Fills the campaigns page with the current progress and shows it (F9).
func open_campaigns() -> void:
	refresh_campaigns()
	_main_menu.show_campaigns()


func refresh_campaigns() -> void:
	var service: CampaignService = GameManager.get_campaigns()
	_main_menu.set_campaigns(service.catalog.campaigns, service.statuses(), service.unlocked_codex(), service.catalog.codex.size())


func _open_options() -> void:
	_options_menu.open(Settings.data)


func _on_options_applied(new_settings: SettingsData) -> void:
	Settings.commit(new_settings)
	_diagnostics.visible = Settings.data.get_show_diagnostics()


func _on_options_closed() -> void:
	_focus_current_screen()


func _on_match_started(_is_new_match: bool) -> void:
	refresh_ui_scale()


func _save_rows(mode: SaveLoadMenu.Mode) -> Array[Dictionary]:
	return SaveListing.rows(GameManager.saves, mode == SaveLoadMenu.Mode.SAVE, GameManager.get_campaigns().catalog)


func _on_delete_requested(slot: StringName) -> void:
	var ok: bool = GameManager.saves.slots.delete(slot) == OK
	_save_menu.set_rows(_save_rows(_save_menu.mode))
	_save_menu.show_status(tr("SAVE_DELETED" if ok else "SAVE_ERROR_DELETE") % SaveService.slot_label(slot), ok)


## Results of saves and loads go to the open save/load screen (the match HUD shows them too).
func _on_save_notice(message: String, ok: bool) -> void:
	if _save_menu.is_open():
		_save_menu.show_status(message, ok)


func _on_game_state_changed(_previous: GameStateMachine.State, current: GameStateMachine.State) -> void:
	_options_menu.close()
	_save_menu.close()
	_show_screen_for(current)


func _show_screen_for(state: GameStateMachine.State) -> void:
	if state == GameStateMachine.State.IN_MATCH or state == GameStateMachine.State.GAME_OVER:
		var session: GameSession = GameManager.get_session()
		_previous_was_mission = session != null and session.mission_def != null
	_set_screen_visible(_main_menu, state == GameStateMachine.State.MAIN_MENU)
	_set_screen_visible(_pause_menu, state == GameStateMachine.State.PAUSED)
	_set_screen_visible(_game_over_screen, state == GameStateMachine.State.GAME_OVER)
	if state == GameStateMachine.State.MAIN_MENU:
		_main_menu.set_continue_available(GameManager.can_continue())
		if _previous_was_mission:  # back from a mission: to the campaign it belongs to
			open_campaigns()
		else:
			_main_menu.show_home()
	elif state == GameStateMachine.State.GAME_OVER:
		_game_over_screen.show_outcome(GameManager.get_last_outcome())
		var session: GameSession = GameManager.get_session()
		if session != null and session.simulation != null:
			_game_over_screen.show_report(session.simulation.world, GameSession.PLAYER)
		var result: MissionResult = GameManager.get_last_mission_result()
		if result != null and session != null and session.mission_def != null:
			var next: MissionDef = GameManager.get_campaigns().next_after(result.mission_id) if result.victory else null
			_game_over_screen.show_mission_result(result.to_dict(), session.mission_def, next != null)
	_focus_current_screen()


## Shows or hides a screen; one that appears fades in (F8).
func _set_screen_visible(screen: Control, shown: bool) -> void:
	if shown and not screen.visible:
		UIAnim.fade_in(screen)
	screen.visible = shown


func _focus_current_screen() -> void:
	if _main_menu.visible:
		_main_menu.focus_default_button()
	elif _pause_menu.visible:
		_pause_menu.focus_default_button()
	elif _game_over_screen.visible:
		_game_over_screen.focus_default_button()


## The engine's third-party notices, read once when the credits first open.
func _fill_credits() -> void:
	if not _main_menu.credits.is_filled():
		_main_menu.credits.set_notices(LicenseNotices.engine_license(), LicenseNotices.components(), LicenseNotices.license_texts())
