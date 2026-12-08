class_name ProfileStore
extends RefCounted
## Reads and writes the campaign profile (CAMPAIGN.md §5, TECHNICAL_ARCHITECTURE §11):
## user://profiles/<id>/profile.json, separate from match saves. Written
## atomically (temporary file, then rename) with a SHA-256 of the content; a
## profile that fails the check or cannot be read is set aside (.bad) and the
## player starts afresh, rather than losing the game to a broken file.

const LOG_CATEGORY: StringName = &"campaign"
const DEFAULT_DIR: String = "user://profiles/default"
const FILE_NAME: String = "profile.json"

var directory: String = DEFAULT_DIR


func _init(profile_dir: String = DEFAULT_DIR) -> void:
	directory = profile_dir


func get_path() -> String:
	return directory.path_join(FILE_NAME)


func load_progress() -> CampaignProgress:
	if not FileAccess.file_exists(get_path()):
		return CampaignProgress.new()
	var json: JSON = JSON.new()
	var progress: CampaignProgress = null
	if json.parse(FileAccess.get_file_as_string(get_path())) == OK and json.data is Dictionary:
		var envelope: Dictionary = json.data
		var data: Variant = envelope.get("profile")
		if data is Dictionary and str(envelope.get("sha256", "")) == checksum(data as Dictionary):
			progress = CampaignProgress.from_dict(data as Dictionary)
	if progress == null:
		Log.warning(LOG_CATEGORY, "profile %s is unreadable; kept as .bad, starting a new one" % get_path())
		if FileAccess.file_exists(get_path() + ".bad"):
			DirAccess.remove_absolute(get_path() + ".bad")
		DirAccess.rename_absolute(get_path(), get_path() + ".bad")
		return CampaignProgress.new()
	return progress


func save_progress(progress: CampaignProgress) -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(directory)
	if err != OK:
		return err
	var data: Dictionary = progress.to_dict()
	var text: String = JSON.stringify({"profile": data, "sha256": checksum(data)}, "\t", true)
	var temp_path: String = get_path() + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	err = DirAccess.rename_absolute(temp_path, get_path())
	if err != OK:
		Log.error(LOG_CATEGORY, "could not save the profile to %s (%s)" % [get_path(), error_string(err)])
	return err


## SHA-256 of the canonical JSON of the profile (sorted keys; numbers as JSON
## reads them back, so the sum written and the sum checked agree).
static func checksum(data: Dictionary) -> String:
	var canonical: Variant = JSON.parse_string(JSON.stringify(data, "", true))
	return JSON.stringify(canonical, "", true).sha256_text()
