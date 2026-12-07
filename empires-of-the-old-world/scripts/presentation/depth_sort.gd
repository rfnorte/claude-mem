class_name DepthSort
extends RefCounted
## Depth (draw order) keys for the y-sorted entity layer (ISOMETRIC.md §5).
##
## - 1x1 objects (and, later, units) sort by their feet: the cell centre.
## - Multi-cell objects are cut into vertical slices SLICE_WIDTH px wide; each
##   slice sorts at the front edge of the footprint below its centre (ADR-008),
##   so objects in front of / behind any part of a large object are ordered
##   correctly. Footprint vertices fall on slice boundaries, so every slice sees
##   a straight segment of the front edge.

const SLICE_WIDTH: int = 32


static func cell_sort_y(cell: Vector2i) -> float:
	return IsoMath.cell_to_iso(cell).y


static func needs_slicing(footprint: Vector2i) -> bool:
	return footprint.x > 1 or footprint.y > 1


static func slice_count(footprint: Vector2i) -> int:
	return (footprint.x + footprint.y) * IsoMath.TILE_SIZE.x / 2 / SLICE_WIDTH


## Iso x of the left edge of slice `index`.
static func slice_left_x(origin: Vector2i, footprint: Vector2i, index: int) -> float:
	return IsoMath.footprint_corners(origin, footprint)[3].x + index * SLICE_WIDTH


static func slice_sort_y(origin: Vector2i, footprint: Vector2i, index: int) -> float:
	return front_edge_y(origin, footprint, slice_left_x(origin, footprint, index) + SLICE_WIDTH * 0.5)


## Iso y of the footprint's front (lower) edge at iso x, between the left,
## bottom and right vertices.
static func front_edge_y(origin: Vector2i, footprint: Vector2i, iso_x: float) -> float:
	var corners: PackedVector2Array = IsoMath.footprint_corners(origin, footprint)
	var right: Vector2 = corners[1]
	var bottom: Vector2 = corners[2]
	var left: Vector2 = corners[3]
	var x: float = clampf(iso_x, left.x, right.x)
	if x <= bottom.x:
		return left.y + (x - left.x) * 0.5
	return bottom.y - (x - bottom.x) * 0.5
