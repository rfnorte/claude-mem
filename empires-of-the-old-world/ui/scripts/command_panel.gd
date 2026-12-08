class_name CommandPanel
extends PanelContainer
## Command grid of the selection (ECONOMY.md §11, COMBAT.md §8, F8): 5×3 slots
## with hotkeys (Q W E R T / A S D F G / Z X C V B), pictures and parchment
## tooltips (cost, description, why it is disabled). Villagers: Build (opens the
## page of buildings, Back in the last slot), Gather, Move, Retreat, Attack and
## Stop; other units: the military orders Move, Retreat, Attack and Stop. An own
## unfinished building: Cancel (with the refund). An own production building:
## one slot per unit it trains and per technology it researches (F6: its
## player's tree, costs and times; later ages disabled with the reason) and, above
## the grid, its queue (the first with its progress; click cancels, full refund).
## Emits requests only; the session turns them into orders.

signal build_requested(building_id: StringName)
signal gather_requested
signal stop_requested
signal cancel_building_requested(building_id: int)
signal retreat_requested
signal train_requested(building_id: int, unit_id: StringName)
signal cancel_train_requested(building_id: int, slot: int)
signal research_requested(building_id: int, tech_id: StringName)
signal move_requested
signal attack_requested
## A disabled order was clicked or its hotkey pressed (F8): `why` it cannot be used.
signal order_denied(why: String)

const COLUMNS: int = 5
const HOTKEYS: Array[Key] = [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_A, KEY_S, KEY_D, KEY_F, KEY_G,
	KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B]
const LAST_SLOT: int = 14
## Slot of each unit order (same place for villagers and soldiers).
const SLOT_BUILD: int = 0
const SLOT_GATHER: int = 1
const SLOT_MOVE: int = 2
const SLOT_RETREAT: int = 3
const SLOT_ATTACK: int = 5
const SLOT_STOP: int = 6

var _world: World = null
var _player: int = 1
var _unit_ids: PackedInt32Array = PackedInt32Array()
var _building_id: int = 0
var _show_buildings: bool = false
var _slots: Array[SlotButton] = []
var _queue_row: HBoxContainer = HBoxContainer.new()
## Building id -> its slot on the build page (tests and affordability refresh).
var _build_buttons: Dictionary[StringName, Button] = {}
var _train_buttons: Dictionary[StringName, Button] = {}
var _research_buttons: Dictionary[StringName, Button] = {}
var _queue_buttons: Array[Button] = []
var _queue_signature: String = ""


func _ready() -> void:
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	add_child(rows)
	_queue_row.add_theme_constant_override(&"separation", 2)
	rows.add_child(_queue_row)
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 2)
	grid.add_theme_constant_override(&"v_separation", 2)
	rows.add_child(grid)
	for index: int in HOTKEYS.size():
		var slot: SlotButton = SlotButton.new()
		slot.pressed.connect(_on_slot_pressed.bind(index))
		slot.denied.connect(order_denied.emit)
		grid.add_child(slot)
		_slots.append(slot)
	_rebuild()


