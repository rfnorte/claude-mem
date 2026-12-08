class_name WorldCapture
extends Node
## Visual QA run inside the real game: `<game> -- --capture=<dir> [--map-...]`.
## Starts a match and saves screenshots of the isometric world (every zoom
## level, depth-sort showcase, the four map limits, debug overlays) and of the
## economy (start of the match, buildings in every construction stage with
## villagers walking among them, placement ghost valid/invalid, a selected
## foundation, villagers gathering with the HUD) and of the units (idle,
## selected and walking, a crowd with the navigation overlays), then quits.
## With `--capture-ai` only the match against the AI is shot (AICapture).
## Needs a rendering display (xvfb-run on Linux CI). See tools/capture_world.sh.

const LOG_CATEGORY: StringName = &"capture"
const CAPTURE_ARG: String = "--capture="
const SETTLE_FRAMES: int = 4
## Cell framed by the showcase shots (rock/boulder/outcrop rings of the test pattern).
const SHOWCASE_CELL: Vector2 = Vector2(11, 15)
const DEBUG_CELL: Vector2 = Vector2(14, 16)
const DEBUG_SELECTED: Vector2i = Vector2i(12, 14)
const MAP_FLAGS: Array[WorldDebugOverlay.Flag] = [
	WorldDebugOverlay.Flag.GRID, WorldDebugOverlay.Flag.COORDS,
	WorldDebugOverlay.Flag.OCCUPANCY, WorldDebugOverlay.Flag.OBSTACLES,
]
const CROWD_SIZE: int = 60
## Area of the buildings showcase (cells): two rows of buildings and a lane between them.
const SHOWCASE_AREA: Vector2i = Vector2i(18, 7)
const STAGE_PROGRESS: Array[float] = [0.0, 0.4, 0.8, 1.0]
const SHOWCASE_BUILDINGS: Array[StringName] = [&"building.mill", &"building.lumber_camp", &"building.mining_camp"]
const GATHER_TICKS: int = 900
const COMBAT_AREA: Vector2i = Vector2i(24, 16)
const ARMY_SIZE: int = 16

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
	if AICapture.requested(OS.get_cmdline_user_args()):
		await _capture_ai(session, tag)
		GameManager.request_quit(0)
		return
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
	for flag: WorldDebugOverlay.Flag in MAP_FLAGS:
		overlay.set_flag(flag, true)
	session.get_cell_picker().select_cell(DEBUG_SELECTED)
	session.get_hud().world_debug_panel.set_collapsed(false)
	await _shot("%s_debug_all_z2" % tag)
	overlay.set_flag(WorldDebugOverlay.Flag.COORDS, false)
	overlay.set_flag(WorldDebugOverlay.Flag.OCCUPANCY, false)
	camera.set_zoom_level(1)
	camera.set_map_size(map_size)
	await _shot("%s_debug_passability_z1" % tag)
	overlay.set_flag(WorldDebugOverlay.Flag.GRID, false)
	overlay.set_flag(WorldDebugOverlay.Flag.OBSTACLES, false)
	session.get_cell_picker().select_cell(CellHighlight.NO_CELL)
	await _capture_economy(session, tag)
	await _capture_combat(session, tag)
	await _capture_civilizations(session, tag)
	await _capture_units(session, tag)
	Log.info(LOG_CATEGORY, "captures saved to %s" % _out_dir)
	GameManager.request_quit(0)


