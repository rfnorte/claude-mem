class_name CommandPanel
extends PanelContainer
## Command grid of the selection (ECONOMY.md §11, COMBAT.md §8). Villagers: Build
## (opens the list of buildings with their cost; unaffordable ones are
## disabled), Gather (then click a resource), Stop and Retreat. Other units:
## Stop and Retreat. An own unfinished building: Cancel (shows the refund).
## An own production building: one button per unit it trains (cost and time;
## disabled when unaffordable or the queue is full) and its queue, the first
## with its progress; clicking a queued unit cancels it (full refund).
## F6: buttons follow the player's tech tree (TechTree): the latest upgrade of
## each line, the player's own costs and times (civilization, technologies,
## work rate), buildings and units of a later age disabled with the reason;
## a building that researches shows one button per technology (and the age
## advance at the village hall) with what is missing; the queue holds both.
## Emits requests only; the session turns them into orders.

signal build_requested(building_id: StringName)
signal gather_requested
signal stop_requested
signal cancel_building_requested(building_id: int)
signal retreat_requested
signal train_requested(building_id: int, unit_id: StringName)
signal cancel_train_requested(building_id: int, slot: int)
signal research_requested(building_id: int, tech_id: StringName)

var _world: World = null
var _player: int = 1
var _unit_ids: PackedInt32Array = PackedInt32Array()
var _building_id: int = 0
var _show_buildings: bool = false
var _rows: VBoxContainer = null
var _title: Label = null
## Building id -> its button in the build list (for tests and affordability refresh).
var _build_buttons: Dictionary[StringName, Button] = {}
## Unit id -> its train button; queued units in order (first shows progress).
var _train_buttons: Dictionary[StringName, Button] = {}
## Technology id -> its research button.
var _research_buttons: Dictionary[StringName, Button] = {}
var _queue_buttons: Array[Button] = []
var _queue_signature: String = ""


func _ready() -> void:
	custom_minimum_size = Vector2(320, 0)
	_rows = VBoxContainer.new()
	add_child(_rows)
	_rebuild()


func set_world(world: World, player: int) -> void:
	_world = world
	_player = player
	show_selection(PackedInt32Array(), 0)


func show_selection(unit_ids: PackedInt32Array, building_id: int) -> void:
	_unit_ids = unit_ids
	_building_id = building_id
	_show_buildings = false
	_rebuild()


## Updates affordability and the cancel refund (stock changes every tick).
func refresh() -> void:
	if not visible or _world == null:
		return
	var player: PlayerState = _world.get_player(_player)
	for building_id: StringName in _build_buttons:
		var def: BuildingDef = _world.building_def_for(_player, building_id)
		var reason: String = TechTexts.building_reason(_world, _player, building_id)
		_build_buttons[building_id].disabled = player == null or not reason.is_empty() or not player.stock.can_afford(def.cost)
		_build_buttons[building_id].tooltip_text = reason
	var building: Building = _world.get_building(_building_id)
	if building != null and building.complete and (_queue_signature.is_empty() or _queue_signature != _signature(building)):
		_rebuild()
		return
	if building != null and (_train_buttons.size() > 0 or _research_buttons.size() > 0):
		_refresh_production(building, player)


func get_train_button(unit_id: StringName) -> Button:
	return _train_buttons.get(unit_id, null)


func get_research_button(tech_id: StringName) -> Button:
	return _research_buttons.get(tech_id, null)


func get_queue_buttons() -> Array[Button]:
	return _queue_buttons


func toggle_build_list() -> void:
	_show_buildings = not _show_buildings
	_rebuild()


func get_build_button(building_id: StringName) -> Button:
	return _build_buttons.get(building_id, null)


## Text of every visible button, in order (tests).
func get_button_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for child: Node in _rows.get_children():
		_collect_texts(child, texts)
	return texts


