class_name DisplayMath
extends RefCounted
## Pure helpers for resolution, pixel-art world zoom and UI scale.
##
## Strategy (TECHNICAL_ARCHITECTURE §13): the window is not stretched; the world
## is drawn at integer camera zoom (crisp pixels at any resolution) and the UI is
## scaled independently through UIRoot.

const RESOLUTION_PRESETS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]
const UI_SCALE_STEPS: Array[float] = [1.0, 1.25, 1.5, 1.75, 2.0]
const MIN_UI_SCALE: float = 1.0
const MAX_UI_SCALE: float = 2.0


## UI scale chosen automatically from the viewport height.
## Integer-friendly steps keep pixel fonts crisp on common displays.
static func auto_ui_scale(viewport_height: int) -> float:
	if viewport_height >= 2160:
		return 2.0
	if viewport_height >= 1620:
		return 1.5
	return 1.0


## Resolves the "automatic" setting (<= 0) and clamps manual values.
static func effective_ui_scale(setting: float, viewport_height: int) -> float:
	if setting <= 0.0:
		return auto_ui_scale(viewport_height)
	return clampf(setting, MIN_UI_SCALE, MAX_UI_SCALE)


## Default integer zoom for the world camera.
static func default_world_zoom(viewport_height: int) -> int:
	return 2 if viewport_height >= 2160 else 1


## Size the UI root must have so that, once scaled, it fills the viewport.
static func logical_ui_size(viewport_size: Vector2, ui_scale: float) -> Vector2:
	return viewport_size / maxf(ui_scale, 0.01)


## Fits a requested window size inside the usable screen area (keeps it if unknown).
static func fit_window_size(requested: Vector2i, usable: Vector2i) -> Vector2i:
	if usable.x <= 0 or usable.y <= 0:
		return requested
	return Vector2i(mini(requested.x, usable.x), mini(requested.y, usable.y))


## Index of `resolution` in RESOLUTION_PRESETS, or -1.
static func preset_index(resolution: Vector2i) -> int:
	return RESOLUTION_PRESETS.find(resolution)
