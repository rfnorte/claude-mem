class_name SettingsData
extends RefCounted
## Pure, validated model of the player's settings.
##
## Every value is declared in SCHEMA with its default and constraints; values
## that do not match the declared type, range or allowed list are rejected.
## Persistence (ConfigFile on disk) and application to the engine are done by
## the Settings service, which keeps this class engine-agnostic and testable.

enum WindowMode { WINDOWED, FULLSCREEN, EXCLUSIVE_FULLSCREEN }

const SCHEMA_VERSION: int = 1
const META_SECTION: String = "meta"
const UI_SCALE_AUTO: float = 0.0
const SUPPORTED_LOCALES: PackedStringArray = ["pt_PT", "en"]

const SCHEMA: Dictionary = {
	"display": {
		"window_mode": {"default": WindowMode.WINDOWED, "min": 0, "max": 2},
		"resolution": {"default": Vector2i(1920, 1080), "min": Vector2i(1280, 720), "max": Vector2i(7680, 4320)},
		"vsync": {"default": true},
		"max_fps": {"default": 0, "min": 0, "max": 500},
		"ui_scale": {"default": UI_SCALE_AUTO, "min": 0.0, "max": 4.0},
	},
	"audio": {
		"master_volume": {"default": 0.8, "min": 0.0, "max": 1.0},
		"music_volume": {"default": 0.7, "min": 0.0, "max": 1.0},
		"sfx_volume": {"default": 0.8, "min": 0.0, "max": 1.0},
	},
	"gameplay": {
		"locale": {"default": "pt_PT", "allowed": SUPPORTED_LOCALES},
		"edge_scroll_enabled": {"default": true},
		"camera_pan_speed": {"default": 1.0, "min": 0.25, "max": 3.0},
		"autosave_minutes": {"default": 5, "min": 0, "max": 30},
	},
	"debug": {
		"show_diagnostics": {"default": false},
		"log_level": {"default": LogLevel.Value.INFO, "min": 0, "max": 3},
		"file_logging": {"default": true},
	},
}

var _values: Dictionary[String, Dictionary] = {}


func _init() -> void:
	reset_to_defaults()


# --- Generic access ---------------------------------------------------------------

func has_key(section: String, key: String) -> bool:
	return not _get_spec(section, key).is_empty()


## Returns the current value, or null for unknown keys.
func get_value(section: String, key: String) -> Variant:
	if not has_key(section, key):
		return null
	return _values[section][key]


## Validates and stores a value. Returns false (value unchanged) when the key is
## unknown or the value has the wrong type / is not in the allowed list.
## Numeric values outside [min, max] are clamped.
func set_value(section: String, key: String, value: Variant) -> bool:
	var spec: Dictionary = _get_spec(section, key)
	if spec.is_empty():
		return false
	var default_value: Variant = spec["default"]
	var coerced: Variant = _coerce(value, typeof(default_value))
	if coerced == null:
		return false
	if spec.has("allowed"):
		var allowed: PackedStringArray = spec["allowed"]
		if not allowed.has(str(coerced)):
			return false
	_values[section][key] = _clamp_to_spec(coerced, spec)
	return true


func get_default(section: String, key: String) -> Variant:
	var spec: Dictionary = _get_spec(section, key)
	return null if spec.is_empty() else spec["default"]


func reset_to_defaults() -> void:
	_values.clear()
	for section: String in SCHEMA:
		var section_values: Dictionary = {}
		var section_schema: Dictionary = SCHEMA[section]
		for key: String in section_schema:
			var spec: Dictionary = section_schema[key]
			section_values[key] = spec["default"]
		_values[section] = section_values


func duplicate_data() -> SettingsData:
	var copy: SettingsData = SettingsData.new()
	for section: String in _values:
		copy._values[section] = _values[section].duplicate()
	return copy


func equals(other: SettingsData) -> bool:
	return diff_sections(other).is_empty()


## Names of the sections whose values differ from `other`.
func diff_sections(other: SettingsData) -> PackedStringArray:
	var changed: PackedStringArray = []
	for section: String in _values:
		if _values[section] != other._values[section]:
			changed.append(section)
	return changed


# --- Persistence --------------------------------------------------------------------

func to_config() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	config.set_value(META_SECTION, "schema_version", SCHEMA_VERSION)
	for section: String in _values:
		for key: String in _values[section]:
			config.set_value(section, key, _values[section][key])
	return config


