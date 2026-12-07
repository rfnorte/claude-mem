extends GutTest
## Guards the project configuration decided in F0.1 (TECHNICAL_ARCHITECTURE §13, ADR-010/012).

const EXPECTED_AUTOLOADS: PackedStringArray = ["Log", "EventBus", "Settings", "GameManager"]
const REQUIRED_DIRS: PackedStringArray = [
	"res://scripts/core", "res://scripts/app", "res://scripts/presentation", "res://scripts/tools",
	"res://scenes/boot", "res://scenes/game", "res://ui/scenes", "res://ui/scripts", "res://ui/themes",
	"res://data", "res://assets", "res://audio", "res://localization", "res://tests/unit",
	"res://tests/integration", "res://tests/tools",
	"res://scripts/defs", "res://scripts/world", "res://scripts/selection", "res://data/terrain",
	"res://data/obstacles", "res://assets/tilesets", "res://assets/placeholders",
]
const WORLD_ACTIONS: PackedStringArray = [
	"camera_pan_left", "camera_pan_right", "camera_pan_up", "camera_pan_down",
	"camera_zoom_in", "camera_zoom_out",
	"debug_toggle_grid", "debug_toggle_coords", "debug_toggle_occupancy", "debug_toggle_obstacles",
	"debug_toggle_paths", "debug_toggle_reservations", "debug_toggle_regions", "unit_stop",
	"control_group_1", "control_group_2", "control_group_3", "control_group_4", "control_group_5",
	"control_group_6", "control_group_7", "control_group_8", "control_group_9",
]


func test_main_scene_exists() -> void:
	var main_scene: String = _string_setting("application/run/main_scene")
	assert_eq(main_scene, "res://scenes/boot/main.tscn")
	assert_true(ResourceLoader.exists(main_scene))


func test_autoloads_present_in_order() -> void:
	var found: PackedStringArray = []
	for property: Dictionary in ProjectSettings.get_property_list():
		var property_name: String = property["name"]
		if property_name.begins_with("autoload/"):
			found.append(property_name.trim_prefix("autoload/"))
	assert_eq(found, EXPECTED_AUTOLOADS)


func test_pixel_art_rendering() -> void:
	assert_eq(_int_setting("rendering/textures/canvas_textures/default_texture_filter"), 0, "nearest")
	assert_true(_bool_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"))
	assert_true(_bool_setting("rendering/2d/snap/snap_2d_vertices_to_pixel"))
	assert_eq(_string_setting("display/window/stretch/mode"), "disabled")


func test_renderer_is_compatibility() -> void:
	assert_eq(_string_setting("rendering/renderer/rendering_method"), "gl_compatibility")


func test_base_resolution() -> void:
	assert_eq(_int_setting("display/window/size/viewport_width"), 1920)
	assert_eq(_int_setting("display/window/size/viewport_height"), 1080)


func test_quit_is_handled_by_game_manager() -> void:
	assert_false(_bool_setting("application/config/auto_accept_quit"))


func test_strict_typing_warnings_are_errors() -> void:
	for warning: String in ["untyped_declaration", "unsafe_method_access", "unsafe_property_access", "unsafe_call_argument"]:
		assert_eq(_int_setting("debug/gdscript/warnings/" + warning), 2, warning)


func test_input_actions() -> void:
	assert_true(InputMap.has_action(&"pause_menu"))
	assert_true(InputMap.has_action(&"toggle_diagnostics"))
	for action: String in WORLD_ACTIONS:
		assert_true(InputMap.has_action(action), action)
		assert_gt(InputMap.action_get_events(action).size(), 0, "%s has a binding" % action)


func test_translations_loaded_for_supported_locales() -> void:
	for locale: String in SettingsData.SUPPORTED_LOCALES:
		var translation: Translation = TranslationServer.get_translation_object(locale)
		assert_not_null(translation, locale)
		if translation != null:
			assert_eq(String(translation.get_message("MENU_NEW_GAME")) != "", true, locale)


func test_audio_buses_exist() -> void:
	for bus: String in AudioSettingsApplier.BUS_BY_SETTING.values():
		assert_ne(AudioServer.get_bus_index(bus), -1, bus)


func test_required_directories_exist() -> void:
	for path: String in REQUIRED_DIRS:
		assert_true(DirAccess.dir_exists_absolute(path), path)


func test_windows_export_preset() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	var windows_section: String = ""
	for section: String in presets.get_sections():
		if presets.get_value(section, "platform", "") == "Windows Desktop":
			windows_section = section
	assert_ne(windows_section, "", "Windows preset exists")
	if windows_section.is_empty():
		return
	var exclude: String = presets.get_value(windows_section, "exclude_filter", "")
	assert_string_contains(exclude, "tests/*")
	assert_string_contains(exclude, "addons/gut/*")
	assert_string_contains(exclude, "tools/*")
	var architecture: String = presets.get_value(windows_section + ".options", "binary_format/architecture", "")
	assert_eq(architecture, "x86_64")
	var embed_pck: bool = presets.get_value(windows_section + ".options", "binary_format/embed_pck", false)
	assert_true(embed_pck, "single-file build")


static func _int_setting(setting: String) -> int:
	var value: int = ProjectSettings.get_setting(setting)
	return value


static func _bool_setting(setting: String) -> bool:
	var value: bool = ProjectSettings.get_setting(setting)
	return value


static func _string_setting(setting: String) -> String:
	var value: String = ProjectSettings.get_setting(setting)
	return value
