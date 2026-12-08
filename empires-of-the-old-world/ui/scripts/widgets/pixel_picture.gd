class_name PixelPicture
extends Control
## Draws a pixel-art texture at a whole-number scale, so its pixels stay square
## at every resolution (ADR-056). `cover`: the smallest whole scale that covers
## the control, centred and cropped (menu backdrop); otherwise the texture is
## drawn at `factor`, centred, and the control asks for that size.

@export var texture: Texture2D = null:
	set(value):
		texture = value
		_refresh()
@export_range(1, 8) var factor: int = 1:
	set(value):
		factor = maxi(value, 1)
		_refresh()
@export var cover: bool = false:
	set(value):
		cover = value
		_refresh()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = cover
	_refresh()


## Scale used to draw now (cover: depends on the control's size).
func draw_scale() -> int:
	if texture == null:
		return factor
	if not cover:
		return factor
	var picture: Vector2 = texture.get_size()
	return maxi(ceili(maxf(size.x / picture.x, size.y / picture.y)), 1)


func _draw() -> void:
	if texture == null:
		return
	var drawn: Vector2 = texture.get_size() * draw_scale()
	var origin: Vector2 = ((size - drawn) / 2.0).floor()
	draw_texture_rect(texture, Rect2(origin, drawn), false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _refresh() -> void:
	clip_contents = cover
	custom_minimum_size = Vector2.ZERO if cover or texture == null else texture.get_size() * factor
	queue_redraw()