## Loads values from a ConfigFile. Invalid or unknown entries are ignored
## (defaults kept) and reported in the returned list of issues.
func load_from_config(config: ConfigFile) -> PackedStringArray:
	var issues: PackedStringArray = []
	reset_to_defaults()
	var version: int = config.get_value(META_SECTION, "schema_version", 0)
	if version > SCHEMA_VERSION:
		issues.append("settings schema v%d is newer than supported v%d; unknown values ignored" % [version, SCHEMA_VERSION])
	for section: String in config.get_sections():
		if section == META_SECTION:
			continue
		for key: String in config.get_section_keys(section):
			if not has_key(section, key):
				issues.append("unknown setting %s/%s ignored" % [section, key])
			elif not set_value(section, key, config.get_value(section, key)):
				issues.append("invalid value for %s/%s; default kept" % [section, key])
	return issues


# --- Typed accessors ------------------------------------------------------------------

func get_window_mode() -> WindowMode:
	var mode: int = get_value("display", "window_mode")
	return mode as WindowMode


func get_resolution() -> Vector2i:
	var resolution: Vector2i = get_value("display", "resolution")
	return resolution


func get_vsync() -> bool:
	var enabled: bool = get_value("display", "vsync")
	return enabled


func get_max_fps() -> int:
	var fps: int = get_value("display", "max_fps")
	return fps


func get_ui_scale() -> float:
	var ui_scale: float = get_value("display", "ui_scale")
	return ui_scale


func get_volume(bus_key: String) -> float:
	var volume: float = get_value("audio", bus_key)
	return volume


func get_locale() -> String:
	var locale: String = get_value("gameplay", "locale")
	return locale


func get_edge_scroll_enabled() -> bool:
	var enabled: bool = get_value("gameplay", "edge_scroll_enabled")
	return enabled


func get_camera_pan_speed() -> float:
	var speed: float = get_value("gameplay", "camera_pan_speed")
	return speed


## Minutes of play between autosaves (F10); 0 turns autosave off.
func get_autosave_minutes() -> int:
	var minutes: int = get_value("gameplay", "autosave_minutes")
	return minutes


func get_show_diagnostics() -> bool:
	var enabled: bool = get_value("debug", "show_diagnostics")
	return enabled


func get_log_level() -> LogLevel.Value:
	var level: int = get_value("debug", "log_level")
	return level as LogLevel.Value


func get_file_logging() -> bool:
	var enabled: bool = get_value("debug", "file_logging")
	return enabled


# --- Internals -----------------------------------------------------------------------

func _get_spec(section: String, key: String) -> Dictionary:
	var section_schema: Dictionary = SCHEMA.get(section, {})
	return section_schema.get(key, {})


## Converts `value` to `target_type` when the conversion is lossless and
## unambiguous; returns null otherwise.
static func _coerce(value: Variant, target_type: int) -> Variant:
	var source_type: int = typeof(value)
	if source_type == target_type:
		return value
	match target_type:
		TYPE_FLOAT:
			if source_type == TYPE_INT:
				var as_int: int = value
				return float(as_int)
		TYPE_INT:
			if source_type == TYPE_FLOAT:
				var as_float: float = value
				if is_equal_approx(as_float, roundf(as_float)):
					return roundi(as_float)
		TYPE_STRING:
			if source_type == TYPE_STRING_NAME:
				var as_name: StringName = value
				return String(as_name)
		TYPE_VECTOR2I:
			if source_type == TYPE_VECTOR2:
				var vector: Vector2 = value
				return Vector2i(vector.round())
	return null


static func _clamp_to_spec(value: Variant, spec: Dictionary) -> Variant:
	if not spec.has("min"):
		return value
	match typeof(value):
		TYPE_INT:
			var int_value: int = value
			var int_min: int = spec["min"]
			var int_max: int = spec["max"]
			return clampi(int_value, int_min, int_max)
		TYPE_FLOAT:
			var float_value: float = value
			var float_min: float = spec["min"]
			var float_max: float = spec["max"]
			return clampf(float_value, float_min, float_max)
		TYPE_VECTOR2I:
			var vector: Vector2i = value
			var min_v: Vector2i = spec["min"]
			var max_v: Vector2i = spec["max"]
			return vector.clamp(min_v, max_v)
	return value
