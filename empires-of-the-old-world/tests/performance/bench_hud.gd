extends SceneTree
## Match HUD benchmark (F8): CPU cost of one HUD refresh as the session does it
## (selection panel, resource bar, command grid, minimap when present) for the
## usual selections, the minimap's terrain rebuild and per-object repaint, and the frame time with the
## HUD on screen. Uses only members the provisional HUD also had, so the same
## script measures the HUD before F8 (run it in a checkout of that commit).
##   godot --headless --path . -s res://tests/performance/bench_hud.gd            # CPU only
##   xvfb-run -a godot --path . --resolution 1920x1080 -s res://tests/performance/bench_hud.gd
## Frame times are only meaningful on real hardware (CI uses software rendering).

const SCENES: Array[String] = ["res://ui/scenes/match_hud.tscn", "res://ui/scenes/placeholder_match_hud.tscn"]
const MAP_SIZE: Vector2i = Vector2i(96, 96)
const REFRESHES: int = 400
const FRAMES: int = 180
const PLAYER: int = 1
const VILLAGERS: int = 100


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene_path: String = SCENES[0] if ResourceLoader.exists(SCENES[0]) else SCENES[1]
	var hud: Control = (load(scene_path) as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	var sim: MatchSimulation = CombatFixture.simulation(MAP_SIZE, PlayerState.FIRST_AGE)
	var centre: Building = CombatFixture.building(sim, CombatFixture.TOWN_CENTER, PLAYER, Vector2i(10, 10))
	var cells: Array[Vector2i] = []
	for index: int in VILLAGERS:
		cells.append(Vector2i(20 + index % 10, 20 + index / 10))
	var villagers: PackedInt32Array = EconomyFixture.villagers(sim, cells, PLAYER)
	for _i: int in 5:
		sim.submit(TrainUnitCommand.new(PLAYER, centre.id, &"unit.villager"))
	sim.step(2)
	_bind(hud, sim)
	print("[bench] HUD: %s · %s" % [scene_path.get_file(), "headless" if DisplayServer.get_name() == "headless" else str(root.size)])
	print("| Seleção | refresh médio (ms) | refresh máx (ms) |")
	print("|---|---|---|")
	_measure(hud, "nada", PackedInt32Array(), 0)
	_measure(hud, "1 aldeão", PackedInt32Array([villagers[0]]), 0)
	_measure(hud, "%d aldeões" % VILLAGERS, villagers, 0)
	_measure(hud, "Paço da Vila + fila de 5", PackedInt32Array(), centre.id)
	_measure_minimap(hud, sim)
	await _measure_frames(hud)
	quit(0)


func _bind(hud: Control, sim: MatchSimulation) -> void:
	_bar(hud).set_player(sim.world.get_player(PLAYER), sim.world)
	_selection(hud).set_world(sim.world)
	_commands(hud).set_world(sim.world, PLAYER)
	if _minimap(hud) != null:
		_minimap(hud).call("set_world", sim.world)


func _measure(hud: Control, label: String, ids: PackedInt32Array, building_id: int) -> void:
	_selection(hud).show_selection(ids, building_id)
	_commands(hud).show_selection(ids, building_id)
	var total: int = 0
	var worst: int = 0
	for _i: int in REFRESHES:
		var start: int = Time.get_ticks_usec()
		_refresh(hud)
		var spent: int = Time.get_ticks_usec() - start
		total += spent
		worst = maxi(worst, spent)
	print("| %s | %.3f | %.3f |" % [label, total / 1000.0 / REFRESHES, worst / 1000.0])


## One refresh as GameSession.update_stats does it (minus the debug text).
func _refresh(hud: Control) -> void:
	_selection(hud).refresh()
	_bar(hud).refresh()
	_commands(hud).refresh()
	if _minimap(hud) != null:
		_minimap(hud).call("refresh")
		hud.call("set_idle_villagers", 3)


func _measure_minimap(hud: Control, sim: MatchSimulation) -> void:
	if _minimap(hud) == null:
		print("[bench] minimap: (none in this HUD)")
		return
	var start: int = Time.get_ticks_usec()
	for _i: int in 10:
		_minimap(hud).call("set_world", sim.world)
	print("[bench] minimap terrain rebuild %dx%d: %.3f ms" % [MAP_SIZE.x, MAP_SIZE.y, (Time.get_ticks_usec() - start) / 10000.0])
	start = Time.get_ticks_usec()
	for index: int in 100:
		var tree: int = sim.world.map.place_obstacle(EconomyFixture.TREE, Vector2i(60 + index % 10, 60 + index / 10))
		sim.world.map.remove_obstacle(tree)
	print("[bench] minimap repaint per tree placed or felled: %.4f ms" % [(Time.get_ticks_usec() - start) / 1000.0 / 200.0])


func _measure_frames(hud: Control) -> void:
	await process_frame
	var start: int = Time.get_ticks_usec()
	for _i: int in FRAMES:
		_refresh(hud)
		await process_frame
	print("[bench] frame with the HUD (refresh every frame): %.3f ms" % [(Time.get_ticks_usec() - start) / 1000.0 / FRAMES])


# Typed views of the HUD's members (the minimap stays untyped: the HUD before F8 had none).
func _bar(hud: Control) -> ResourceBar:
	return hud.get("resource_bar")


func _selection(hud: Control) -> SelectionPanel:
	return hud.get("selection_panel")


func _commands(hud: Control) -> CommandPanel:
	return hud.get("command_panel")


func _minimap(hud: Control) -> Object:
	return hud.get("minimap")
