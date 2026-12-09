class_name UICapture
extends Node
## F8 visual QA of the interface (`<game> -- --capture=<dir> --capture-ui`):
## shoots the main menu, the credits (F11), the battle set-up, the match HUD (villagers and their
## orders, the build page, the village hall training, one unit, feedback
## mid-animation, the technology
## tree, the debug tools), the pause menu, the save screen (F10), the options and the end screen with statistics (after some minutes of play
## against the AI), then quits. Run at several resolutions by
## tools/capture_world.sh to check layout and legibility (ADR-056).

const ARG: String = "--capture-ui"
const PLAY_SECONDS: float = 540.0

var _out_dir: String
var _root: GameRoot


func _init(out_dir: String, root: GameRoot) -> void:
	_out_dir = out_dir
	_root = root
	name = "UICapture"
	process_mode = Node.PROCESS_MODE_ALWAYS


static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run()


func _run() -> void:
	var tag: String = "%dx%d" % [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y)]
	await _shot("ui_%s_01_main_menu" % tag)
	_root.get_main_menu().show_credits()
	await _shot("ui_%s_01b_credits" % tag)
	_root.get_main_menu().show_setup()
	await _shot("ui_%s_02_battle_setup" % tag)
	_root.get_main_menu().new_game_requested.emit()
	await _settle()
	var session: GameSession = GameManager.get_session()
	await _shot("ui_%s_03_match" % tag)
	await _hud_shots(session, tag)
	GameManager.pause_match()
	await _shot("ui_%s_09_pause" % tag)
	await _save_screen_shot(tag)
	_root.get_pause_menu().options_requested.emit()
	await _shot("ui_%s_10_options" % tag)
	_root.get_options_menu().close()
	GameManager.resume_match()
	AICapture.advance_to(session, PLAY_SECONDS)
	session.flush_events()
	await _shot("ui_%s_11_match_later" % tag)
	GameManager.end_match(MatchOutcome.Value.VICTORY)
	await _shot("ui_%s_12_game_over" % tag)
	GameManager.request_quit(0)


## The HUD panels: villagers and their orders, the build page, the village hall
## training (queue and notification), the technology tree and the debug tools.
func _hud_shots(session: GameSession, tag: String) -> void:
	var hud: MatchHud = session.get_hud()
	var model: SelectionModel = session.get_selection().model
	model.set_ids(session.idle_villagers())
	await _shot("ui_%s_04_villagers" % tag)
	hud.command_panel.toggle_build_list()
	await _shot("ui_%s_05_build_page" % tag)
	var centre: Building = session.setup.town_center if session.setup != null else null
	if centre != null:
		model.select_building(centre.id)
		for _i: int in 2:
			session.simulation.submit(TrainUnitCommand.new(GameSession.PLAYER, centre.id, &"unit.villager"))
		session.simulation.step(SimClock.TICK_RATE * 8)
		session.flush_events()
		session.update_stats()
		hud.notify(tr("EVENT_TECH_RESEARCHED") % tr("TECH_WHEELBARROW"), &"wheelbarrow", UISkin.INK_GOLD)
		await _shot("ui_%s_06_town_centre" % tag)
	model.set_ids(PackedInt32Array([session.idle_villagers()[0]]) if not session.idle_villagers().is_empty() else PackedInt32Array())
	await _shot("ui_%s_07_one_villager" % tag)
	_feedback(session)
	await _shot("ui_%s_07b_feedback" % tag)
	hud.tech_tree_panel.toggle()
	await _shot("ui_%s_08_tech_tree" % tag)
	hud.tech_tree_panel.toggle()
	hud.set_debug_visible(true)
	await _shot("ui_%s_08b_debug_tools" % tag)
	hud.set_debug_visible(false)
	model.clear()


## The save screen (F10) with a named manual save and a quick save in the list.
func _save_screen_shot(tag: String) -> void:
	GameManager.save_game(SaveSlots.manual_slot(1), "QA %s" % tag)
	GameManager.quick_save()
	_root.open_saves(SaveLoadMenu.Mode.SAVE)
	_root.get_save_menu().select_slot(SaveSlots.manual_slot(1))
	await _shot("ui_%s_09b_save_screen" % tag)
	_root.get_save_menu().close()


## Feedback caught mid-animation: deliveries rising over the villagers, the
## new-age banner and a refused order.
func _feedback(session: GameSession) -> void:
	var world: World = session.simulation.world
	var feedback: WorldFeedback = WorldFeedback.new(GameSession.PLAYER)
	var resources: Array[String] = ["food", "wood", "gold"]
	var index: int = 0
	for unit_id: int in session.idle_villagers():
		feedback.present(session.get_world_view().get_floating_texts(), world, {"type": &"resources_deposited",
			"unit": unit_id, "player": GameSession.PLAYER, "resource": resources[index % resources.size()], "amount": 10})
		index += 1
	session.get_hud().banner.announce(tr("BANNER_NEW_AGE"), TechTexts.age_name(2), UIAtlas.icon(&"age"))
	session.get_hud().show_message(tr("REJECT_not_enough_resources"))


func _shot(file_name: String) -> void:
	await _settle()
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(file_name + ".png")
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		Log.error(&"capture", "could not save %s" % path)


## A few frames, then long enough for the opening fades (UIAnim) to finish.
func _settle() -> void:
	for _i: int in 6:
		await get_tree().process_frame
	await get_tree().create_timer(UIAnim.FADE_SECONDS + 0.1, true).timeout
