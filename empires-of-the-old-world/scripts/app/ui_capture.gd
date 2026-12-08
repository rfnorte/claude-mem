class_name UICapture
extends Node
## F8 visual QA of the interface (`<game> -- --capture=<dir> --capture-ui`):
## shoots the main menu, the battle set-up, the match HUD, the pause menu, the
## options and the end screen with statistics (after some minutes of play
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
	await _shot("ui_%s_1_main_menu" % tag)
	_root.get_main_menu().show_setup()
	await _shot("ui_%s_2_battle_setup" % tag)
	_root.get_main_menu().new_game_requested.emit()
	await _settle()
	var session: GameSession = GameManager.get_session()
	await _shot("ui_%s_3_match" % tag)
	GameManager.pause_match()
	await _shot("ui_%s_4_pause" % tag)
	_root.get_pause_menu().options_requested.emit()
	await _shot("ui_%s_5_options" % tag)
	_root.get_options_menu().close()
	GameManager.resume_match()
	AICapture.advance_to(session, PLAY_SECONDS)
	await _shot("ui_%s_6_match_later" % tag)
	GameManager.end_match(MatchOutcome.Value.VICTORY)
	await _shot("ui_%s_7_game_over" % tag)
	GameManager.request_quit(0)


func _shot(file_name: String) -> void:
	await _settle()
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(file_name + ".png")
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		Log.error(&"capture", "could not save %s" % path)


func _settle() -> void:
	for _i: int in 6:
		await get_tree().process_frame
