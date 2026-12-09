class_name CampaignCapture
extends Node
## F9 visual QA of the campaigns (`<game> -- --capture=<dir> --capture-campaign`):
## shoots the campaign list, a campaign map, a briefing and the Codex; then, for
## every playable mission, the intro dialogue, a history card and the mission
## under way (objectives, timer); and one mission result. Progress goes to a
## throw-away profile. Run at several resolutions by tools/capture_world.sh.

const ARG: String = "--capture-campaign"
const PROFILE_DIR: String = "user://capture_profile"
## Seconds of play before the "under way" shot of each mission.
const PLAY_SECONDS: float = 50.0

var _out_dir: String
var _root: GameRoot


func _init(out_dir: String, root: GameRoot) -> void:
	_out_dir = out_dir
	_root = root
	name = "CampaignCapture"
	process_mode = Node.PROCESS_MODE_ALWAYS


static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run()


func _run() -> void:
	var tag: String = "%dx%d" % [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)]
	var service: CampaignService = CampaignService.new(ProfileStore.new(PROFILE_DIR))
	GameManager.set_campaigns(service)
	var screen: CampaignScreen = _root.get_main_menu().campaigns
	_root.open_campaigns()
	await _shot("campaign_%s_01_list" % tag)
	screen.open_campaign(&"campaign.byzantine")
	await _shot("campaign_%s_02_map" % tag)
	screen.open_briefing(service.catalog.get_mission(&"mission.byzantine.1"))
	await _shot("campaign_%s_03_briefing" % tag)
	var everything: Array[CodexEntryDef] = []
	for entry_id: StringName in service.catalog.codex.ids():
		everything.append(service.catalog.codex.get_by_id(entry_id) as CodexEntryDef)
	screen.set_campaigns(service.catalog.campaigns, service.statuses(), everything, everything.size())
	screen.open_codex()
	await _shot("campaign_%s_04_codex" % tag)
	var index: int = 4
	for campaign: CampaignDef in service.catalog.campaigns:
		var short: String = String(campaign.civ).trim_prefix("civ.")
		for number: int in campaign.get_missions().size():
			index += 1
			await _mission_shots(campaign.get_missions()[number], "campaign_%s_%02d_%s_%d" % [tag, index, short, number + 1])
	var session: GameSession = GameManager.get_session()
	session.simulation.mission.end(MissionState.Outcome.VICTORY, "MISSION_REASON_OBJECTIVES")
	session.flush_events()
	await _shot("campaign_%s_%02d_result" % [tag, index + 1])
	for file_name: String in DirAccess.get_files_at(PROFILE_DIR):
		DirAccess.remove_absolute(PROFILE_DIR.path_join(file_name))
	GameManager.request_quit(0)


## The intro dialogue, a history card, then the mission after PLAY_SECONDS.
func _mission_shots(mission: MissionDef, prefix: String) -> void:
	if GameManager.get_state() == GameStateMachine.State.IN_MATCH:
		GameManager.pause_match()
		GameManager.return_to_main_menu()
	GameManager.start_mission(mission.id, 1)
	var session: GameSession = GameManager.get_session()
	session.simulation.step(10)
	session.flush_events()
	session.get_mission_events().refresh()
	await _shot("%s_a_dialogue" % prefix)
	var overlay: MissionOverlay = session.get_hud().mission_overlay
	while overlay.dialogue.is_open():
		overlay.dialogue.skip()
	overlay.show_history(mission.history[mission.history.size() - 1].id)
	await _shot("%s_b_history" % prefix)
	overlay.history.close()
	AICapture.advance_to(session, PLAY_SECONDS)
	while overlay.dialogue.is_open():
		overlay.dialogue.skip()
	session.get_mission_events().refresh()
	await _shot("%s_c_under_way" % prefix)


func _shot(file_name: String) -> void:
	for _i: int in 6:
		await get_tree().process_frame
	await get_tree().create_timer(UIAnim.FADE_SECONDS + 0.1, true).timeout
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(file_name + ".png")
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		Log.error(&"capture", "could not save %s" % path)
