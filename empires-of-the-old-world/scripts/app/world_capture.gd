class_name WorldCapture
extends Node
## Visual QA run inside the real game: `<game> -- --capture=<dir> [--map-...]`.
## Starts a match and saves screenshots of the isometric world (every zoom
## level, depth-sort showcase, the four map limits, debug overlays), then quits.
## Needs a rendering display (xvfb-run on Linux CI). See tools/capture_world.sh.

const LOG_CATEGORY: StringName = &"capture"
const CAPTURE_ARG: String = "--capture="
const SETTLE_FRAMES: int = 4
## Cell framed by the showcase shots (rock/boulder/outcrop rings of the test pattern).
const SHOWCASE_CELL: Vector2 = Vector2(11, 15)
const DEBUG_CELL: Vector2 = Vector2(14, 16)
const DEBUG_SELECTED: Vector2i = Vector2i(12, 14)

var _out_dir: String


func _init(out_dir: String) -> void:
	_out_dir = out_dir
	name = "WorldCapture"
	process_mode = Node.PROCESS_MODE_ALWAYS


static func requested_dir(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with(CAPTURE_ARG):
			return arg.trim_prefix(CAPTURE_ARG)
	return ""


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run()


func _run() -> void:
	await _settle()
	GameManager.start_new_match()
	await _settle()
	var session: GameSession = GameManager.get_session()
	var camera: WorldCamera = session.get_world_view().get_camera()
	var overlay: WorldDebugOverlay = session.get_world_view().get_debug_overlay()
	var map_size: Vector2i = session.world_map.get_size()
	var viewport_size: Vector2i = Vector2i(get_viewport().get_visible_rect().size)
	session.get_hud().world_debug_panel.set_collapsed(true)
	var tag: String = "%s_%dx%d" % [MapRequest.template_name(session.map_request.template), viewport_size.x, viewport_size.y]
	for zoom: int in CameraMath.ZOOM_LEVELS:
		camera.set_zoom_level(zoom)
		camera.set_map_size(map_size)
		await _shot("%s_center_z%d" % [tag, zoom])
	if session.map_request.template == MapRequest.Template.TEST_PATTERN:
		for zoom: int in [2, 4]:
			camera.set_zoom_level(zoom)
			camera.center_on(IsoMath.logic_to_iso(SHOWCASE_CELL))
			await _shot("%s_showcase_z%d" % [tag, zoom])
	camera.set_zoom_level(2)
	for corner: Vector2 in [Vector2.ZERO, Vector2(map_size.x, 0), Vector2(0, map_size.y), Vector2(map_size)]:
		camera.center_on(IsoMath.logic_to_iso(corner))
		await _shot("%s_limit_%d_%d" % [tag, int(corner.x), int(corner.y)])
	camera.center_on(IsoMath.logic_to_iso(DEBUG_CELL))
	for flag: WorldDebugOverlay.Flag in WorldDebugOverlay.FLAG_ACTIONS:
		overlay.set_flag(flag, true)
	session.get_cell_picker().select_cell(DEBUG_SELECTED)
	session.get_hud().world_debug_panel.set_collapsed(false)
	await _shot("%s_debug_all_z2" % tag)
	overlay.set_flag(WorldDebugOverlay.Flag.COORDS, false)
	overlay.set_flag(WorldDebugOverlay.Flag.OCCUPANCY, false)
	camera.set_zoom_level(1)
	camera.set_map_size(map_size)
	await _shot("%s_debug_passability_z1" % tag)
	Log.info(LOG_CATEGORY, "captures saved to %s" % _out_dir)
	GameManager.request_quit(0)


func _shot(file_name: String) -> void:
	await _settle()
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join(file_name + ".png")
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	if err != OK:
		Log.error(LOG_CATEGORY, "could not save %s (%s)" % [path, error_string(err)])
	else:
		Log.info(LOG_CATEGORY, "saved %s" % path)


func _settle() -> void:
	for _i: int in SETTLE_FRAMES:
		await get_tree().process_frame
