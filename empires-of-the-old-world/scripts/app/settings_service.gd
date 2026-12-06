extends Node
## Settings service (autoload "Settings").
##
## Loads/saves SettingsData from a ConfigFile and applies it to the engine
## (display, audio, locale, logging). The storage path can be overridden with
## `-- --settings=<path>` (used by automated runs to avoid touching player files).

const DEFAULT_PATH: String = "user://settings.cfg"
const LOG_CATEGORY: StringName = &"settings"

var data: SettingsData = SettingsData.new()

var _path: String = DEFAULT_PATH


func _ready() -> void:
	_path = _resolve_path(OS.get_cmdline_user_args())
	load_from_disk()
	apply_all()


func get_storage_path() -> String:
	return _path


func set_storage_path(path: String) -> void:
	_path = path


## Loads settings; missing file means defaults. Returns the load error (OK if none).
func load_from_disk() -> Error:
	data = SettingsData.new()
	if not FileAccess.file_exists(_path):
		Log.info(LOG_CATEGORY, "no settings file at %s; using defaults" % _path)
		return OK
	var config: ConfigFile = ConfigFile.new()
	var err: Error = config.load(_path)
	if err != OK:
		Log.warning(LOG_CATEGORY, "could not read %s (%s); using defaults" % [_path, error_string(err)])
		return err
	for issue: String in data.load_from_config(config):
		Log.warning(LOG_CATEGORY, issue)
	Log.info(LOG_CATEGORY, "loaded settings from %s" % _path)
	return OK


## Saves atomically (temporary file, then rename).
func save_to_disk() -> Error:
	var temp_path: String = _path + ".tmp"
	var err: Error = data.to_config().save(temp_path)
	if err == OK:
		err = DirAccess.rename_absolute(temp_path, _path)
	if err != OK:
		Log.error(LOG_CATEGORY, "could not save settings to %s (%s)" % [_path, error_string(err)])
	else:
		Log.debug(LOG_CATEGORY, "saved settings to %s" % _path)
	return err


## Replaces the current settings, applies and saves them.
func commit(new_data: SettingsData) -> Error:
	var changed: PackedStringArray = data.diff_sections(new_data)
	data = new_data.duplicate_data()
	Log.info(LOG_CATEGORY, "settings committed (changed: %s)" % ", ".join(changed))
	apply_all()
	return save_to_disk()


func apply_all() -> void:
	Log.configure(data.get_log_level(), data.get_file_logging())
	DisplaySettingsApplier.apply(data, get_window())
	for bus_name: String in AudioSettingsApplier.apply(data):
		Log.warning(LOG_CATEGORY, "audio bus '%s' not found" % bus_name)
	_apply_locale(data.get_locale())
	EventBus.settings_applied.emit()


func _apply_locale(locale: String) -> void:
	if TranslationServer.get_locale() == locale:
		return
	TranslationServer.set_locale(locale)
	EventBus.locale_changed.emit(locale)


static func _resolve_path(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with("--settings="):
			return arg.get_slice("=", 1)
	return DEFAULT_PATH
