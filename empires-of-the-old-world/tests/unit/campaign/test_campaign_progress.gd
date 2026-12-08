extends GutTest
## F9 CampaignProgress (CAMPAIGN.md §5): unlock order, records of results,
## Codex, and the versioned profile format.


func _campaign() -> CampaignDef:
	var campaign: CampaignDef = CampaignDef.new()
	campaign.id = &"campaign.test"
	for index: int in 3:
		var chapter: ChapterDef = ChapterDef.new()
		chapter.id = StringName("chapter.%d" % index)
		var mission: MissionDef = MissionDef.new()
		mission.id = StringName("mission.%d" % index)
		chapter.missions = [mission]
		campaign.chapters.append(chapter)
	campaign.chapters.append(ChapterDef.new())  # a chapter still in preparation
	return campaign


func _result(mission_id: StringName, victory: bool, difficulty: int = 1, seconds: int = 600,
		secondary: int = 0) -> MissionResult:
	var result: MissionResult = MissionResult.new()
	result.mission_id = mission_id
	result.victory = victory
	result.difficulty = difficulty
	result.seconds = seconds
	for index: int in 2:
		var state: int = MissionState.Objective.COMPLETED if index < secondary else MissionState.Objective.ACTIVE
		result.objectives.append({"id": StringName("s%d" % index), "primary": false, "text_key": "", "state": state})
	return result


func test_missions_open_one_after_the_other() -> void:
	var campaign: CampaignDef = _campaign()
	var progress: CampaignProgress = CampaignProgress.new()
	assert_eq(campaign.get_missions().size(), 3, "the empty chapter adds no mission")
	assert_eq(progress.status(campaign, &"mission.0"), CampaignProgress.Status.AVAILABLE)
	assert_eq(progress.status(campaign, &"mission.1"), CampaignProgress.Status.LOCKED)
	progress.record(_result(&"mission.0", false))
	assert_eq(progress.status(campaign, &"mission.1"), CampaignProgress.Status.LOCKED, "a defeat opens nothing")
	progress.record(_result(&"mission.0", true))
	assert_eq(progress.status(campaign, &"mission.0"), CampaignProgress.Status.COMPLETED)
	assert_eq(progress.status(campaign, &"mission.1"), CampaignProgress.Status.AVAILABLE)
	assert_eq(progress.status(campaign, &"mission.2"), CampaignProgress.Status.LOCKED)
	assert_eq(progress.next_mission(campaign).id, &"mission.1")
	assert_eq(progress.completed_in(campaign), 1)
	assert_eq(progress.status(campaign, &"mission.unknown"), CampaignProgress.Status.LOCKED)


func test_records_keep_the_best_and_count_attempts() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	progress.record(_result(&"mission.0", true, 2, 900, 1))
	progress.record(_result(&"mission.0", true, 0, 500, 0))
	progress.record(_result(&"mission.0", false))
	var entry: Dictionary = progress.mission_entry(&"mission.0")
	var attempts: int = entry["attempts"]
	var best_difficulty: int = entry["best_difficulty"]
	var best_seconds: int = entry["best_seconds"]
	var secondary: int = entry["secondary"]
	var won: bool = entry["won"]
	assert_eq(attempts, 3)
	assert_eq(best_difficulty, 2)
	assert_eq(best_seconds, 500)
	assert_eq(secondary, 1)
	assert_true(won)


func test_codex_entries_are_kept_once() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	var result: MissionResult = _result(&"mission.0", true)
	result.codex = [&"codex.a", &"codex.b"]
	progress.record(result)
	progress.record(result)
	assert_eq(progress.codex, [&"codex.a", &"codex.b"] as Array[StringName])


func test_profile_round_trip_and_versions() -> void:
	var progress: CampaignProgress = CampaignProgress.new()
	var result: MissionResult = _result(&"mission.0", true, 1, 420, 2)
	result.codex = [&"codex.a"]
	progress.record(result)
	var data: Dictionary = EconomyFixture.json(progress.to_dict())
	var restored: CampaignProgress = CampaignProgress.from_dict(data)
	assert_not_null(restored)
	assert_eq(EconomyFixture.json(restored.to_dict()), data)
	assert_true(restored.is_won(&"mission.0"))
	data["version"] = CampaignProgress.PROFILE_VERSION + 1
	assert_null(CampaignProgress.from_dict(data), "a newer profile is not read")
	assert_null(CampaignProgress.from_dict({}), "no version")
	assert_null(CampaignProgress.from_dict({"version": 1, "missions": {"m": 3}}))
