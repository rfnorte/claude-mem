extends SceneTree
## Unit presentation benchmark: CPU cost of UnitLayer.refresh (interpolation,
## facing, animation, decals) and frame time with N walking units on screen.
##   godot --headless --path . -s res://tests/performance/bench_unit_view.gd            # CPU only
##   xvfb-run -a godot --path . --resolution 1920x1080 -s res://tests/performance/bench_unit_view.gd
## Frame times are only meaningful on real hardware (CI uses software rendering).

const VIEW_SCENE: String = "res://scenes/game/world_view.tscn"
const MAP_SIZE: int = 96
const COUNTS: Array[int] = [100, 250, 500]
const FRAMES: int = 180
const FRAME_DELTA: float = 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var headless: bool = DisplayServer.get_name() == "headless"
	print("[bench] renderer: %s · %s" % [RenderingServer.get_video_adapter_name(), "headless" if headless else str(root.size)])
	print("| Unidades | Nós na vista | refresh médio (ms) | refresh máx (ms) | sim/frame médio (ms) | Frame médio z2 (ms) |")
	print("|---|---|---|---|---|---|")
	var scene: PackedScene = load(VIEW_SCENE) as PackedScene
	for count: int in COUNTS:
		var request: MapRequest = MapRequest.new(MapRequest.Template.FLAT, Vector2i(MAP_SIZE, MAP_SIZE), 1)
		var world_map: WorldMap = MapGenerator.new().generate(request)
		var sim: MatchSimulation = MatchSimulation.create(world_map, World.load_unit_defs())
		var view: WorldView = scene.instantiate() as WorldView
		root.add_child(view)
		view.build(world_map)
		view.bind_world(sim.world)
		var centre: Vector2i = Vector2i(MAP_SIZE / 2, MAP_SIZE / 2)
		var ids: PackedInt32Array = PackedInt32Array()
		for entity: Entity in sim.spawn_units(&"unit.villager", 1, centre, count):
			ids.append(entity.id)
		view.get_decals().set_selected(ids.slice(0, 60))
		view.get_camera().set_zoom_level(2)
		view.get_camera().center_on(IsoMath.cell_to_iso(centre))
		sim.submit(MoveCommand.new(1, ids, centre + Vector2i(20, -20)))
		var refresh_total: float = 0.0
		var refresh_max: float = 0.0
		var sim_total: float = 0.0
		var started: int = Time.get_ticks_usec()
		for _frame: int in FRAMES:
			var sim_started: int = Time.get_ticks_usec()
			sim.advance(FRAME_DELTA)
			var refresh_started: int = Time.get_ticks_usec()
			view.refresh_units(sim.get_alpha(), FRAME_DELTA)
			var refresh_ms: float = (Time.get_ticks_usec() - refresh_started) / 1000.0
			sim_total += (refresh_started - sim_started) / 1000.0
			refresh_total += refresh_ms
			refresh_max = maxf(refresh_max, refresh_ms)
			if headless:
				await process_frame
			else:
				await RenderingServer.frame_post_draw
		var frame_ms: String = "—" if headless else "%.2f" % ((Time.get_ticks_usec() - started) / 1000.0 / FRAMES)
		print("| %d | %d | %.3f | %.3f | %.3f | %s |" % [count, _count_nodes(view), refresh_total / FRAMES, refresh_max,
			sim_total / FRAMES, frame_ms])
		view.free()
	quit(0)


func _count_nodes(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		total += _count_nodes(child)
	return total
