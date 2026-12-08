extends GutTest
## ProfileStore (F9, CAMPAIGN.md §5): the campaign profile is written
## atomically with a checksum and read back; a damaged profile is set aside
## (.bad) and the player starts afresh.

const DIR: String = "user://test_profiles/gut"

var _store: ProfileStore
var _original_console: bool


func before_all() -> void:
	_original_console = Log.console_enabled
	Log.console_enabled = false  # damaged profiles are reported as warnings on purpose


func after_all() -> void:
	Log.console_enabled = _original_console


func before_each() -> void:
	_store = ProfileStore.new(DIR)
	for file_name: String in [ProfileStore.FILE_NAME, ProfileStore.FILE_NAME + ".bad", ProfileStore.FILE_NAME + ".tmp"]:
		if FileAccess.file_exists(DIR.path_join(file_name)):
			DirAccess.remove_absolute(DIR.path_join(file_name))


func _progress() -> CampaignProgress:
	var result: MissionResult = MissionResult.new()
	result.mission_id = &"mission.test"
	result.victory = true
	result.difficulty = 2
	result.seconds = 754
	result.objectives = [{"id": &"o", "primary": false, "text_key": "O", "state": MissionState.Objective.COMPLETED}]
	result.codex = [&"codex.test"]
	var progress: CampaignProgress = CampaignProgress.new()
	progress.record(result)
	return progress


func test_missing_profile_is_a_new_one() -> void:
	assert_true(_store.load_progress().missions.is_empty())


func test_round_trip() -> void:
	var progress: CampaignProgress = _progress()
	assert_eq(_store.save_progress(progress), OK)
	assert_false(FileAccess.file_exists(_store.get_path() + ".tmp"), "temporary file renamed")
	var loaded: CampaignProgress = _store.load_progress()
	assert_eq(loaded.to_dict(), progress.to_dict())
	assert_true(loaded.is_won(&"mission.test"))


func test_tampered_profile_is_set_aside() -> void:
	_store.save_progress(_progress())
	var text: String = FileAccess.get_file_as_string(_store.get_path()).replace("754", "1")
	var file: FileAccess = FileAccess.open(_store.get_path(), FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var loaded: CampaignProgress = _store.load_progress()
	assert_true(loaded.missions.is_empty(), "a profile that fails the checksum is not trusted")
	assert_true(FileAccess.file_exists(_store.get_path() + ".bad"))
	assert_false(FileAccess.file_exists(_store.get_path()))


func test_unreadable_profile_is_set_aside() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file: FileAccess = FileAccess.open(_store.get_path(), FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	assert_true(_store.load_progress().missions.is_empty())
	assert_true(FileAccess.file_exists(_store.get_path() + ".bad"))
