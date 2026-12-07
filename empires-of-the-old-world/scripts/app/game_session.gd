class_name GameSession
extends Node2D
## Root node of a running match.
##
## F1: generates the WorldMap from a MapRequest and shows it through the
## WorldView (terrain, obstacles, camera, cell picking, debug overlays).
## F1★b: owns the MatchSimulation (World, fixed tick, commands, navigation),
## spawns the test villagers and wires unit selection and orders. Everything
## stops while the tree is paused. The HUD keeps the test buttons that end the
## match.

signal outcome_requested(outcome: MatchOutcome.Value)
signal map_generated(world_map: WorldMap)

const LOG_CATEGORY: StringName = &"world"
const PLAYER: int = 1
const VILLAGER: StringName = &"unit.villager"
const START_VILLAGERS: int = 12
const STATS_INTERVAL: float = 0.25

var elapsed_seconds: float = 0.0
var world_map: WorldMap = null
var map_request: MapRequest = MapRequest.new()
## Duration of the last generation and view build, in milliseconds.
var last_generation_ms: float = 0.0
var last_build_ms: float = 0.0
var simulation: MatchSimulation = null

var _unit_defs: DefCatalog = World.load_unit_defs()
var _stats_timer: float = 0.0

@onready var _hud: PlaceholderMatchHud = %PlaceholderMatchHud
@onready var _world_view: WorldView = %WorldView
@onready var _picker: CellPicker = %CellPicker
@onready var _selection: SelectionController = %SelectionController


## Sets the map to generate; call before the session enters the tree.
func configure(request: MapRequest) -> void:
	map_request = request.duplicate_request()


func _ready() -> void:
	_hud.victory_requested.connect(outcome_requested.emit.bind(MatchOutcome.Value.VICTORY))
	_hud.defeat_requested.connect(outcome_requested.emit.bind(MatchOutcome.Value.DEFEAT))
	var overlay: WorldDebugOverlay = _world_view.get_debug_overlay()
	var debug_panel: WorldDebugPanel = _hud.world_debug_panel
	debug_panel.flag_toggled.connect(overlay.set_flag)
	debug_panel.regenerate_requested.connect(regenerate)
	debug_panel.spawn_requested.connect(spawn_villagers_at_view_centre)
	_selection.model.changed.connect(_on_selection_changed)
	overlay.flag_changed.connect(debug_panel.set_flag)
	_picker.selected_cell_changed.connect(_hud.cell_info_panel.show_selected)
	_picker.hovered_cell_changed.connect(_hud.cell_info_panel.show_hovered)
	EventBus.settings_applied.connect(_apply_camera_settings)
	_apply_camera_settings()
	regenerate(map_request)


func _process(delta: float) -> void:
	elapsed_seconds += delta
	_hud.set_elapsed_seconds(elapsed_seconds)
	if simulation == null:
		return
	simulation.advance(delta)
	_world_view.refresh_units(simulation.get_alpha(), delta)
	_flush_events()
	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = STATS_INTERVAL
		update_stats()


## Generates a new map for `request` and rebuilds the view.
func regenerate(request: MapRequest) -> void:
	map_request = request.duplicate_request()
	var started: int = Time.get_ticks_usec()
	world_map = MapGenerator.new().generate(map_request)
	var generated: int = Time.get_ticks_usec()
	_world_view.build(world_map)
	last_generation_ms = (generated - started) / 1000.0
	last_build_ms = (Time.get_ticks_usec() - generated) / 1000.0
	_picker.setup(_world_view)
	_start_simulation()
	_hud.cell_info_panel.set_world_map(world_map)
	_hud.world_debug_panel.set_request(map_request)
	_hud.world_debug_panel.set_stats(tr("DEBUG_MAP_STATS") % [map_request.describe(), world_map.obstacle_count(),
		roundi(last_generation_ms), roundi(last_build_ms)])
	Log.info(LOG_CATEGORY, "map %s: %d obstacles, generated in %.1f ms, view built in %.1f ms" % [
		map_request.describe(), world_map.obstacle_count(), last_generation_ms, last_build_ms])
	map_generated.emit(world_map)


## Spawns `count` test villagers on the free cells nearest to `near`.
func spawn_villagers(near: Vector2i, count: int) -> Array[Entity]:
	var start: Vector2i = nearest_walkable(near)
	var spawned: Array[Entity] = simulation.spawn_units(VILLAGER, PLAYER, start, count)
	Log.info(LOG_CATEGORY, "spawned %d villagers near %s (%d units)" % [spawned.size(), start, simulation.world.entity_count()])
	return spawned


func spawn_villagers_at_view_centre(count: int) -> void:
	var centre: Vector2 = _world_view.get_camera().get_screen_center_position()
	spawn_villagers(IsoMath.iso_to_cell(centre), count)


## Nearest walkable cell to `cell` (the cell itself when walkable).
func nearest_walkable(cell: Vector2i) -> Vector2i:
	var clamped: Vector2i = cell.clamp(Vector2i.ZERO, world_map.get_size() - Vector2i.ONE)
	var cells: Array[Vector2i] = UnitFactory.free_cells_near(simulation.world, clamped, 1, maxi(world_map.get_size().x, world_map.get_size().y))
	return cells[0] if not cells.is_empty() else clamped


func get_selection() -> SelectionController:
	return _selection


func get_hud() -> PlaceholderMatchHud:
	return _hud


func get_world_view() -> WorldView:
	return _world_view


func get_cell_picker() -> CellPicker:
	return _picker


func _start_simulation() -> void:
	simulation = MatchSimulation.create(world_map, _unit_defs)
	_world_view.bind_world(simulation.world)
	_selection.setup(_world_view, simulation.world, simulation.commands, _picker)
	_hud.selection_panel.set_world(simulation.world)
	var start: Vector2i = nearest_walkable(world_map.get_size() / 2)
	spawn_villagers(start, START_VILLAGERS)
	_world_view.get_camera().center_on(IsoMath.cell_to_iso(start))


func _flush_events() -> void:
	for event: Dictionary in simulation.world.drain_events():
		if event["type"] == &"unit_stuck" or event["type"] == &"command_rejected":
			Log.debug(LOG_CATEGORY, "simulation event %s" % event)


func update_stats() -> void:
	var tick: Dictionary = simulation.tick_stats()
	var nav: Navigator = simulation.navigator
	var stats: Dictionary[StringName, float] = simulation.world.stats
	var average_ms: float = tick["avg_ms"]
	var max_ms: float = tick["max_ms"]
	var give_ups: float = stats.get(&"give_ups", 0.0)
	_hud.world_debug_panel.set_nav_stats(tr("DEBUG_NAV_STATS") % [simulation.world.entity_count(), average_ms, max_ms,
		nav.paths_computed, nav.requests.size(), nav.path_usec_total / 1000.0 / maxi(nav.paths_computed, 1), give_ups])
	_hud.selection_panel.refresh()


func _on_selection_changed() -> void:
	_hud.selection_panel.show_selection(_selection.model.get_ids())


func _apply_camera_settings() -> void:
	var camera: WorldCamera = _world_view.get_camera()
	camera.edge_scroll_enabled = Settings.data.get_edge_scroll_enabled()
	camera.pan_speed = Settings.data.get_camera_pan_speed()