func _shortcut_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not is_visible_in_tree() or key == null or not key.pressed or key.echo or key.ctrl_pressed or key.alt_pressed:
		return
	var index: int = HOTKEYS.find(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	if index < 0 or not _slots[index].has_meta(&"action"):
		return
	if _slots[index].disabled:
		_slots[index].deny()
	else:
		_on_slot_pressed(index)
	get_viewport().set_input_as_handled()


func set_world(world: World, player: int) -> void:
	_world = world
	_player = player
	show_selection(PackedInt32Array(), 0)


func show_selection(unit_ids: PackedInt32Array, building_id: int) -> void:
	_unit_ids = unit_ids
	_building_id = building_id
	_show_buildings = false
	_rebuild()


## Updates affordability, reasons and the queue (stock changes every tick).
func refresh() -> void:
	if not visible or _world == null:
		return
	var player: PlayerState = _world.get_player(_player)
	for building_id: StringName in _build_buttons:
		var def: BuildingDef = _world.building_def_for(_player, building_id)
		var reason: String = _why_not(player, def.cost, TechTexts.building_reason(_world, _player, building_id), "")
		var slot: SlotButton = _build_buttons[building_id]
		slot.disabled = player == null or not reason.is_empty()
		slot.describe(tr(def.name_key), def.cost, "", reason)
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


func get_build_button(building_id: StringName) -> Button:
	return _build_buttons.get(building_id, null)


func get_slot(index: int) -> SlotButton:
	return _slots[index]


func toggle_build_list() -> void:
	_show_buildings = not _show_buildings
	_rebuild()


## Names of the slots in use, in grid order (tests).
func get_button_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for slot: SlotButton in _slots:
		if slot.has_meta(&"action"):
			texts.append(slot.title)
	return texts


func _rebuild() -> void:
	if _slots.is_empty():
		return
	_build_buttons.clear()
	_train_buttons.clear()
	_research_buttons.clear()
	_queue_signature = ""
	for slot: SlotButton in _slots:
		_clear_slot(slot)
	_clear_queue()
	var units: bool = _world != null and not _world.owned_units(_player, _unit_ids).is_empty()
	var building: Building = _own_unfinished_building()
	var producer: Building = _own_producer()
	visible = _world != null and (units or building != null or producer != null)
	if units and _has_workers() and _show_buildings:
		_add_build_page()
	elif units:
		_add_unit_orders(_has_workers())
	elif building != null:
		var refund: Dictionary[StringName, int] = building.refund()
		var slot: SlotButton = _set_slot(LAST_SLOT, &"cancel", 2, cancel_building_requested.emit.bind(building.id))
		slot.describe(tr("COMMAND_CANCEL_BUILDING") % CommandPanel.cost_text(refund), {}, tr("COMMAND_CANCEL_REFUND"))
	elif producer != null:
		_add_production(producer)
	refresh()


func _add_unit_orders(workers: bool) -> void:
	if workers:
		_set_slot(SLOT_BUILD, &"build", 2, toggle_build_list).describe(tr("COMMAND_BUILD"), {}, tr("COMMAND_BUILD_HINT"))
		_set_slot(SLOT_GATHER, &"gather", 2, gather_requested.emit).describe(tr("COMMAND_GATHER"), {}, tr("COMMAND_GATHER_HINT"))
	_set_slot(SLOT_MOVE, &"move", 2, move_requested.emit).describe(tr("COMMAND_MOVE"), {}, tr("COMMAND_MOVE_HINT"))
	_set_slot(SLOT_RETREAT, &"retreat", 2, retreat_requested.emit).describe(tr("COMMAND_RETREAT"), {}, tr("COMMAND_RETREAT_HINT"))
	_set_slot(SLOT_ATTACK, &"attack", 2, attack_requested.emit).describe(tr("COMMAND_ATTACK"), {}, tr("COMMAND_ATTACK_HINT"))
	_set_slot(SLOT_STOP, &"stop", 2, stop_requested.emit).describe(tr("COMMAND_STOP"), {}, tr("COMMAND_STOP_HINT"))


func _add_build_page() -> void:
	var defs: Array[BuildingDef] = buildable_defs(_world, _player)
	var architecture: StringName = TechTexts.architecture_of(_world, _player)
	for index: int in mini(defs.size(), LAST_SLOT):
		var def: BuildingDef = _world.building_def_for(_player, defs[index].id)
		var slot: SlotButton = _set_slot(index, &"", 1, build_requested.emit.bind(def.id))
		slot.set_picture(UIAtlas.building_portrait(def.id, architecture))
		slot.badge = UIAtlas.icon(def.icon) if not def.icon.is_empty() else null
		_build_buttons[def.id] = slot
	_set_slot(LAST_SLOT, &"cancel", 2, toggle_build_list).describe(tr("COMMAND_BACK"))


func _add_production(building: Building) -> void:
	var index: int = 0
	for unit_id: StringName in TechTree.trainable_at(_world, building):
		if index >= HOTKEYS.size():
			break
		var def: UnitDef = _world.unit_def_for(_player, unit_id)
		var slot: SlotButton = _set_slot(index, &"", 1, train_requested.emit.bind(building.id, unit_id))
		slot.set_picture(UIAtlas.unit_portrait(def.visual_id), 1, TeamColours.material_for(_player))
		_train_buttons[unit_id] = slot
		index += 1
	for tech_id: StringName in TechTree.researchable_at(_world, building):
		if index >= HOTKEYS.size():
			break
		var tech: TechDef = _world.tech_def_for(_player, tech_id)
		_research_buttons[tech_id] = _set_slot(index, TechTexts.tech_icon(tech), 2, research_requested.emit.bind(building.id, tech_id))
		if tech is AgeDef:
			(_research_buttons[tech_id] as SlotButton).count = (tech as AgeDef).age_reached  # the ages share an icon
		index += 1
	for slot_index: int in building.queue.size():
		var queued: SlotButton = SlotButton.new()
		queued.pressed.connect(cancel_train_requested.emit.bind(building.id, slot_index))
		_queue_row.add_child(queued)
		_queue_buttons.append(queued)
	_queue_row.visible = not building.queue.is_empty()
	_queue_signature = _signature(building)


func _refresh_production(building: Building, player: PlayerState) -> void:
	var full: bool = building.queue.size() >= _world.rules.production_queue_max
	var full_reason: String = tr("REJECT_queue_full") if full else ""
	for unit_id: StringName in _train_buttons:
		var def: UnitDef = _world.unit_def_for(_player, unit_id)
		var reason: String = _why_not(player, def.cost, TechTexts.unit_reason(_world, _player, def.line_id()), full_reason)
		var slot: SlotButton = _train_buttons[unit_id]
		slot.disabled = player == null or not reason.is_empty()
		slot.describe(tr(def.name_key), def.cost, _time_text(def.train_time, building), reason)
		slot.count = building.queue.count(unit_id) if building.queue.count(unit_id) > 1 else 0
	for tech_id: StringName in _research_buttons:
		var tech: TechDef = _world.tech_def_for(_player, tech_id)
		var reason: String = _why_not(player, tech.cost, TechTexts.tech_reason(_world, _player, tech_id), full_reason)
		var slot: SlotButton = _research_buttons[tech_id]
		slot.disabled = player == null or not reason.is_empty()
		var details: String = "%s\n%s" % [tr(tech.description_key), _time_text(tech.research_time, building)]
		slot.describe(tr(tech.name_key), tech.cost, details, reason)
	for slot_index: int in _queue_buttons.size():
		_show_queued(_queue_buttons[slot_index] as SlotButton, building, slot_index)


## Why an item cannot be ordered now: its own reason, else a full queue, else
## the price ("" when it can).
func _why_not(player: PlayerState, price: Dictionary[StringName, int], reason: String, full_reason: String) -> String:
	if not reason.is_empty():
		return reason
	if not full_reason.is_empty():
		return full_reason
	if player != null and not player.stock.can_afford(price):
		return tr("REJECT_not_enough_resources")
	return ""


func _show_queued(slot: SlotButton, building: Building, slot_index: int) -> void:
	var item_id: StringName = building.queue[slot_index]
	if _world.tech_defs.has_id(item_id):
		slot.set_picture(UIAtlas.icon(TechTexts.tech_icon(_world.tech_def_for(_player, item_id))), 2)
	else:
		var unit: UnitDef = _world.unit_def_for(_player, item_id)
		slot.set_picture(UIAtlas.unit_portrait(unit.visual_id), 1, TeamColours.material_for(_player))
	var needed: int = TechTexts.queue_ticks(_world, building, item_id)
	slot.progress = minf(1.0, float(building.train_ticks) / maxi(needed, 1)) if slot_index == 0 else -1.0
	slot.describe(TechTexts.item_name(_world, _player, item_id), {}, tr("COMMAND_CANCEL_TRAIN"))


func _time_text(seconds: float, building: Building) -> String:
	return tr("HUD_TIME_SECONDS") % roundi(seconds / maxf(building.def.work_rate, 0.01))


## Changes when the slots to show change: the queue, the age, the research done.
func _signature(building: Building) -> String:
	var player: PlayerState = _world.get_player(_player)
	var progress: String = "%d/%d" % [player.age, player.researched.size()] if player != null else ""
	return "%d:%s:%s" % [building.id, ",".join(PackedStringArray(building.queue)), progress]


func _set_slot(index: int, icon_id: StringName, factor: int, action: Callable) -> SlotButton:
	var slot: SlotButton = _slots[index]
	slot.set_meta(&"action", action)
	slot.disabled = false
	slot.hotkey = HOTKEYS[index]
	slot.modulate = Color.WHITE
	if not icon_id.is_empty():
		slot.set_picture(UIAtlas.icon(icon_id), factor)
	return slot


func _clear_slot(slot: SlotButton) -> void:
	if slot.has_meta(&"action"):
		slot.remove_meta(&"action")
	slot.set_picture(null)
	slot.describe("")
	slot.tooltip_text = ""
	slot.hotkey = KEY_NONE
	slot.progress = -1.0
	slot.count = 0
	slot.badge = null
	slot.disabled = true
	slot.modulate = Color(1, 1, 1, 0.45)


func _clear_queue() -> void:
	for child: Node in _queue_row.get_children():
		_queue_row.remove_child(child)
		child.queue_free()
	_queue_buttons.clear()
	_queue_row.visible = false


func _on_slot_pressed(index: int) -> void:
	var action: Callable = _slots[index].get_meta(&"action", Callable())
	if action.is_valid():
		action.call()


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
