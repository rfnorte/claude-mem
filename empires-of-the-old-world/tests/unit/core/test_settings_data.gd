extends GutTest
## SettingsData: defaults, validation, clamping, persistence round-trip.


func test_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	assert_eq(data.get_window_mode(), SettingsData.WindowMode.WINDOWED)
	assert_eq(data.get_resolution(), Vector2i(1920, 1080))
	assert_eq(data.get_ui_scale(), SettingsData.UI_SCALE_AUTO)
	assert_eq(data.get_locale(), "pt_PT")
	assert_eq(data.get_log_level(), LogLevel.Value.INFO)


func test_unknown_key_rejected() -> void:
	var data: SettingsData = SettingsData.new()
	assert_false(data.set_value("display", "nope", 1))
	assert_false(data.set_value("nope", "vsync", true))
	assert_eq(typeof(data.get_value("nope", "vsync")), TYPE_NIL)


func test_wrong_type_rejected() -> void:
	var data: SettingsData = SettingsData.new()
	assert_false(data.set_value("display", "vsync", "yes"))
	assert_false(data.set_value("display", "max_fps", 30.5))
	assert_true(data.get_vsync())


func test_lossless_coercions_accepted() -> void:
	var data: SettingsData = SettingsData.new()
	assert_true(data.set_value("display", "max_fps", 60.0))
	assert_eq(data.get_max_fps(), 60)
	assert_true(data.set_value("audio", "music_volume", 1))
	assert_eq(data.get_volume("music_volume"), 1.0)
	assert_true(data.set_value("gameplay", "locale", &"en"))
	assert_eq(data.get_locale(), "en")
	assert_true(data.set_value("display", "resolution", Vector2(1600.0, 900.0)))
	assert_eq(data.get_resolution(), Vector2i(1600, 900))


func test_out_of_range_values_clamped() -> void:
	var data: SettingsData = SettingsData.new()
	data.set_value("audio", "master_volume", 3.0)
	assert_eq(data.get_volume("master_volume"), 1.0)
	data.set_value("display", "max_fps", -10)
	assert_eq(data.get_max_fps(), 0)
	data.set_value("display", "resolution", Vector2i(100, 100000))
	assert_eq(data.get_resolution(), Vector2i(1280, 4320))


func test_locale_must_be_supported() -> void:
	var data: SettingsData = SettingsData.new()
	assert_false(data.set_value("gameplay", "locale", "xx"))
	assert_eq(data.get_locale(), "pt_PT")


func test_config_round_trip() -> void:
	var data: SettingsData = SettingsData.new()
	data.set_value("display", "window_mode", SettingsData.WindowMode.FULLSCREEN)
	data.set_value("display", "ui_scale", 1.5)
	data.set_value("gameplay", "locale", "en")
	data.set_value("debug", "show_diagnostics", true)
	var restored: SettingsData = SettingsData.new()
	var issues: PackedStringArray = restored.load_from_config(data.to_config())
	assert_eq(issues.size(), 0)
	assert_true(restored.equals(data))


func test_file_round_trip() -> void:
	var path: String = "user://test_settings_round_trip.cfg"
	var data: SettingsData = SettingsData.new()
	data.set_value("audio", "sfx_volume", 0.25)
	assert_eq(data.to_config().save(path), OK)
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(path), OK)
	var restored: SettingsData = SettingsData.new()
	restored.load_from_config(config)
	assert_true(restored.equals(data))
	DirAccess.remove_absolute(path)


func test_load_reports_unknown_and_invalid_and_keeps_defaults() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("display", "vsync", "not a bool")
	config.set_value("display", "obsolete", 1)
	config.set_value(SettingsData.META_SECTION, "schema_version", SettingsData.SCHEMA_VERSION + 1)
	var data: SettingsData = SettingsData.new()
	var issues: PackedStringArray = data.load_from_config(config)
	assert_eq(issues.size(), 3)
	assert_true(data.get_vsync())


func test_duplicate_is_independent_and_diff_reports_sections() -> void:
	var data: SettingsData = SettingsData.new()
	var copy: SettingsData = data.duplicate_data()
	copy.set_value("audio", "master_volume", 0.1)
	assert_eq(data.get_volume("master_volume"), 0.8)
	assert_eq(data.diff_sections(copy), PackedStringArray(["audio"]))
	assert_false(data.equals(copy))


func test_reset_to_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	data.set_value("debug", "log_level", LogLevel.Value.ERROR)
	data.reset_to_defaults()
	assert_true(data.equals(SettingsData.new()))