func _capture_units(session: GameSession, tag: String) -> void:
	var view: WorldView = session.get_world_view()
	var camera: WorldCamera = view.get_camera()
	var sim: MatchSimulation = session.simulation
	var first: Entity = sim.world.get_entities()[0]
	var home: Vector2i = first.get_cell()
	session.get_hud().world_debug_panel.set_collapsed(true)
	camera.set_zoom_level(3)
	camera.center_on(IsoMath.logic_to_iso(first.position))
	await _shot("%s_units_idle_z3" % tag)
	var controller: SelectionController = session.get_selection()
	controller.box_select(Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size))
	controller.order_move_at(view.world_to_screen(IsoMath.cell_to_iso(home + Vector2i(6, 2))))
	sim.step(14)
	await _shot("%s_units_selected_walking_z3" % tag)
	session.spawn_villagers(home + Vector2i(-6, 6), CROWD_SIZE)
	controller.model.set_ids(_all_ids(sim.world))
	controller.order_move_at(view.world_to_screen(IsoMath.cell_to_iso(home + Vector2i(8, -4))))
	sim.step(60)
	camera.set_zoom_level(2)
	view.get_debug_overlay().set_flag(WorldDebugOverlay.Flag.PATHS, true)
	view.get_debug_overlay().set_flag(WorldDebugOverlay.Flag.RESERVATIONS, true)
	session.get_hud().world_debug_panel.set_collapsed(false)
	session.update_stats()
	await _shot("%s_units_crowd_paths_z2" % tag)
	view.get_debug_overlay().set_flag(WorldDebugOverlay.Flag.PATHS, false)
	view.get_debug_overlay().set_flag(WorldDebugOverlay.Flag.RESERVATIONS, false)
	view.get_debug_overlay().set_flag(WorldDebugOverlay.Flag.REGIONS, true)
	camera.set_zoom_level(1)
	await _shot("%s_regions_z1" % tag)


## F5: two mixed armies (and an enemy barracks) clash east of the town centre;
## the selected army shows its bars and target lines, missiles fly, the dead
## fall; then an own barracks with a queue and a rally point.
func _capture_combat(session: GameSession, tag: String) -> void:
	var town_centre: Building = session.setup.town_center if session.setup != null else null
	if town_centre == null:
		return
	var world: World = session.simulation.world
	var site: Vector2i = MatchSetup.find_site(world, COMBAT_AREA, town_centre.origin + Vector2i(-6, -22))
	if site == Locomotion.NO_CELL:
		Log.warning(LOG_CATEGORY, "no room for the battle")
		return
	var own: Array[Entity] = session.spawn_army(site + Vector2i(3, 6), ARMY_SIZE, GameSession.PLAYER)
	session.spawn_army(site + Vector2i(15, 6), ARMY_SIZE, GameSession.ENEMY)
	var barracks: Building = _place_complete(session, &"building.barracks", GameSession.ENEMY, site + Vector2i(20, 1))
	var controller: SelectionController = session.get_selection()
	var ids: PackedInt32Array = PackedInt32Array()
	for unit: Entity in own:
		ids.append(unit.id)
	controller.model.set_ids(ids)
	var view: WorldView = session.get_world_view()
	controller.order_move_at(view.world_to_screen(IsoMath.cell_to_iso(site + Vector2i(15, 6))))
	var camera: WorldCamera = view.get_camera()
	camera.set_zoom_level(3)
	camera.center_on(IsoMath.logic_to_iso(Vector2(site) + Vector2(10, 6)))
	session.simulation.step(70)
	await _shot("%s_combat_clash_z3" % tag)
	session.simulation.step(90)
	camera.set_zoom_level(2)
	await _shot("%s_combat_battle_z2" % tag)
	controller.model.clear()
	if barracks != null:
		controller.model.select_building(barracks.id)
	var own_barracks: Building = _place_complete(session, &"building.barracks", GameSession.PLAYER, site + Vector2i(2, 12))
	if own_barracks != null:
		session.add_debug_resources()
		for unit_id: StringName in [&"unit.militia", &"unit.militia", &"unit.militia"]:
			session.simulation.submit(TrainUnitCommand.new(GameSession.PLAYER, own_barracks.id, unit_id))
		session.simulation.submit(SetRallyPointCommand.new(GameSession.PLAYER, own_barracks.id, site + Vector2i(8, 13)))
		session.simulation.step(120)
		controller.model.select_building(own_barracks.id)
		camera.set_zoom_level(3)
		camera.center_on(IsoMath.logic_to_iso(own_barracks.centre() + Vector2(2, 0)))
		await _shot("%s_production_rally_z3" % tag)
	controller.model.clear()


