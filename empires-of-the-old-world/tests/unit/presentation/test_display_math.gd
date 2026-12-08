extends GutTest


func test_auto_ui_scale_thresholds() -> void:
	assert_eq(DisplayMath.auto_ui_scale(480), 1.0)
	assert_eq(DisplayMath.auto_ui_scale(720), 1.0)
	assert_eq(DisplayMath.auto_ui_scale(900), 1.0)
	assert_eq(DisplayMath.auto_ui_scale(1080), 2.0)
	assert_eq(DisplayMath.auto_ui_scale(1440), 2.0)
	assert_eq(DisplayMath.auto_ui_scale(2160), 4.0)
	assert_eq(DisplayMath.auto_ui_scale(4320), DisplayMath.MAX_UI_SCALE)


func test_auto_ui_scale_keeps_the_logical_canvas_in_range() -> void:
	for height: int in [720, 768, 900, 1080, 1200, 1440, 1600, 2160]:
		var logical: float = height / DisplayMath.auto_ui_scale(height)
		assert_between(logical, 540.0, 1079.0, "logical height at %d" % height)


func test_effective_ui_scale() -> void:
	assert_eq(DisplayMath.effective_ui_scale(SettingsData.UI_SCALE_AUTO, 2160), 4.0)
	assert_eq(DisplayMath.effective_ui_scale(2.0, 1080), 2.0)
	assert_eq(DisplayMath.effective_ui_scale(1.25, 1080), 1.0, "pre-F8 fractions round to whole steps")
	assert_eq(DisplayMath.effective_ui_scale(1.5, 1080), 2.0)
	assert_eq(DisplayMath.effective_ui_scale(4.0, 720), 2.0, "capped by the minimum logical height")
	assert_eq(DisplayMath.effective_ui_scale(5.0, 2160), DisplayMath.MAX_UI_SCALE)
	assert_eq(DisplayMath.effective_ui_scale(0.5, 720), DisplayMath.MIN_UI_SCALE)


func test_ui_scale_is_always_whole() -> void:
	for height: int in [600, 720, 1080, 1440, 2160]:
		for setting: float in [SettingsData.UI_SCALE_AUTO, 1.0, 1.25, 1.75, 2.0, 3.0, 4.0]:
			var scale: float = DisplayMath.effective_ui_scale(setting, height)
			assert_eq(scale, roundf(scale), "%s at %d" % [setting, height])


func test_world_zoom_is_integer() -> void:
	assert_eq(DisplayMath.default_world_zoom(1080), 1)
	assert_eq(DisplayMath.default_world_zoom(2160), 2)


func test_logical_ui_size() -> void:
	assert_eq(DisplayMath.logical_ui_size(Vector2(3840, 2160), 2.0), Vector2(1920, 1080))
	assert_true(DisplayMath.logical_ui_size(Vector2(100, 100), 0.0).is_finite())


func test_fit_window_size() -> void:
	assert_eq(DisplayMath.fit_window_size(Vector2i(1920, 1080), Vector2i(1366, 728)), Vector2i(1366, 728))
	assert_eq(DisplayMath.fit_window_size(Vector2i(1280, 720), Vector2i(0, 0)), Vector2i(1280, 720))


func test_presets_are_16_9_and_known() -> void:
	for preset: Vector2i in DisplayMath.RESOLUTION_PRESETS:
		assert_eq(preset.x * 9, preset.y * 16, "%s is 16:9" % preset)
	assert_eq(DisplayMath.preset_index(Vector2i(1920, 1080)), 2)
	assert_eq(DisplayMath.preset_index(Vector2i(1000, 1000)), -1)
