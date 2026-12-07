class_name MapAnalysis
extends RefCounted
## Read-only statistics of a WorldMap: terrain histogram and connected walkable
## regions (4-neighbourhood, the strictest movement rule). Used by tests, the
## generator report and, later, as reference for the navigation RegionMap.


## Number of cells per terrain id.
static func terrain_histogram(world_map: WorldMap) -> Dictionary[StringName, int]:
	var histogram: Dictionary[StringName, int] = {}
	for terrain_id: StringName in world_map.terrains.ids():
		histogram[terrain_id] = 0
	var size: Vector2i = world_map.get_size()
	for y: int in size.y:
		for x: int in size.x:
			histogram[world_map.get_terrain_id(Vector2i(x, y))] += 1
	return histogram


## {"walkable": int, "regions": int, "largest": int}
static func walkable_regions(world_map: WorldMap) -> Dictionary[String, int]:
	var size: Vector2i = world_map.get_size()
	var labels: PackedInt32Array = PackedInt32Array()
	labels.resize(size.x * size.y)
	labels.fill(0)
	var walkable: int = 0
	var regions: int = 0
	var largest: int = 0
	var queue: PackedInt32Array = PackedInt32Array()
	for start: int in labels.size():
		var start_cell: Vector2i = Vector2i(start % size.x, start / size.x)
		if labels[start] != 0 or not world_map.is_walkable(start_cell):
			continue
		regions += 1
		var region_size: int = 0
		queue.clear()
		queue.append(start)
		labels[start] = regions
		var head: int = 0
		while head < queue.size():
			var index: int = queue[head]
			head += 1
			region_size += 1
			var cell: Vector2i = Vector2i(index % size.x, index / size.x)
			for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = cell + offset
				if not world_map.in_bounds(next):
					continue
				var next_index: int = next.y * size.x + next.x
				if labels[next_index] == 0 and world_map.is_walkable(next):
					labels[next_index] = regions
					queue.append(next_index)
		walkable += region_size
		largest = maxi(largest, region_size)
	return {"walkable": walkable, "regions": regions, "largest": largest}
