class_name OptionsMenu
extends Control
## Options screen (F0.1; F11: frame limit, edge scrolling and camera speed).
## Edits a working copy of SettingsData; nothing changes until "Apply" emits
## `applied` with the new copy.

signal applied(new_settings: SettingsData)
signal closed

const WINDOW_MODE_KEYS: PackedStringArray = ["OPTIONS_WINDOWED", "OPTIONS_FULLSCREEN", "OPTIONS_EXCLUSIVE_FULLSCREEN"]
const LOCALE_KEYS: Dictionary[String, String] = {"pt_PT": "LANGUAGE_PT_PT", "en": "LANGUAGE_EN"}
## Autosave intervals offered, in minutes (0 = off; F10).
const AUTOSAVE_MINUTES: Array[int] = [0, 2, 5, 10, 15]
## Frame limits offered (0 = no limit; F11).
const MAX_FPS_VALUES: Array[int] = [0, 30, 60, 120, 144]
## Camera pan speeds offered, with their names (F11).
const PAN_SPEEDS: Array[float] = [0.5, 1.0, 1.5, 2.0]
const PAN_SPEED_KEYS: PackedStringArray = ["OPTIONS_SPEED_SLOW", "OPTIONS_SPEED_NORMAL", "OPTIONS_SPEED_FAST", "OPTIONS_SPEED_VERY_FAST"]

@onready var window_mode_option: OptionButton = %WindowModeOption
@onready var resolution_option: OptionButton = %ResolutionOption
@onready var vsync_check: CheckBox = %VsyncCheck
@onready var max_fps_option: OptionButton = %MaxFpsOption
@onready var ui_scale_option: OptionButton = %UiScaleOption
@onready var master_slider: HSlider = %MasterSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_slider: HSlider = %SfxSlider
@onready var language_option: OptionButton = %LanguageOption
@onready var edge_scroll_check: CheckBox = %EdgeScrollCheck
@onready var pan_speed_option: OptionButton = %PanSpeedOption
@onready var autosave_option: OptionButton = %AutosaveOption
@onready var diagnostics_check: CheckBox = %DiagnosticsCheck
@onready var apply_button: Button = %ApplyButton
@onready var reset_button: Button = %ResetButton
@onready var back_button: Button = %BackButton

var _working: SettingsData = SettingsData.new()
var _ui_scale_values: Array[float] = []
var _locales: PackedStringArray = []


func _ready() -> void:
	apply_button.pressed.connect(_on_apply_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	back_button.pressed.connect(close)
	_populate_choices()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_populate_choices()
		_refresh_controls()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Opens the screen editing a copy of `current`.
func open(current: SettingsData) -> void:
	_working = current.duplicate_data()
	_refresh_controls()
	show()
	back_button.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func get_working_copy() -> SettingsData:
	return _working


# --- Internals -------------------------------------------------------------------------

func _populate_choices() -> void:
	window_mode_option.clear()
	for key: String in WINDOW_MODE_KEYS:
		window_mode_option.add_item(tr(key))
	resolution_option.clear()
	for resolution: Vector2i in DisplayMath.RESOLUTION_PRESETS:
		resolution_option.add_item("%d × %d" % [resolution.x, resolution.y])
	ui_scale_option.clear()
	_ui_scale_values = [SettingsData.UI_SCALE_AUTO]
	ui_scale_option.add_item(tr("OPTIONS_UI_SCALE_AUTO"))
	for step: float in DisplayMath.UI_SCALE_STEPS:
		_ui_scale_values.append(step)
		ui_scale_option.add_item("×%d" % roundi(step))
	language_option.clear()
	_locales = SettingsData.SUPPORTED_LOCALES
	for locale: String in _locales:
		var label_key: String = LOCALE_KEYS.get(locale, locale)
		language_option.add_item(tr(label_key))
	max_fps_option.clear()
	for fps: int in MAX_FPS_VALUES:
		max_fps_option.add_item(tr("OPTIONS_MAX_FPS_NONE") if fps == 0 else str(fps))
	pan_speed_option.clear()
	for key: String in PAN_SPEED_KEYS:
		pan_speed_option.add_item(tr(key))
	autosave_option.clear()
	for minutes: int in AUTOSAVE_MINUTES:
		autosave_option.add_item(tr("OPTIONS_AUTOSAVE_OFF") if minutes == 0 else tr("OPTIONS_AUTOSAVE_EVERY") % minutes)


func _refresh_controls() -> void:
	window_mode_option.select(_working.get_window_mode())
	resolution_option.select(maxi(DisplayMath.preset_index(_working.get_resolution()), 0))
	vsync_check.button_pressed = _working.get_vsync()
	max_fps_option.select(_closest_int(MAX_FPS_VALUES, _working.get_max_fps()))
	edge_scroll_check.button_pressed = _working.get_edge_scroll_enabled()
	pan_speed_option.select(_closest_float(PAN_SPEEDS, _working.get_camera_pan_speed()))
	ui_scale_option.select(maxi(_ui_scale_values.find(_working.get_ui_scale()), 0))
	master_slider.value = _working.get_volume("master_volume")
	music_slider.value = _working.get_volume("music_volume")
	sfx_slider.value = _working.get_volume("sfx_volume")
	language_option.select(maxi(_locales.find(_working.get_locale()), 0))
	autosave_option.select(_closest_int(AUTOSAVE_MINUTES, _working.get_autosave_minutes()))
	diagnostics_check.button_pressed = _working.get_show_diagnostics()


func _read_controls() -> void:
	_working.set_value("display", "window_mode", window_mode_option.selected)
	_working.set_value("display", "resolution", DisplayMath.RESOLUTION_PRESETS[maxi(resolution_option.selected, 0)])
	_working.set_value("display", "vsync", vsync_check.button_pressed)
	_working.set_value("display", "max_fps", MAX_FPS_VALUES[maxi(max_fps_option.selected, 0)])
	_working.set_value("gameplay", "edge_scroll_enabled", edge_scroll_check.button_pressed)
	_working.set_value("gameplay", "camera_pan_speed", PAN_SPEEDS[maxi(pan_speed_option.selected, 0)])
	_working.set_value("display", "ui_scale", _ui_scale_values[maxi(ui_scale_option.selected, 0)])
	_working.set_value("audio", "master_volume", master_slider.value)
	_working.set_value("audio", "music_volume", music_slider.value)
	_working.set_value("audio", "sfx_volume", sfx_slider.value)
	_working.set_value("gameplay", "locale", _locales[maxi(language_option.selected, 0)])
	_working.set_value("gameplay", "autosave_minutes", AUTOSAVE_MINUTES[maxi(autosave_option.selected, 0)])
	_working.set_value("debug", "show_diagnostics", diagnostics_check.button_pressed)


## The offered value closest to `value` (a value set by hand in the file still shows sensibly).
static func _closest_int(values: Array[int], value: int) -> int:
	var best: int = 0
	for index: int in values.size():
		if absi(values[index] - value) < absi(values[best] - value):
			best = index
	return best


static func _closest_float(values: Array[float], value: float) -> int:
	var best: int = 0
	for index: int in values.size():
		if absf(values[index] - value) < absf(values[best] - value):
			best = index
	return best


func _on_apply_pressed() -> void:
	_read_controls()
	applied.emit(_working.duplicate_data())


func _on_reset_pressed() -> void:
	_working.reset_to_defaults()
	_refresh_controls()
