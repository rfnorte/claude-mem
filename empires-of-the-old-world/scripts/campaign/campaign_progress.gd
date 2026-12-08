class_name CampaignProgress
extends RefCounted
## The player's campaign profile (CAMPAIGN.md §5; user://profiles/<id>/profile.json,
## written by the app): per mission whether it was won, the best difficulty,
## best time and most secondary objectives, the attempts; the Codex entries
## unlocked. Unlocks: the first mission of every campaign is open; a mission
## opens when the one before it in its campaign has been won. No unlock gives
## an advantage in free battles (equity). Versioned format (PROFILE_VERSION).

enum Status { LOCKED, AVAILABLE, COMPLETED }

const PROFILE_VERSION: int = 1

## mission id -> {won: bool, best_difficulty: int, best_seconds: int, secondary: int, attempts: int}
var missions: Dictionary[StringName, Dictionary] = {}
var codex: Array[StringName] = []


func record(result: MissionResult) -> void:
	var entry: Dictionary = missions.get(result.mission_id, {"won": false, "best_difficulty": -1, "best_seconds": -1,
		"secondary": 0, "attempts": 0})
	var attempts: int = entry["attempts"]
	entry["attempts"] = attempts + 1
	if result.victory:
		var best_difficulty: int = entry["best_difficulty"]
		var best: int = entry["best_seconds"]
		var secondary: int = entry["secondary"]
		entry["won"] = true
		entry["best_difficulty"] = maxi(best_difficulty, result.difficulty)
		entry["best_seconds"] = result.seconds if best < 0 else mini(best, result.seconds)
		entry["secondary"] = maxi(secondary, result.secondary_done())
	missions[result.mission_id] = entry
	for entry_id: StringName in result.codex:
		if not codex.has(entry_id):
			codex.append(entry_id)


func is_won(mission_id: StringName) -> bool:
	var entry: Dictionary = missions.get(mission_id, {})
	var won: bool = entry.get("won", false)
	return won


func status(campaign: CampaignDef, mission_id: StringName) -> Status:
	if is_won(mission_id):
		return Status.COMPLETED
	var previous: MissionDef = null
	for mission: MissionDef in campaign.get_missions():
		if mission.id == mission_id:
			return Status.AVAILABLE if previous == null or is_won(previous.id) else Status.LOCKED
		previous = mission
	return Status.LOCKED


## Missions won in the campaign / missions it has.
func completed_in(campaign: CampaignDef) -> int:
	var won: int = 0
	for mission: MissionDef in campaign.get_missions():
		if is_won(mission.id):
			won += 1
	return won


## The first mission of the campaign that is open and not yet won (null when none).
func next_mission(campaign: CampaignDef) -> MissionDef:
	for mission: MissionDef in campaign.get_missions():
		if status(campaign, mission.id) == Status.AVAILABLE:
			return mission
	return null


func mission_entry(mission_id: StringName) -> Dictionary:
	return missions.get(mission_id, {})


func to_dict() -> Dictionary:
	var mission_map: Dictionary = {}
	var ids: Array[StringName] = missions.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for mission_id: StringName in ids:
		mission_map[String(mission_id)] = missions[mission_id].duplicate()
	var entries: Array = []
	for entry_id: StringName in codex:
		entries.append(String(entry_id))
	return {"version": PROFILE_VERSION, "missions": mission_map, "codex": entries}


## Null for a newer or malformed profile (the app then keeps it aside and starts afresh).
static func from_dict(data: Dictionary) -> CampaignProgress:
	var version: int = data.get("version", 0)
	if version < 1 or version > PROFILE_VERSION:
		return null
	var progress: CampaignProgress = CampaignProgress.new()
	var mission_map: Dictionary = data.get("missions", {})
	for key: Variant in mission_map:
		if not mission_map[key] is Dictionary:
			return null
		var raw: Dictionary = mission_map[key]
		var won: bool = raw.get("won", false)
		var best_difficulty: int = raw.get("best_difficulty", -1)
		var best_seconds: int = raw.get("best_seconds", -1)
		var secondary: int = raw.get("secondary", 0)
		var attempts: int = raw.get("attempts", 0)
		progress.missions[StringName(str(key))] = {"won": won, "best_difficulty": best_difficulty,
			"best_seconds": best_seconds, "secondary": secondary, "attempts": attempts}
	for entry_id: Variant in data.get("codex", []):
		progress.codex.append(StringName(str(entry_id)))
	return progress
