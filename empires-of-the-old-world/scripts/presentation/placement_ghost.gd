class_name PlacementGhost
extends Node2D
## Preview of a building being placed (ECONOMY.md §9): the finished sprite,
## translucent and tinted green or red by the overall verdict, plus every footprint cell tinted green (accepts the building) or
## red (refuses it). Pure drawing: the caller supplies the per-cell verdicts
## (computed with PlacementRules by the selection module).

const VALID_COLOR: Color = Color(0.35, 1.0, 0.45, 0.35)
const INVALID_COLOR: Color = Color(1.0, 0.25, 0.2, 0.45)
## The translucent sprite is tinted too, so a refusal reads at a glance even when the
## refusing cell is hidden behind the sprite.
const VALID_TINT: Color = Color(0.8, 1.0, 0.8, 0.6)
const INVALID_TINT: Color = Color(1.0, 0.45, 0.4, 0.6)

## Building atlas of the placing player's architecture (F6).
var texture: Texture2D = BuildingVisuals.texture_for(&"")
var building_id: StringName = &""
var origin: Vector2i = Vector2i.ZERO
## Footprint cells in row order (the same order as `cell_ok`).
var cells: Array[Vector2i] = []
var cell_ok: Array[bool] = []


## Shows `building_id` with its top-left cell at `at`; `verdicts[i]` belongs to the i-th footprint cell.
func show_building(id: StringName, at: Vector2i, verdicts: Array[bool]) -> void:
	building_id = id
	origin = at
	cells = MapObstacle.footprint_cells(at, BuildingVisuals.footprint(id)) if BuildingVisuals.has_visual(id) else []
	cell_ok = verdicts
	visible = true
	queue_redraw()


func clear() -> void:
	building_id = &""
	cells = []
	cell_ok = []
	visible = false
	queue_redraw()


func is_active() -> bool:
	return not building_id.is_empty()


func is_valid() -> bool:
	return is_active() and not cell_ok.has(false) and cell_ok.size() == cells.size()


func _draw() -> void:
	if not is_active():
		return
	for index: int in cells.size():
		var ok: bool = index < cell_ok.size() and cell_ok[index]
		draw_colored_polygon(IsoMath.footprint_corners(cells[index], Vector2i.ONE), VALID_COLOR if ok else INVALID_COLOR)
	var frame: Rect2i = BuildingVisuals.frame(building_id, Building.Stage.COMPLETE)
	var top_vertex: Vector2 = IsoMath.footprint_corners(origin, BuildingVisuals.footprint(building_id))[0]
	var top_left: Vector2 = (top_vertex - Vector2(BuildingVisuals.anchor(building_id))).round()
	draw_texture_rect_region(texture, Rect2(top_left, frame.size), Rect2(frame), VALID_TINT if is_valid() else INVALID_TINT)
