extends GutTest
## Drives the real main scene through a campaign mission (F9): menu ->
## campaigns -> campaign map -> briefing -> mission (objectives, intro
## dialogue pausing the simulation) -> mission result -> back to the
## campaigns, with the progress saved to a test profile.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")
const S := GameStateMachine.State
const MISSION: StringName = &"mission.byzantine.1"
const PROFILE_DIR: String = "user://test_campaign_flow"

var _root: GameRoot
var _original_console: bool
var _original_campaigns: CampaignService


func before_all() -> void:
	_original_console = Log.console_enabled
	Log.console_enabled = false
	_original_campaigns = GameManager.get_campaigns()


func after_all() -> void:
	Log.console_enabled = _original_console
	GameManager.set_campaigns(_original_campaigns)


func before_each() -> void:
	_clear_profile()
	GameManager.set_campaigns(CampaignService.new(ProfileStore.new(PROFILE_DIR), _original_campaigns.catalog))
	GameManager.reset_to_boot()
	_root = MAIN_SCENE.instantiate() as GameRoot
	add_child_autofree(_root)


func after_each() -> void:
	GameManager.reset_to_boot()
	get_tree().paused = false
	_clear_profile()


func test_menu_opens_the_campaigns_with_the_first_missions_available() -> void:
	var menu: MainMenu = _root.get_main_menu()
	menu.campaign_button.pressed.emit()
	assert_true(menu.is_campaigns_visible())
	var screen: CampaignScreen = menu.campaigns
	assert_eq(screen.get_page(), CampaignScreen.Page.LIST)
	assert_eq(screen.campaign_buttons.size(), 4)
	screen.campaign_buttons[0].pressed.emit()
	assert_eq(screen.get_page(), CampaignScreen.Page.CAMPAIGN)
	assert_eq(screen.map_view.markers.size(), 4, "one marker per chapter")
	assert_eq(screen.map_view.get_selected(), 0)
	assert_false(screen.mission_buttons[0].disabled, "the first mission is open")
	screen.mission_buttons[0].pressed.emit()
	assert_eq(screen.get_page(), CampaignScreen.Page.BRIEFING)
	assert_eq(screen.briefing.get_mission().id, MISSION)


func test_briefing_starts_the_mission_with_objectives_and_intro_dialogue() -> void:
	var session: GameSession = _start_from_briefing(2)
	assert_eq(GameManager.get_state(), S.IN_MATCH)
	assert_eq(session.mission_def.id, MISSION)
	assert_eq(session.mission_difficulty, 2)
	_step(session, 0.5)
	var overlay: MissionOverlay = session.get_hud().mission_overlay
	assert_true(overlay.visible)
	assert_true(overlay.dialogue.is_open(), "the intro plays")
	assert_true(session.simulation.paused, "a pausing dialogue stops the simulation")
	assert_has(overlay.objectives.get_texts(), tr("M_BYZ1_OBJ_HOLD"))
	assert_ne(overlay.objectives.get_timer_text(), "", "the relief countdown shows")
	overlay.dialogue.skip()
	assert_false(overlay.dialogue.is_open())
	assert_false(session.simulation.paused, "closing the dialogue resumes")


func test_victory_shows_the_result_saves_progress_and_returns_to_the_campaign() -> void:
	var session: GameSession = _start_from_briefing(1)
	_step(session, 0.5)
	session.simulation.mission.end(MissionState.Outcome.VICTORY, "MISSION_REASON_OBJECTIVES")
	session.flush_events()
	assert_eq(GameManager.get_state(), S.GAME_OVER)
	var screen: GameOverScreen = _root.get_game_over_screen()
	assert_true(screen.mission_result.visible)
	assert_true(screen.next_mission_button.visible, "winning chapter I opens chapter II (F10)")
	assert_eq(screen.get_subtitle_text(), tr("STATS_VERSUS").join(PackedStringArray([tr("M_BYZ1_P1"), tr("M_BYZ1_P2")])),
		"the sides as the mission names them")
	assert_eq(GameManager.get_last_mission_result().mission_id, MISSION)
	var saved: CampaignProgress = ProfileStore.new(PROFILE_DIR).load_progress()
	assert_true(saved.is_won(MISSION), "progress saved")
	assert_eq(GameManager.get_campaigns().unlocked_codex().size(), 2)
	assert_true(GameManager.return_to_main_menu())
	assert_true(_root.get_main_menu().is_campaigns_visible(), "back to the campaigns after a mission")


func test_retry_replays_the_same_mission() -> void:
	var session: GameSession = _start_from_briefing(0)
	_step(session, 0.5)
	session.simulation.mission.end(MissionState.Outcome.DEFEAT, "MISSION_REASON_ELIMINATED")
	session.flush_events()
	assert_eq(GameManager.get_state(), S.GAME_OVER)
	assert_false(GameManager.get_last_mission_result().victory)
	assert_true(GameManager.restart_match())
	var again: GameSession = GameManager.get_session()
	assert_eq(again.mission_def.id, MISSION)
	assert_eq(again.mission_difficulty, 0)


func _start_from_briefing(difficulty: int) -> GameSession:
	var menu: MainMenu = _root.get_main_menu()
	menu.campaign_button.pressed.emit()
	menu.campaigns.campaign_buttons[0].pressed.emit()
	menu.campaigns.mission_buttons[0].pressed.emit()
	var briefing: BriefingPanel = menu.campaigns.briefing
	briefing.difficulty_option.select(difficulty)
	briefing.difficulty_option.item_selected.emit(difficulty)
	briefing.start_button.pressed.emit()
	return GameManager.get_session()


## Runs the simulation for `seconds`, hands its events to the session and refreshes the HUD.
func _step(session: GameSession, seconds: float) -> void:
	session.simulation.step(roundi(seconds * SimClock.TICK_RATE))
	session.flush_events()
	session.get_mission_events().refresh()  # done by the HUD stats refresh, a few times a second


func _clear_profile() -> void:
	if not DirAccess.dir_exists_absolute(PROFILE_DIR):
		return
	for file_name: String in DirAccess.get_files_at(PROFILE_DIR):
		DirAccess.remove_absolute(PROFILE_DIR.path_join(file_name))
	DirAccess.remove_absolute(PROFILE_DIR)
