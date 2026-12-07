class_name MapObstacle
extends RefCounted
## A placed static object (instance of an ObstacleDef) on the map.

var id: int
var def: ObstacleDef
## Cell of the footprint corner with the smallest x and y (top vertex on screen).
var origin: Vector2i


func _init(obstacle_id: int, obstacle_def: ObstacleDef, origin_cell: Vector2i) -> void:
	id = obstacle_id
	def = obstacle_def
	origin = origin_cell


func get_footprint() -> Vector2i:
	return def.footprint


func get_cells() -> Array[Vector2i]:
	return footprint_cells(origin, def.footprint)


func to_dict() -> Dictionary:
	return {"id": id, "def": String(def.id), "origin": [origin.x, origin.y]}


static func footprint_cells(origin_cell: Vector2i, footprint: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy: int in footprint.y:
		for dx: int in footprint.x:
			cells.append(origin_cell + Vector2i(dx, dy))
	return cells
