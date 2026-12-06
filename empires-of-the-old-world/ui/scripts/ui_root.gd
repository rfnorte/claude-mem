class_name UIRoot
extends Control
## Root control of a UI CanvasLayer that applies the UI scale.
##
## The parent CanvasLayer is scaled by `ui_scale` and this control is resized to
## viewport_size / ui_scale, so anchored children always fill the screen.
## The scale is pushed by the application shell (group call), keeping UI free of
## any dependency on the Settings service.

const GROUP: StringName = &"ui_roots"

var _ui_scale: float = 1.0


func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(_update_layout)
	_update_layout()


func set_ui_scale(value: float) -> void:
	_ui_scale = clampf(value, 0.5, 4.0)
	_update_layout()


func get_ui_scale() -> float:
	return _ui_scale


func _update_layout() -> void:
	var layer: CanvasLayer = get_parent() as CanvasLayer
	if layer != null:
		layer.scale = Vector2(_ui_scale, _ui_scale)
	position = Vector2.ZERO
	size = DisplayMath.logical_ui_size(get_viewport().get_visible_rect().size, _ui_scale)
