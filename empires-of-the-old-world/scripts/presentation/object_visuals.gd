class_name ObjectVisuals
extends RefCounted
## Sprite layout of map objects in the placeholder atlas
## (assets/placeholders/objects.png). Shared by the views and by the generator
## that draws the atlas, so both always agree.
##
## Every frame has an `anchor`: the pixel of the frame that sits on the top
## vertex of the object's footprint (ISOMETRIC.md §2). A footprint of WxH cells
## spans (W+H)*32 px horizontally, which is the frame width.

const ATLAS_PATH: String = "res://assets/placeholders/objects.png"
const ATLAS_SIZE: Vector2i = Vector2i(384, 336)

## id -> {"footprint": Vector2i, "frames": Array[Rect2i] (variants), "anchor": Vector2i}
const LAYOUT: Dictionary[StringName, Dictionary] = {
	&"obstacle.tree": {
		"footprint": Vector2i(1, 1), "anchor": Vector2i(32, 64),
		"frames": [Rect2i(0, 0, 64, 96), Rect2i(64, 0, 64, 96), Rect2i(128, 0, 64, 96)],
	},
	&"obstacle.rock": {
		"footprint": Vector2i(1, 1), "anchor": Vector2i(32, 16),
		"frames": [Rect2i(192, 0, 64, 48)],
	},
	&"decor.peak": {
		"footprint": Vector2i(1, 1), "anchor": Vector2i(32, 48),
		"frames": [Rect2i(256, 0, 64, 80), Rect2i(320, 0, 64, 80)],
	},
	&"obstacle.boulder": {
		"footprint": Vector2i(2, 2), "anchor": Vector2i(64, 32),
		"frames": [Rect2i(0, 96, 128, 96)],
	},
	&"obstacle.outcrop": {
		"footprint": Vector2i(3, 3), "anchor": Vector2i(96, 48),
		"frames": [Rect2i(128, 96, 192, 144)],
	},
	&"obstacle.gold_mine": {
		"footprint": Vector2i(2, 2), "anchor": Vector2i(64, 32),
		"frames": [Rect2i(0, 240, 128, 96)],
	},
	&"obstacle.stone_mine": {
		"footprint": Vector2i(2, 1), "anchor": Vector2i(32, 32),
		"frames": [Rect2i(128, 240, 96, 80)],
	},
	&"obstacle.carcass": {
		"footprint": Vector2i(1, 1), "anchor": Vector2i(32, 16),
		"frames": [Rect2i(224, 240, 64, 48)],
	},
}


static func has_visual(object_id: StringName) -> bool:
	return LAYOUT.has(object_id)


static func variant_count(object_id: StringName) -> int:
	var frames: Array = LAYOUT[object_id]["frames"]
	return frames.size()


static func frame(object_id: StringName, variant: int) -> Rect2i:
	var frames: Array = LAYOUT[object_id]["frames"]
	var rect: Rect2i = frames[variant % frames.size()]
	return rect


static func anchor(object_id: StringName) -> Vector2i:
	var value: Vector2i = LAYOUT[object_id]["anchor"]
	return value


static func footprint(object_id: StringName) -> Vector2i:
	var value: Vector2i = LAYOUT[object_id]["footprint"]
	return value


## Deterministic variant from the object's placement.
static func variant_for(object_id: StringName, origin: Vector2i) -> int:
	return TerrainVisuals.variant_of(origin + Vector2i(7, 3)) % variant_count(object_id)