## F7: the AI's base after 10 minutes and its attack on the idle player (AICapture).
func _capture_ai(session: GameSession, tag: String) -> void:
	if session.simulation.ais.is_empty() or session.setup == null:
		Log.warning(LOG_CATEGORY, "no AI opponent in this match: nothing to capture")
		return
	var camera: WorldCamera = session.get_world_view().get_camera()
	AICapture.advance_to(session, AICapture.BASE_SECONDS)
	camera.set_zoom_level(2)
	camera.center_on(IsoMath.logic_to_iso(AICapture.ai_centre(session)))
	await _shot("%s_ai_base_10min_z2" % tag)
	camera.set_zoom_level(1)
	await _shot("%s_ai_base_10min_z1" % tag)
	AICapture.advance_to(session, AICapture.ATTACK_SECONDS)
	camera.set_zoom_level(2)
	camera.center_on(IsoMath.logic_to_iso(session.setup.town_center.centre()))
	await _shot("%s_ai_attack_21min_z2" % tag)


## F6: the four architectures side by side, the tech tree panel, and the town
## centre researching the next age.
func _capture_civilizations(session: GameSession, tag: String) -> void:
	var town_centre: Building = session.setup.town_center if session.setup != null else null
	if town_centre == null:
		return
	var site: Vector2i = CivCapture.build_showcase(session, town_centre.origin + Vector2i(14, -4))
	if site == Locomotion.NO_CELL:
		Log.warning(LOG_CATEGORY, "no room for the civilizations showcase")
		return
	var camera: WorldCamera = session.get_world_view().get_camera()
	for zoom: int in [1, 2]:
		camera.set_zoom_level(zoom)
		camera.center_on(IsoMath.logic_to_iso(CivCapture.centre_of(site)))
		await _shot("%s_civ_architectures_z%d" % [tag, zoom])
	var hud: PlaceholderMatchHud = session.get_hud()
	hud.tech_tree_panel.toggle()
	await _shot("%s_tech_tree_z2" % tag)
	hud.tech_tree_panel.toggle()
	session.add_debug_resources()
	session.simulation.submit(ResearchCommand.new(GameSession.PLAYER, town_centre.id, &"age.expansion"))
	session.simulation.step(60)
	session.get_selection().model.select_building(town_centre.id)
	camera.set_zoom_level(3)
	camera.center_on(IsoMath.logic_to_iso(town_centre.centre()))
	await _shot("%s_research_panel_z3" % tag)
	session.get_selection().model.clear()


static func _place_complete(session: GameSession, building_id: StringName, player: int, origin: Vector2i) -> Building:
	var world: World = session.simulation.world
	if world.get_player(player) == null:
		session.simulation.add_player(player)
	return world.add_building(_building_def(world, building_id), player, origin, true)


func _capture_economy(session: GameSession, tag: String) -> void:
	var camera: WorldCamera = session.get_world_view().get_camera()
	var town_centre: Building = session.setup.town_center if session.setup != null else null
	if town_centre == null:
		return
	session.get_hud().world_debug_panel.set_collapsed(true)
	camera.set_zoom_level(3)
	camera.center_on(IsoMath.logic_to_iso(town_centre.centre()))
	session.update_stats()
	await _shot("%s_economy_start_z3" % tag)
	var world: World = session.simulation.world
	var row: Vector2i = MatchSetup.find_site(world, SHOWCASE_AREA, town_centre.origin + Vector2i(2, 14))
	if row == Locomotion.NO_CELL:
		Log.warning(LOG_CATEGORY, "no room for the buildings showcase")
		return
	var houses: Array[Building] = _build_showcase(session, row)
	camera.set_zoom_level(2)
	camera.center_on(IsoMath.logic_to_iso(Vector2(row) + Vector2(6, 2.5)))
	await _shot("%s_buildings_stages_z2" % tag)
	await _capture_orders(session, tag, row, houses[0])


