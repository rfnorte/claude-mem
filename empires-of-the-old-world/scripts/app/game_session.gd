class_name GameSession
extends Node2D
## Root node of a running match.
##
## F1: generates the WorldMap from a MapRequest and shows it through the
## WorldView (terrain, obstacles, camera, cell picking, debug overlays).
## F1★b: owns the MatchSimulation (World, fixed tick, commands, navigation)
## and wires unit selection and orders.
## F4: sets up the player's start (MatchSetup: town centre, villagers, nearby
## resources), shows resources/population, the command panel (build, gather,
## stop, cancel) and the messages of refused orders. Everything stops while the
## tree is paused. The HUD keeps the test buttons that end the match.
## F5: forwards every simulation event to the WorldView (combat feedback),
## wires training, rally points and retreat, and the debug test armies.
## F6: gives both players the civilizations of the request, wires research,
## the technology tree panel and the research/age/plunder messages.

signal outcome_requested(outcome: MatchOutcome.Value)
signal map_generated(world_map: WorldMap)

const LOG_CATEGORY: StringName = &"world"
const PLAYER: int = 1
const VILLAGER: StringName = &"unit.villager"
const STATS_INTERVAL: float = 0.25
## Events shown to the player as messages (translation key REJECT_<reason> or EVENT_<type>).
const MESSAGE_EVENTS: Array[StringName] = [&"building_completed", &"building_destroyed", &"production_blocked"]
## Events whose message names what happened (EVENT_<type> with one %s).
const NAMED_EVENTS: Array[StringName] = [&"tech_researched", &"age_reached", &"plundered"]
const ENEMY: int = 2
## Debug armies: one unit of each in turn.
const ARMY: Array[StringName] = [&"unit.militia", &"unit.spearman", &"unit.archer", &"unit.skirmisher",
	&"unit.scout", &"unit.knight", &"unit.ram", &"unit.catapult"]
## Debug army of the enemy: this many cells east of the view centre.
const ENEMY_OFFSET: Vector2i = Vector2i(12, 0)
const DEBUG_RESOURCES: int = 1000

var elapsed_seconds: float = 0.0
var world_map: WorldMap = null
var map_request: MapRequest = MapRequest.new()
## Duration of the last generation and view build, in milliseconds.
var last_generation_ms: float = 0.0
var last_build_ms: float = 0.0
var simulation: MatchSimulation = null
## Start position of the last map (null when no site fitted a town centre).
var setup: MatchSetup = null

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
	debug_panel.army_requested.connect(spawn_army_at_view_centre)
	debug_panel.resources_requested.connect(add_debug_resources)
	_selection.model.changed.connect(_on_selection_changed)
	_selection.feedback.connect(func(key: String) -> void: _hud.show_message(tr(key)))
	var commands: CommandPanel = _hud.command_panel
	commands.build_requested.connect(_on_build_requested)
	commands.gather_requested.connect(func() -> void: _selection.begin_gather_targeting())
	commands.stop_requested.connect(_selection.stop_selected)
	commands.retreat_requested.connect(_selection.retreat_selected)
	commands.train_requested.connect(func(building_id: int, unit_id: StringName) -> void:
		simulation.submit(TrainUnitCommand.new(PLAYER, building_id, unit_id)))
	commands.cancel_train_requested.connect(func(building_id: int, slot: int) -> void:
		simulation.submit(CancelTrainCommand.new(PLAYER, building_id, slot)))
	commands.cancel_building_requested.connect(func(building_id: int) -> void:
		simulation.submit(CancelBuildingCommand.new(PLAYER, building_id)))
	commands.research_requested.connect(func(building_id: int, tech_id: StringName) -> void:
		simulation.submit(ResearchCommand.new(PLAYER, building_id, tech_id)))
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
	flush_events()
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


## Spawns `count` test villagers on the free cells nearest to `near` (at most
## the free population room when `respect_population`).
func spawn_villagers(near: Vector2i, count: int, respect_population: bool = false) -> Array[Entity]:
	var start: Vector2i = nearest_walkable(near)
	var spawned: Array[Entity] = simulation.spawn_units(VILLAGER, PLAYER, start, count, respect_population)
	Log.info(LOG_CATEGORY, "spawned %d villagers near %s (%d units)" % [spawned.size(), start, simulation.world.entity_count()])
	return spawned


func spawn_villagers_at_view_centre(count: int) -> void:
	var centre: Vector2 = _world_view.get_camera().get_screen_center_position()
	var spawned: Array[Entity] = spawn_villagers(IsoMath.iso_to_cell(centre), count,
		not _hud.world_debug_panel.ignores_population())
	if spawned.size() < count:
		_hud.show_message(tr("REJECT_population_cap"))


## Debug: a mixed army of `count` units (ARMY in turn) for the player or the
## enemy (ENEMY_OFFSET cells east), ignoring the population cap.
func spawn_army(near: Vector2i, count: int, player_id: int) -> Array[Entity]:
	if simulation.world.get_player(player_id) == null:
		simulation.add_player(player_id)
		_set_civilization(player_id, map_request.enemy_civ if player_id == ENEMY else map_request.player_civ)
	var spawned: Array[Entity] = []
	var start: Vector2i = nearest_walkable(near)
	for index: int in count:
		spawned.append_array(simulation.spawn_units(ARMY[index % ARMY.size()], player_id, start, 1))
	Log.info(LOG_CATEGORY, "spawned an army of %d for player %d near %s" % [spawned.size(), player_id, start])
	return spawned


