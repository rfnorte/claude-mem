class_name CampaignService
extends RefCounted
## The campaigns as the application sees them (F9, CAMPAIGN.md §5): the
## catalog (data/campaigns, data/codex), the player's progress and where it is
## kept (ProfileStore). Records the result of every finished mission (a
## surrender is an attempt lost) and tells the interface, in plain values,
## which missions are open and which Codex entries are unlocked.

var catalog: CampaignCatalog
var progress: CampaignProgress
var store: ProfileStore
## Result of the last mission recorded (null before the first one).
var last_result: MissionResult = null


func _init(profile_store: ProfileStore = ProfileStore.new(), campaigns: CampaignCatalog = null) -> void:
	store = profile_store
	catalog = campaigns if campaigns != null else CampaignCatalog.load_all()
	progress = store.load_progress()


## Records how `runner`'s mission ended and saves the profile. A mission ended
## before its first tick (or still running: surrender) counts as a defeat.
func record(runner: MissionRunner) -> MissionResult:
	if runner == null or runner.world == null:
		return null
	var result: MissionResult = MissionResult.from_runner(runner)
	progress.record(result)
	last_result = result
	var err: Error = store.save_progress(progress)
	if err != OK:
		Log.warning(ProfileStore.LOG_CATEGORY, "campaign progress not saved (%s)" % error_string(err))
	return result


## mission id -> status (CampaignProgress.Status: 0 locked, 1 available, 2 completed) for every mission.
func statuses() -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	for campaign: CampaignDef in catalog.campaigns:
		for mission: MissionDef in campaign.get_missions():
			found[mission.id] = progress.status(campaign, mission.id)
	return found


## The mission that follows `mission_id` in its campaign when it is open (null otherwise).
func next_after(mission_id: StringName) -> MissionDef:
	var campaign: CampaignDef = catalog.campaign_of(mission_id)
	if campaign == null:
		return null
	var missions: Array[MissionDef] = campaign.get_missions()
	for index: int in missions.size() - 1:
		if missions[index].id == mission_id:
			var next: MissionDef = missions[index + 1]
			return next if progress.status(campaign, next.id) != CampaignProgress.Status.LOCKED else null
	return null


## Codex entries the player has unlocked, in catalog order.
func unlocked_codex() -> Array[CodexEntryDef]:
	var entries: Array[CodexEntryDef] = []
	for index: int in catalog.codex.size():
		var entry: CodexEntryDef = catalog.codex.get_at(index) as CodexEntryDef
		if entry != null and progress.codex.has(entry.id):
			entries.append(entry)
	return entries
