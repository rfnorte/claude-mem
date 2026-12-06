class_name DisplaySettingsApplier
extends RefCounted
## Applies display settings (window mode, size, V-Sync, FPS cap) to the engine.
## Window operations are skipped with the headless display server (tests, CI).


static func apply(settings: SettingsData, window: Window) -> void:
	Engine.max_fps = settings.get_max_fps()
	if is_headless():
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if settings.get_vsync() else DisplayServer.VSYNC_DISABLED
	)
	match settings.get_window_mode():
		SettingsData.WindowMode.FULLSCREEN:
			window.mode = Window.MODE_FULLSCREEN
		SettingsData.WindowMode.EXCLUSIVE_FULLSCREEN:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			_apply_windowed(settings.get_resolution(), window)


static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _apply_windowed(resolution: Vector2i, window: Window) -> void:
	window.mode = Window.MODE_WINDOWED
	var screen: int = window.current_screen
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	var size: Vector2i = DisplayMath.fit_window_size(resolution, usable.size)
	window.size = size
	window.position = usable.position + (usable.size - size) / 2