func _collect_texts(node: Node, texts: PackedStringArray) -> void:
	var button: Button = node as Button
	if button != null:
		texts.append(button.text)
	for child: Node in node.get_children():
		_collect_texts(child, texts)


func _rebuild() -> void:
	if _rows == null:
		return
	for child: Node in _rows.get_children():
		child.free()
	_build_buttons.clear()
	_train_buttons.clear()
	_research_buttons.clear()
	_queue_buttons.clear()
	_queue_signature = ""
	_title = Label.new()
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.text = tr("COMMANDS_TITLE")
	_rows.add_child(_title)
	var units: bool = _world != null and not _world.owned_units(_player, _unit_ids).is_empty()
	var workers: bool = _has_workers()
	var building: Building = _own_unfinished_building()
	var producer: Building = _own_producer()
	visible = _world != null and (units or building != null or producer != null)
	if workers:
		_add_worker_commands()
	elif units:
		var row: HBoxContainer = HBoxContainer.new()
		_rows.add_child(row)
		_add_button(tr("COMMAND_STOP"), stop_requested.emit, row)
		_add_button(tr("COMMAND_RETREAT"), retreat_requested.emit, row)
	elif building != null:
		var refund: Dictionary[StringName, int] = building.refund()
		_add_button(tr("COMMAND_CANCEL_BUILDING") % CommandPanel.cost_text(refund), cancel_building_requested.emit.bind(building.id))
	elif producer != null:
		_add_production(producer)
	refresh()


func _add_worker_commands() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	_rows.add_child(row)
	_add_button(tr("COMMAND_BUILD"), toggle_build_list, row)
	_add_button(tr("COMMAND_GATHER"), gather_requested.emit, row)
	_add_button(tr("COMMAND_STOP"), stop_requested.emit, row)
	_add_button(tr("COMMAND_RETREAT"), retreat_requested.emit, row)
	if not _show_buildings:
		return
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	_rows.add_child(grid)
	for base: BuildingDef in buildable_defs(_world, _player):
		var def: BuildingDef = _world.building_def_for(_player, base.id)
		var text: String = "%s\n%s" % [tr(def.name_key), CommandPanel.cost_text(def.cost)]
		_build_buttons[def.id] = _add_button(text, build_requested.emit.bind(def.id), grid)


func _add_production(building: Building) -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	_rows.add_child(grid)
	for unit_id: StringName in TechTree.trainable_at(_world, building):
		var def: UnitDef = _world.unit_def_for(_player, unit_id)
		var text: String = "%s\n%s" % [tr(def.name_key), TechTexts.cost_and_time(def.cost, def.train_time, building.def.work_rate)]
		_train_buttons[unit_id] = _add_button(text, train_requested.emit.bind(building.id, unit_id), grid)
	var techs: Array[StringName] = TechTree.researchable_at(_world, building)
	if not techs.is_empty():
		var research_grid: GridContainer = GridContainer.new()
		research_grid.columns = 2
		_rows.add_child(research_grid)
		for tech_id: StringName in techs:
			var tech: TechDef = _world.tech_def_for(_player, tech_id)
			var text: String = "%s\n%s" % [tr(tech.name_key), TechTexts.cost_and_time(tech.cost, tech.research_time, building.def.work_rate)]
			_research_buttons[tech_id] = _add_button(text, research_requested.emit.bind(building.id, tech_id), research_grid)
	var queue_title: Label = Label.new()
	queue_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	queue_title.text = tr("PRODUCTION_QUEUE") % [building.queue.size(), _world.rules.production_queue_max]
	_rows.add_child(queue_title)
	var queue_row: HBoxContainer = HBoxContainer.new()
	_rows.add_child(queue_row)
	for slot: int in building.queue.size():
		_queue_buttons.append(_add_button("", cancel_train_requested.emit.bind(building.id, slot), queue_row))
	_queue_signature = _signature(building)


