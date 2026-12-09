extends SceneTree
## World engine benchmark (generation, view build, node count, frame time).
##   godot --headless --path . -s res://tests/performance/bench_world.gd        # CPU only
##   xvfb-run -a godot --path . --resolution 1920x1080 -s res://tests/performance/bench_world.gd -- --frames=240
## Frame times are only meaningful on real hardware (CI uses software rendering).
## A second table times the generation of every map template (F10 map types).

const VIEW_SCENE: String = "res://scenes/game/world_view.tscn"
const SIZES: Array[int] = [48, 96, 128, 160, 256]
const SEED: int = 2024

var _frames: int = 120


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			_frames = arg.get_slice("=", 1).to_int()
	_run.call_deferred()


func _run() -> void:
	var headless: bool = DisplayServer.get_name() == "headless"
	print("[bench] renderer: %s · %s" % [RenderingServer.get_video_adapter_name(), "headless" if headless else str(root.size)])
	print("| Mapa | Obstáculos | Geração (ms) | Vista (ms) | Nós na vista | Frame médio z1 (ms) | Frame médio z2 + debug (ms) |")
	print("|---|---|---|---|---|---|---|")
	var generator: MapGenerator = MapGenerator.new()
	var scene: PackedScene = load(VIEW_SCENE) as PackedScene
	for map_size: int in SIZES:
		var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(map_size, map_size), SEED)
		var started: int = Time.get_ticks_usec()
		var world_map: WorldMap = generator.generate(request)
		var generated: int = Time.get_ticks_usec()
		var view: WorldView = scene.instantiate() as WorldView
		root.add_child(view)
		var build_started: int = Time.get_ticks_usec()
		view.build(world_map)
		var built: int = Time.get_ticks_usec()
		var nodes: int = _count_nodes(view)
		var frame_z1: String = "—"
		var frame_z2: String = "—"
		if not headless:
			view.get_camera().set_zoom_level(1)
			frame_z1 = "%.2f" % await _average_frame_ms()
			view.get_camera().set_zoom_level(2)
			for flag: WorldDebugOverlay.Flag in WorldDebugOverlay.FLAG_ACTIONS:
				view.get_debug_overlay().set_flag(flag, flag != WorldDebugOverlay.Flag.COORDS)
			frame_z2 = "%.2f" % await _average_frame_ms()
		print("| %d² | %d | %.1f | %.1f | %d | %s | %s |" % [map_size, world_map.obstacle_count(),
			(generated - started) / 1000.0, (built - build_started) / 1000.0, nodes, frame_z1, frame_z2])
		view.free()
	_time_templates(generator)
	quit(0)


## Generation time (ms) of every template at three sizes.
func _time_templates(generator: MapGenerator) -> void:
	print("| Tipo de mapa | 128² (ms) | 160² (ms) | 256² (ms) |")
	print("|---|---|---|---|")
	for template: MapRequest.Template in MapRequest.MAP_TYPES + [MapRequest.Template.CONTINENTAL]:
		var cells: PackedStringArray = []
		for map_size: int in [128, 160, 256]:
			var started: int = Time.get_ticks_usec()
			generator.generate(MapRequest.new(template, Vector2i(map_size, map_size), SEED))
			cells.append("%.1f" % ((Time.get_ticks_usec() - started) / 1000.0))
		print("| %s | %s |" % [MapRequest.TEMPLATE_NAMES[template], " | ".join(cells)])


func _average_frame_ms() -> float:
	for _i: int in 10:
		await process_frame
	var started: int = Time.get_ticks_usec()
	for _i: int in _frames:
		await RenderingServer.frame_post_draw
	return (Time.get_ticks_usec() - started) / 1000.0 / _frames


func _count_nodes(node: Node) -> int:
	var total: int = 1
	for child: Node in node.get_children():
		total += _count_nodes(child)
	return total
