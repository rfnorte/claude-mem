class_name IsoMath
extends RefCounted
## The only place that knows the isometric projection (ISOMETRIC.md §2, ADR-002).
##
## Spaces: cell (Vector2i) · logic (Vector2, cell units, cell centre = c + 0.5) ·
## iso/world pixels (Vector2). 2:1 diamond, tile 64x32: +X logic goes to the
## lower-right on screen, +Y to the lower-left; logic (0, 0) is the top vertex
## of the map diamond, at iso (0, 0).

const TILE_SIZE: Vector2i = Vector2i(64, 32)
const HALF_W: float = 32.0
const HALF_H: float = 16.0
## Godot's DIAMOND_DOWN TileMapLayer puts the centre of cell (0, 0) at (32, 16);
## ours is at (0, 16). The terrain layer is shifted by this offset (spike S1).
const TILEMAP_LAYER_OFFSET: Vector2 = Vector2(-32.0, 0.0)


static func logic_to_iso(logic: Vector2) -> Vector2:
	return Vector2((logic.x - logic.y) * HALF_W, (logic.x + logic.y) * HALF_H)


static func iso_to_logic(iso: Vector2) -> Vector2:
	var a: float = iso.x / HALF_W
	var b: float = iso.y / HALF_H
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


## Centre of the cell's diamond (where objects stand).
static func cell_to_iso(cell: Vector2i) -> Vector2:
	return logic_to_iso(Vector2(cell) + Vector2(0.5, 0.5))


static func iso_to_cell(iso: Vector2) -> Vector2i:
	return Vector2i(iso_to_logic(iso).floor())


## Diamond vertices of a cell: top, right, bottom, left.
static func cell_corners(cell: Vector2i) -> PackedVector2Array:
	var c: Vector2 = Vector2(cell)
	return PackedVector2Array([
		logic_to_iso(c), logic_to_iso(c + Vector2(1, 0)),
		logic_to_iso(c + Vector2(1, 1)), logic_to_iso(c + Vector2(0, 1)),
	])


## Diamond vertices of a footprint (origin = cell with smallest x and y).
static func footprint_corners(origin: Vector2i, footprint: Vector2i) -> PackedVector2Array:
	var o: Vector2 = Vector2(origin)
	var f: Vector2 = Vector2(footprint)
	return PackedVector2Array([
		logic_to_iso(o), logic_to_iso(o + Vector2(f.x, 0)),
		logic_to_iso(o + f), logic_to_iso(o + Vector2(0, f.y)),
	])


## Axis-aligned bounds of the whole map diamond in iso pixels.
static func map_bounds(map_size: Vector2i) -> Rect2:
	var left: float = -map_size.y * HALF_W
	var right: float = map_size.x * HALF_W
	var bottom: float = (map_size.x + map_size.y) * HALF_H
	return Rect2(left, 0.0, right - left, bottom)


## Horizontal pixel span [start, end) of row `row` (0..31) of a 64x32 tile.
## Rows are 2, 6, …, 62, 62, …, 2 px wide: neighbouring tiles tile the plane
## exactly (no gaps, no overlaps) and match iso_to_cell at pixel centres.
static func diamond_row_span(row: int) -> Vector2i:
	var half_height: int = TILE_SIZE.y / 2
	var level: int = row if row < half_height else TILE_SIZE.y - 1 - row
	var half_width: int = 2 * level + 1
	var centre: int = TILE_SIZE.x / 2
	return Vector2i(centre - half_width, centre + half_width)


## Cells whose diamonds intersect an iso rectangle (clamped to the map).
## Returns Rect2i in cell space (position = min cell, end = max cell + 1).
static func cells_in_iso_rect(rect: Rect2, map_size: Vector2i) -> Rect2i:
	var corners: Array[Vector2] = [
		iso_to_logic(rect.position), iso_to_logic(Vector2(rect.end.x, rect.position.y)),
		iso_to_logic(rect.end), iso_to_logic(Vector2(rect.position.x, rect.end.y)),
	]
	var min_l: Vector2 = corners[0]
	var max_l: Vector2 = corners[0]
	for corner: Vector2 in corners:
		min_l = min_l.min(corner)
		max_l = max_l.max(corner)
	var start: Vector2i = Vector2i(min_l.floor()).clamp(Vector2i.ZERO, map_size)
	var end: Vector2i = (Vector2i(max_l.floor()) + Vector2i.ONE).clamp(Vector2i.ZERO, map_size)
	return Rect2i(start, end - start)
