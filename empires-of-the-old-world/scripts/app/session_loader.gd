class_name SessionLoader
extends RefCounted
## Starts a GameSession from something other than a generated map (F10, ADR-067):
## a campaign mission (MissionStart, F9) or a saved match (MatchSnapshot), and
## captures the running session as a MatchSnapshot. Kept apart from GameSession
## so the session stays a wiring node.

const LOG_CATEGORY: StringName = &"world"


## Builds the mission's map and sides and binds them; false when the map cannot be built.
static func begin_mission(session: GameSession) -> bool:
	var mission: MissionDef = session.mission_def
	var start: MissionStart = MissionStart.begin(mission, session.mission_difficulty, session.get_unit_defs())
	for problem: String in start.problems:
		Log.warning(LOG_CATEGORY, "mission %s: %s" % [mission.id, problem])
	if start.simulation == null:
		Log.error(LOG_CATEGORY, "mission %s has no map; a generated map is played instead" % mission.id)
		return false
	session.adopt_simulation(start.simulation, IsoMath.cell_to_iso(start.focus_cell))
	Log.info(LOG_CATEGORY, "mission %s (difficulty %d) on a %s map" % [mission.id, session.mission_difficulty,
		session.world_map.get_size()])
	return true


## Continues the saved match: simulation, camera, zoom, control groups and clock.
static func restore(session: GameSession, snapshot: MatchSnapshot) -> bool:
	if snapshot.simulation == null:
		return false
	session.adopt_simulation(snapshot.simulation, snapshot.camera_position)
	var camera: WorldCamera = session.get_world_view().get_camera()
	camera.set_zoom_level(snapshot.zoom)
	camera.center_on(snapshot.camera_position)
	var model: SelectionModel = session.get_selection().model
	model.set_groups(snapshot.groups)
	model.prune(snapshot.simulation.world, GameSession.PLAYER)
	session.elapsed_seconds = snapshot.elapsed_seconds
	var mission_id: String = String(snapshot.mission.id) if snapshot.mission != null else "-"
	Log.info(LOG_CATEGORY, "save loaded at tick %d (mission %s) on a %s map" % [
		snapshot.simulation.world.tick_count, mission_id, session.world_map.get_size()])
	return true


## The running match as it would be saved; null before the simulation exists.
static func capture(session: GameSession) -> MatchSnapshot:
	if session.simulation == null:
		return null
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.simulation = session.simulation
	snapshot.request = session.map_request.duplicate_request()
	snapshot.mission = session.mission_def if session.simulation.mission != null else null
	snapshot.difficulty = session.mission_difficulty
	var camera: WorldCamera = session.get_world_view().get_camera()
	snapshot.camera_position = camera.position
	snapshot.zoom = camera.get_zoom_level()
	snapshot.groups = session.get_selection().model.get_groups()
	snapshot.elapsed_seconds = session.elapsed_seconds
	return snapshot