## One house per construction stage, then the other buildings and a field; villagers
## walk along the lane between the two rows (in front of one, behind the other).
func _build_showcase(session: GameSession, row: Vector2i) -> Array[Building]:
	var world: World = session.simulation.world
	var houses: Array[Building] = []
	for stage: int in STAGE_PROGRESS.size():
		var house: Building = world.add_building(_building_def(world, &"building.house"), GameSession.PLAYER,
			row + Vector2i(stage * 3, 0), stage == STAGE_PROGRESS.size() - 1)
		house.progress = STAGE_PROGRESS[stage]
		world.notify_building_changed(house)
		houses.append(house)
	for i: int in SHOWCASE_BUILDINGS.size():
		world.add_building(_building_def(world, SHOWCASE_BUILDINGS[i]), GameSession.PLAYER, row + Vector2i(i * 3, 4), true)
	world.add_building(_building_def(world, &"building.farm"), GameSession.PLAYER, row + Vector2i(10, 4), true)
	PopulationSystem.recount(world)
	var walkers: Array[Entity] = session.spawn_villagers(row + Vector2i(0, 3), 6)
	var ids: PackedInt32Array = PackedInt32Array()
	for walker: Entity in walkers:
		ids.append(walker.id)
	session.simulation.submit(MoveCommand.new(GameSession.PLAYER, ids, row + Vector2i(SHOWCASE_AREA.x - 2, 3)))
	session.simulation.step(40)
	return houses


## Placement ghost (valid, then on a house: invalid), a selected foundation, and the
## starting villagers gathering from the nearest tree with the HUD up.
func _capture_orders(session: GameSession, tag: String, row: Vector2i, foundation: Building) -> void:
	var view: WorldView = session.get_world_view()
	var controller: SelectionController = session.get_selection()
	var ids: PackedInt32Array = PackedInt32Array()
	for villager: Entity in session.setup.villagers:
		ids.append(villager.id)
	controller.model.set_ids(ids)
	controller.begin_placement(&"building.house")
	controller.update_placement_at(view.world_to_screen(IsoMath.cell_to_iso(row + Vector2i(15, 1))))
	await _shot("%s_placement_valid_z2" % tag)
	controller.update_placement_at(view.world_to_screen(IsoMath.cell_to_iso(row + Vector2i(4, 1))))
	await _shot("%s_placement_invalid_z2" % tag)
	controller.cancel_mode()
	controller.model.select_building(foundation.id)
	await _shot("%s_foundation_selected_z2" % tag)
	var tree: MapObstacle = _nearest_tree(session.simulation.world, session.setup.town_center.origin)
	if tree == null:
		return
	controller.model.set_ids(ids)
	controller.order_move_at(view.world_to_screen(IsoMath.cell_to_iso(tree.origin)))
	session.simulation.step(GATHER_TICKS)
	session.update_stats()
	view.get_camera().set_zoom_level(2)
	view.get_camera().center_on(IsoMath.logic_to_iso(Vector2(tree.origin)))
	await _shot("%s_gathering_hud_z2" % tag)
	controller.model.clear()


static func _building_def(world: World, building_id: StringName) -> BuildingDef:
	return world.map.obstacle_defs.get_by_id(building_id) as BuildingDef


static func _nearest_tree(world: World, near: Vector2i) -> MapObstacle:
	var best: MapObstacle = null
	for obstacle: MapObstacle in world.map.get_obstacles():
		if obstacle.def.resource_type == &"wood" and (best == null
				or Vector2(obstacle.origin).distance_squared_to(near) < Vector2(best.origin).distance_squared_to(near)):
			best = obstacle
	return best


static func _all_ids(world: World) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in world.get_entities():
		ids.append(entity.id)
	return ids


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