func spawn_army_at_view_centre(count: int, enemy: bool) -> void:
	var centre: Vector2i = IsoMath.iso_to_cell(_world_view.get_camera().get_screen_center_position())
	spawn_army(centre + (ENEMY_OFFSET if enemy else Vector2i.ZERO), count, ENEMY if enemy else PLAYER)


## Debug: DEBUG_RESOURCES of every resource for the player.
func add_debug_resources() -> void:
	var player: PlayerState = simulation.world.get_player(PLAYER)
	if player == null:
		return
	for resource_type: StringName in ResourceStock.TYPES:
		player.stock.add(resource_type, DEBUG_RESOURCES)
	_hud.resource_bar.refresh()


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
	var world: World = simulation.world
	setup = MatchSetup.new(world, map_request.rng_seed)
	var focus: Vector2 = IsoMath.cell_to_iso(nearest_walkable(world_map.get_size() / 2))
	if setup.set_up_player(PLAYER, world_map.get_size() / 2):
		focus = IsoMath.logic_to_iso(setup.town_center.centre())
	else:
		Log.warning(LOG_CATEGORY, "no site for a town centre on %s; villagers only" % map_request.describe())
		setup = null
		simulation.add_player(PLAYER)
		spawn_villagers(world_map.get_size() / 2, world.rules.start_villagers)
	_set_civilization(PLAYER, map_request.player_civ)
	_world_view.bind_world(world, PLAYER)
	_selection.setup(_world_view, world, simulation.commands, _picker)
	_hud.selection_panel.set_world(world)
	_hud.command_panel.set_world(world, PLAYER)
	_hud.resource_bar.set_player(world.get_player(PLAYER), world)
	_hud.tech_tree_panel.set_world(world, PLAYER)
	_hud.cell_info_panel.set_world(world)
	_world_view.get_camera().center_on(focus)


func flush_events() -> void:
	for event: Dictionary in simulation.world.drain_events():
		var type: StringName = event["type"]
		var player: int = _event_player(event)
		_world_view.handle_event(event)
		if type == &"command_rejected" and player == PLAYER:
			_hud.show_message(tr("REJECT_" + str(event.get("reason", ""))))
		elif NAMED_EVENTS.has(type) and player == PLAYER:
			_hud.show_message(tr("EVENT_" + String(type).to_upper()) % _event_subject(event))
		elif MESSAGE_EVENTS.has(type) and player == PLAYER:
			var reason: String = str(event.get("reason", ""))
			_hud.show_message(tr("EVENT_" + String(type).to_upper() + ("_" + reason.to_upper() if not reason.is_empty() else "")))
		if type == &"unit_stuck" or type == &"command_rejected":
			Log.debug(LOG_CATEGORY, "simulation event %s" % event)


func _event_subject(event: Dictionary) -> String:
	var world: World = simulation.world
	if event["type"] == &"age_reached":
		var age: int = event["age"]
		return TechTexts.age_name(age)
	if event["type"] == &"plundered":
		var loot_data: Dictionary = event["loot"]
		var loot: Dictionary[StringName, int] = ResourceStock.amounts_from_dict(loot_data)
		return CommandPanel.cost_text(loot)
	return TechTexts.item_name(world, PLAYER, StringName(str(event.get("tech", ""))))


## Gives `player_id` its civilization (the opponent's is applied when it first appears).
func _set_civilization(player_id: int, civ_id: StringName) -> void:
	if not simulation.world.set_civilization(player_id, civ_id):
		Log.warning(LOG_CATEGORY, "unknown civilization '%s' for player %d; none" % [civ_id, player_id])
		return
	Log.info(LOG_CATEGORY, "player %d plays %s" % [player_id, civ_id if not civ_id.is_empty() else &"no civilization"])


## Player concerned by an event: its "player", else its "owner", else the
## owner of its building (production events), else the local player.
func _event_player(event: Dictionary) -> int:
	if event.has("player"):
		var player: int = event["player"]
		return player
	if event.has("owner"):
		var owner_id: int = event["owner"]
		return owner_id
	var building_id: int = event.get("building", 0)
	var building: Building = simulation.world.get_building(building_id)
	return building.owner if building != null else PLAYER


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
	_hud.resource_bar.refresh()
	_hud.command_panel.refresh()


func _on_selection_changed() -> void:
	var ids: PackedInt32Array = _selection.model.get_ids()
	_hud.selection_panel.show_selection(ids, _selection.model.get_building())
	_hud.command_panel.show_selection(ids, _selection.model.get_building())
	_world_view.set_combat_selection(ids, _selection.model.get_building())


func _on_build_requested(building_id: StringName) -> void:
	if not _selection.begin_placement(building_id):
		_hud.show_message(tr("REJECT_no_workers"))


func _apply_camera_settings() -> void:
	var camera: WorldCamera = _world_view.get_camera()
	camera.edge_scroll_enabled = Settings.data.get_edge_scroll_enabled()
	camera.pan_speed = Settings.data.get_camera_pan_speed()
