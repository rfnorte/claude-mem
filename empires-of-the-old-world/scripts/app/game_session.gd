class_name GameSession
extends Node2D
## Root node of a running match.
##
## F1: generates the WorldMap from a MapRequest and shows it through the
## WorldView (terrain, obstacles, camera, cell picking, debug overlays).
## No units, economy or simulation clock yet: game time is only counted (and
## stops while the tree is paused). The HUD keeps the test buttons that end the
## match. From F0.3 onwards the session will own the World and its tick.

signal outcome_requested(outcome: MatchOutcome.Value)
signal map_generated(world_map: WorldMap)

const LOG_CATEGORY: StringName = &"world"

var elapsed_seconds: float = 0.0
var world_map: WorldMap = null
var map_request: MapRequest = MapRequest.new()
## Duration of the last generation and view build, in milliseconds.
var last_generation_ms: float = 0.0
var last_build_ms: float = 0.0

@onready var _hud: PlaceholderMatchHud = %PlaceholderMatchHud
@onready var _world_view: WorldView = %WorldView
@onready var _picker: CellPicker = %CellPicker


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
	overlay.flag_changed.connect(debug_panel.set_flag)
	_picker.selected_cell_changed.connect(_hud.cell_info_panel.show_selected)
	_picker.hovered_cell_changed.connect(_hud.cell_info_panel.show_hovered)
	EventBus.settings_applied.connect(_apply_camera_settings)
	_apply_camera_settings()
	regenerate(map_request)


func _process(delta: float) -> void:
	elapsed_seconds += delta
	_hud.set_elapsed_seconds(elapsed_seconds)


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
	_hud.cell_info_panel.set_world_map(world_map)
	_hud.world_debug_panel.set_request(map_request)
	_hud.world_debug_panel.set_stats(tr("DEBUG_MAP_STATS") % [map_request.describe(), world_map.obstacle_count(),
		roundi(last_generation_ms), roundi(last_build_ms)])
	Log.info(LOG_CATEGORY, "map %s: %d obstacles, generated in %.1f ms, view built in %.1f ms" % [
		map_request.describe(), world_map.obstacle_count(), last_generation_ms, last_build_ms])
	map_generated.emit(world_map)


func get_hud() -> PlaceholderMatchHud:
	return _hud


func get_world_view() -> WorldView:
	return _world_view


func get_cell_picker() -> CellPicker:
	return _picker


func _apply_camera_settings() -> void:
	var camera: WorldCamera = _world_view.get_camera()
	camera.edge_scroll_enabled = Settings.data.get_edge_scroll_enabled()
	camera.pan_speed = Settings.data.get_camera_pan_speed()