func _refresh_production(building: Building, player: PlayerState) -> void:
	var full: bool = building.queue.size() >= _world.rules.production_queue_max
	for unit_id: StringName in _train_buttons:
		var def: UnitDef = _world.unit_def_for(_player, unit_id)
		var reason: String = TechTexts.unit_reason(_world, _player, def.line_id())
		_train_buttons[unit_id].disabled = full or not reason.is_empty() or player == null or not player.stock.can_afford(def.cost)
		_train_buttons[unit_id].tooltip_text = reason
	for tech_id: StringName in _research_buttons:
		var tech: TechDef = _world.tech_def_for(_player, tech_id)
		var reason: String = TechTexts.tech_reason(_world, _player, tech_id)
		_research_buttons[tech_id].disabled = full or not reason.is_empty() or player == null or not player.stock.can_afford(tech.cost)
		_research_buttons[tech_id].tooltip_text = "%s\n%s" % [tr(tech.description_key), reason] if not reason.is_empty() \
			else tr(tech.description_key)
	for slot: int in _queue_buttons.size():
		var text: String = TechTexts.item_name(_world, _player, building.queue[slot])
		if slot == 0:
			var needed: int = TechTexts.queue_ticks(_world, building, building.queue[0])
			text += " %d%%" % mini(100, building.train_ticks * 100 / maxi(needed, 1))
		_queue_buttons[slot].text = text
		_queue_buttons[slot].tooltip_text = tr("COMMAND_CANCEL_TRAIN")


## Changes when the buttons to show change: the queue, the age, the research done.
func _signature(building: Building) -> String:
	var player: PlayerState = _world.get_player(_player)
	var progress: String = "%d/%d" % [player.age, player.researched.size()] if player != null else ""
	return "%d:%s:%s" % [building.id, ",".join(PackedStringArray(building.queue)), progress]


func _add_button(text: String, action: Callable, parent: Control = null) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	(parent if parent != null else _rows).add_child(button)
	return button


func _has_workers() -> bool:
	if _world == null:
		return false
	for entity: Entity in _world.owned_units(_player, _unit_ids):
		if entity.def.can_build:
			return true
	return false


func _own_unfinished_building() -> Building:
	if _world == null:
		return null
	var building: Building = _world.get_building(_building_id)
	return building if building != null and building.owner == _player and not building.complete else null


func _own_producer() -> Building:
	if _world == null:
		return null
	var building: Building = _world.get_building(_building_id)
	return building if building != null and building.owner == _player and building.complete \
		and (not building.def.trains.is_empty() or not building.def.researches.is_empty()) else null


## Buildable defs in menu order (then id); with a player, only those its tree
## can ever have (not other civilizations' nor its gaps; later ages included).
static func buildable_defs(world: World, player_id: int = 0) -> Array[BuildingDef]:
	var defs: Array[BuildingDef] = []
	for object_id: StringName in world.map.obstacle_defs.ids():
		var def: BuildingDef = world.map.obstacle_defs.get_by_id(object_id) as BuildingDef
		if def == null or not def.player_buildable:
			continue
		var status: StringName = TechTree.building_status(world, player_id, def.id) if player_id > 0 else TechTree.OK
		if status == TechTree.OK or status == TechTree.AGE:
			defs.append(def)
	defs.sort_custom(func(a: BuildingDef, b: BuildingDef) -> bool:
		return a.menu_order < b.menu_order or (a.menu_order == b.menu_order and String(a.id) < String(b.id)))
	return defs


## "60 W · 100 S" with the resource initials translated.
static func cost_text(cost: Dictionary[StringName, int]) -> String:
	var parts: PackedStringArray = []
	for resource_type: StringName in ResourceStock.TYPES:
		if cost.get(resource_type, 0) > 0:
			parts.append("%d %s" % [cost[resource_type], TranslationServer.translate("RESOURCE_SHORT_" + String(resource_type).to_upper())])
	return " · ".join(parts) if not parts.is_empty() else "—"
