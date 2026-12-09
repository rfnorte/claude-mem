extends SceneTree
## RegionMap cost (F11): a full recomputation and the incremental update after
## felling a tree / placing a building, on the free-battle maps.
##   godot --headless --path . -s res://tests/performance/bench_regions.gd [-- --repeats=20]

const SIZES: Array[int] = [128, 160, 256]
const TEMPLATES: Array[MapRequest.Template] = [MapRequest.Template.DANUBE_PLAINS, MapRequest.Template.FJORDS]

var _repeats: int = 20


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--repeats="):
			_repeats = maxi(arg.get_slice("=", 1).to_int(), 1)
	_run.call_deferred()


func _run() -> void:
	print("| Mapa | Regiões | Recalcular tudo (ms, melhor) | Abater árvore (ms, média) | Pedra colocada (ms, média) | Reconstruções |")
	print("|---|---|---|---|---|---|")
	for template: MapRequest.Template in TEMPLATES:
		for size: int in SIZES:
			_measure(template, size)
	quit()


func _measure(template: MapRequest.Template, size: int) -> void:
	var levels: Array[StringName] = [&"normal", &"normal"]
	var civs: Array[StringName] = [&"civ.byzantine", &"civ.viking"]
	var sim: MatchSimulation = MatchStart.ai_match(MapRequest.new(template, Vector2i(size, size), 3), levels, civs)
	var map: WorldMap = sim.world.map
	var regions: RegionMap = sim.world.regions
	regions.region_count()
	var full: int = 1 << 30
	for _i: int in _repeats:
		var fresh: RegionMap = RegionMap.new(map)
		fresh.region_count()  # builds the walkability cache, then time a recomputation
		fresh._dirty = true
		var started: int = Time.get_ticks_usec()
		fresh.region_count()
		full = mini(full, Time.get_ticks_usec() - started)
	var trees: Array[MapObstacle] = []
	for obstacle: MapObstacle in map.get_obstacles():
		if obstacle.def.id == &"obstacle.tree" and trees.size() < _repeats:
			trees.append(obstacle)
	var rebuilds: int = regions.rebuilds
	var fell: int = 0
	for tree: MapObstacle in trees:
		var started: int = Time.get_ticks_usec()
		map.remove_obstacle(tree.id)
		regions.region_count()
		fell += Time.get_ticks_usec() - started
	var placed: int = 0
	for tree: MapObstacle in trees:
		var started: int = Time.get_ticks_usec()
		map.place_obstacle(&"obstacle.rock", tree.origin)
		regions.region_count()
		placed += Time.get_ticks_usec() - started
	print("| %s %d² | %d | %.2f | %.3f | %.3f | %d |" % [MapRequest.template_name(template), size, regions.region_count(),
		full / 1000.0, fell / 1000.0 / maxi(trees.size(), 1), placed / 1000.0 / maxi(trees.size(), 1), regions.rebuilds - rebuilds])
