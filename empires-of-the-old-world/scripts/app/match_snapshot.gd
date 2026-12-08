class_name MatchSnapshot
extends RefCounted
## A match as it is saved (F10, TECHNICAL_ARCHITECTURE §11, ADR-067): the
## simulation (world, queues, AIs, mission — MatchSimulation.to_dict) and the
## session around it (the match request, the mission and its difficulty, the
## camera, the control groups, the time played). Builds the SaveHeader shown in
## the slot list. Payload schema = SaveFile.SCHEMA_VERSION:
##   {"simulation": {...}, "session": {"request", "mission", "difficulty", "camera", "zoom", "groups", "elapsed"}}

const PLAYER: int = 1

var simulation: MatchSimulation = null
var request: MapRequest = MapRequest.new()
## Campaign mission being played (null in a free battle) and its difficulty (0 easy .. 2 hard).
var mission: MissionDef = null
var difficulty: int = 1
## Camera centre (world pixels) and zoom level.
var camera_position: Vector2 = Vector2.ZERO
var zoom: int = 1
## Control groups 1-9 of the player.
var groups: Dictionary[int, PackedInt32Array] = {}
## Seconds of play shown by the HUD clock.
var elapsed_seconds: float = 0.0


func to_payload() -> Dictionary:
	var group_data: Dictionary = {}
	var group_ids: Array[int] = groups.keys()
	group_ids.sort()
	for group: int in group_ids:
		group_data[str(group)] = Array(groups[group])
	return {
		"simulation": simulation.to_dict(),
		"session": {
			"request": request.to_dict(), "mission": String(mission.id) if mission != null else "",
			"difficulty": difficulty, "camera": [camera_position.x, camera_position.y], "zoom": zoom,
			"groups": group_data, "elapsed": elapsed_seconds,
		},
	}


## The slot-list summary of this match; `kind` and `title` describe the save itself.
func make_header(kind: SaveHeader.Kind, title: String = "") -> SaveHeader:
	var header: SaveHeader = SaveHeader.new()
	var world: World = simulation.world
	header.kind = kind
	header.title = title
	header.stamp_now()
	header.mode = SaveHeader.Mode.CAMPAIGN if mission != null else SaveHeader.Mode.SKIRMISH
	var player_ids: Array[int] = world.players.keys()
	player_ids.sort()
	for player_id: int in player_ids:
		var civ: StringName = world.players[player_id].civ
		if player_id == PLAYER:
			header.player_civ = civ
		else:
			header.other_civs.append(civ)
	header.map_size = world.map.get_size()
	if mission != null:
		header.mission_id = mission.id
		header.map_id = mission.map.id
		header.difficulty = StringName(MissionRunner.DIFFICULTIES[difficulty])
	else:
		header.map_id = StringName(MapRequest.template_name(request.template))
		header.map_seed = request.rng_seed
		header.difficulty = request.ai_difficulty
	header.tick = world.tick_count
	header.game_seconds = int(world.tick_count * SimClock.TICK_SECONDS)
	header.game_version = str(ProjectSettings.get_setting("application/config/version", ""))
	header.world_version = World.SAVE_VERSION
	return header


## Null when the payload is malformed, names an unknown mission or the simulation does not load.
static func from_payload(payload: Dictionary, missions: CampaignCatalog) -> MatchSnapshot:
	var session: Variant = payload.get("session")
	var sim_data: Variant = payload.get("simulation")
	if not session is Dictionary or not sim_data is Dictionary:
		return null
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	var info: Dictionary = session
	if not snapshot._read_session(info, missions):
		return null
	snapshot.simulation = MatchSimulation.from_dict(sim_data as Dictionary, DefCatalog.load_directory(WorldMap.TERRAIN_DIR),
		WorldMap.load_object_defs(), World.load_unit_defs(), snapshot.mission)
	if snapshot.simulation == null or (snapshot.mission != null) != (snapshot.simulation.mission != null):
		return null
	return snapshot


func _read_session(info: Dictionary, missions: CampaignCatalog) -> bool:
	var request_data: Variant = info.get("request", {})
	var camera: Variant = info.get("camera", [])
	var group_data: Variant = info.get("groups", {})
	if not request_data is Dictionary or not camera is Array or not group_data is Dictionary:
		return false
	request = MapRequest.from_dict(request_data as Dictionary)
	var mission_id: String = str(info.get("mission", ""))
	if not mission_id.is_empty():
		mission = missions.get_mission(StringName(mission_id)) if missions != null else null
		if mission == null:
			return false
	var level: int = info.get("difficulty", 1)
	difficulty = clampi(level, 0, MissionRunner.DIFFICULTIES.size() - 1)
	if (camera as Array).size() == 2:
		var x: float = (camera as Array)[0]
		var y: float = (camera as Array)[1]
		camera_position = Vector2(x, y)
	var zoom_level: int = info.get("zoom", 1)
	zoom = zoom_level
	for key: Variant in (group_data as Dictionary).keys():
		var members: Variant = (group_data as Dictionary)[key]
		if not str(key).is_valid_int() or not members is Array:
			return false
		var ids: PackedInt32Array = []
		for member: Variant in members as Array:
			var unit_id: int = member
			ids.append(unit_id)
		groups[str(key).to_int()] = ids
	var elapsed: float = info.get("elapsed", 0.0)
	elapsed_seconds = maxf(elapsed, 0.0)
	return true
