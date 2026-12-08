class_name MissionMapBuilder
extends RefCounted
## Builds the WorldMap of a hand-drawn mission map (MissionMapDef): the
## terrain of every character, then the objects whose origin the character
## marks (trees, mines, rocks...), row by row. Objects that do not fit (a
## mistake in the drawing) are reported in `problems`, not placed.

var problems: PackedStringArray = []


func build(map_def: MissionMapDef, terrains: DefCatalog, obstacles: DefCatalog) -> WorldMap:
	problems.clear()
	var size: Vector2i = map_def.get_size()
	var legend: MapLegendDef = map_def.legend
	if legend == null or not WorldMap.is_valid_size(size):
		problems.append("%s: no legend or invalid size %s" % [map_def.id, size])
		return null
	var world_map: WorldMap = WorldMap.new(size, terrains, obstacles)
	var origins: Array[Array] = []  # [cell, object id]
	for y: int in size.y:
		var row: String = map_def.rows[y]
		if row.length() != size.x:
			problems.append("%s: row %d has %d cells, expected %d" % [map_def.id, y, row.length(), size.x])
			return null
		for x: int in size.x:
			var index: int = legend.index_of(row[x])
			if index < 0:
				problems.append("%s: unknown symbol '%s' at %d,%d" % [map_def.id, row[x], x, y])
				return null
			world_map.set_terrain(Vector2i(x, y), legend.terrains[index])
			if not legend.objects[index].is_empty():
				origins.append([Vector2i(x, y), legend.objects[index]])
	for entry: Array in origins:
		var cell: Vector2i = entry[0]
		var object_id: StringName = entry[1]
		if world_map.place_obstacle(object_id, cell) == 0:
			problems.append("%s: %s does not fit at %s" % [map_def.id, object_id, cell])
	return world_map
