class_name SelectionPanel
extends PanelContainer
## Shows the current selection (F8 layout): one unit or building as its
## portrait, name, hit-point bar, stat chips (attack, armour, range, speed, load;
## for buildings armour, population, resources accepted or left) and a status
## line (state and task, or construction stage); a group as a grid of portraits
## with their hit points (click one to select only it). The full details of
## earlier phases (id, cell, destination, bonuses, target...) are the portrait's
## tooltip and get_details_text(). Reads the World; the session refreshes it when
## the selection changes and a few times per second.

## Emitted when a portrait of a group is clicked.
signal unit_focus_requested(unit_id: int)

const GROUP_COLUMNS: int = 8
const GROUP_SLOTS: int = 16
const PORTRAIT_FACTOR: int = 2
const LOW_HP: float = 0.35

var _world: World = null
var _ids: PackedInt32Array = PackedInt32Array()
var _building_id: int = 0
var _single: HBoxContainer = HBoxContainer.new()
var _portrait_frame: PanelContainer = PanelContainer.new()
var _portrait: PixelPicture = PixelPicture.new()
var _name_label: Label = Label.new()
var _hp_bar: ProgressBar = ProgressBar.new()
var _hp_label: Label = Label.new()
var _chips: HBoxContainer = HBoxContainer.new()
var _chip_signature: Array[Array] = []
var _status_label: Label = Label.new()
var _progress_bar: ProgressBar = ProgressBar.new()
var _group: VBoxContainer = VBoxContainer.new()
var _group_title: Label = Label.new()
var _group_grid: GridContainer = GridContainer.new()
var _group_slots: Array[SlotButton] = []


func _init() -> void:
	custom_minimum_size = Vector2(330, 0)
	var stack: VBoxContainer = VBoxContainer.new()
	add_child(stack)
	stack.add_child(_single)
	stack.add_child(_group)
	_build_single()
	_build_group()


func _build_single() -> void:
	_single.add_theme_constant_override(&"separation", 6)
	_portrait_frame.theme_type_variation = UIThemeBuilder.INSET_PANEL
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_portrait.factor = PORTRAIT_FACTOR
	_portrait_frame.add_child(_portrait)
	_single.add_child(_portrait_frame)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override(&"separation", 3)
	_name_label.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	_name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	info.add_child(_name_label)
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 12)
	_hp_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_bar.add_child(_hp_label)
	info.add_child(_hp_bar)
	_progress_bar.theme_type_variation = UIThemeBuilder.BLUE_BAR
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 6)
	info.add_child(_progress_bar)
	_chips.add_theme_constant_override(&"separation", 8)
	info.add_child(_chips)
	_status_label.theme_type_variation = UIThemeBuilder.DIM_LABEL
	_status_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_status_label.clip_text = true
	info.add_child(_status_label)
	_single.add_child(info)


func _build_group() -> void:
	_group_title.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	_group_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_group.add_child(_group_title)
	_group_grid.columns = GROUP_COLUMNS
	_group_grid.add_theme_constant_override(&"h_separation", 2)
	_group_grid.add_theme_constant_override(&"v_separation", 2)
	_group.add_child(_group_grid)
	for index: int in GROUP_SLOTS:
		var slot: SlotButton = SlotButton.new()
		slot.progress_colour = UISkin.INK_GREEN
		slot.pressed.connect(_on_group_slot_pressed.bind(index))
		_group_grid.add_child(slot)
		_group_slots.append(slot)


func set_world(world: World) -> void:
	_world = world
	show_selection(PackedInt32Array())


func show_selection(unit_ids: PackedInt32Array, building_id: int = 0) -> void:
	var changed: bool = unit_ids != _ids or building_id != _building_id
	_ids = unit_ids
	_building_id = building_id
	refresh()
	if changed and visible and _portrait_frame.is_visible_in_tree():
		UIAnim.pop(_portrait_frame, 0.15)


func refresh() -> void:
	var building: Building = _world.get_building(_building_id) if _world != null else null
	visible = _world != null and (not _ids.is_empty() or building != null)
	if not visible:
		return
	_group.visible = _ids.size() > 1
	_single.visible = not _group.visible
	if _group.visible:
		_show_group()
	elif _ids.is_empty():
		_show_building(building)
	else:
		_show_unit(_world.get_entity(_ids[0]))
	if _single.visible:  # the group view has no portrait (its title carries the group's text)
		_portrait_frame.tooltip_text = get_details_text()


## Title of the panel: the building's or unit's name, or the group size.
func get_title() -> String:
	if _group.visible:
		return _group_title.text
	return _name_label.text


func _show_unit(entity: Entity) -> void:
	if entity == null:
		return
	var def: UnitDef = entity.def
	_portrait.texture = UIAtlas.unit_portrait(def.visual_id)
	_portrait.material = TeamColours.material_for(entity.owner)
	_name_label.text = tr(def.name_key)
	_set_hp(entity.hp, def.max_hp)
	_progress_bar.visible = false
	var chips: Array[Array] = []
	var boost: Combat = entity.combat
	if def.can_attack():
		var attack: String = str(maxi(def.attack_melee, def.attack_pierce))
		if boost.boost_attack > 0 and def.attack_melee > 0:
			attack += "+%d" % boost.boost_attack
		chips.append([&"arrow" if def.is_ranged() else &"sword", attack, "SELECTION_CHIP_ATTACK"])
	chips.append([&"shield", "%d/%d" % [def.armor_melee, def.armor_pierce], "SELECTION_CHIP_ARMOR"])
	if def.is_ranged():
		var reach: String = "%.0f" % def.attack_range + ("+%.0f" % boost.boost_range if boost.boost_range > 0.0 else "")
		chips.append([&"range", reach, "SELECTION_CHIP_RANGE"])
	chips.append([&"speed", "%.1f" % (def.speed * (1.0 + boost.boost_speed)), "SELECTION_CHIP_SPEED"])
	if def.has_support():
		var aura: String = "+%d" % def.aura_attack if def.aura_attack > 0 else "+%d%%" % roundi(def.aura_speed * 100.0)
		chips.append([&"banner", aura, "SELECTION_CHIP_AURA"])
	if def.carry_capacity > 0:
		var carried: StringName = entity.work.carry_type if entity.work.carry_amount > 0 else &"carry"
		chips.append([carried, "%d/%d" % [entity.work.carry_amount, def.carry_capacity], "SELECTION_CHIP_CARRY"])
	_set_chips(chips)
	var state: String = tr("UNIT_STATE_" + Entity.STATE_NAMES[entity.state].to_upper())
	var task: String = tr("WORK_TASK_" + Work.TASK_NAMES[entity.work.task].to_upper()) if entity.work.task != 0 else ""
	_status_label.text = state if task.is_empty() else "%s · %s" % [state, task]


func _show_building(building: Building) -> void:
	if building == null:
		return
	var def: BuildingDef = building.def
	_portrait.texture = UIAtlas.building_portrait(def.id, TechTexts.architecture_of(_world, building.owner))
	_portrait.material = null
	_name_label.text = tr(def.name_key)
	_set_hp(building.hp(), def.max_hp)
	_progress_bar.visible = not building.complete
	_progress_bar.value = building.progress * 100.0
	var chips: Array[Array] = [[&"shield", "%d/%d" % [def.armor_melee, def.armor_pierce], "SELECTION_CHIP_ARMOR"]]
	if def.population > 0:
		chips.append([&"population", "+%d" % def.population, "SELECTION_CHIP_POPULATION"])
	for resource_type: StringName in def.dropoff_types:
		chips.append([resource_type, "", "SELECTION_CHIP_DROPOFF"])
	if def.is_resource():
		chips.append([def.resource_type, str(_world.resource_left(building.id)), "SELECTION_CHIP_LEFT"])
	_set_chips(chips)
	var stage_key: String = "BUILDING_STAGE_" + Building.STAGE_NAMES[building.stage()].to_upper()
	_status_label.text = tr(stage_key) if not building.complete else (tr("SELECTION_QUEUE") % building.queue.size() \
		if not building.queue.is_empty() else "")


func _show_group() -> void:
	_group_title.text = tr("SELECTION_COUNT") % _ids.size()
	_group_title.tooltip_text = group_text(_world, _ids)
	for index: int in GROUP_SLOTS:
		var slot: SlotButton = _group_slots[index]
		var entity: Entity = _world.get_entity(_ids[index]) if index < _ids.size() else null
		slot.visible = entity != null
		if entity == null:
			continue
		slot.set_picture(UIAtlas.unit_portrait(entity.def.visual_id), 1, TeamColours.material_for(entity.owner))
		slot.progress = float(entity.hp) / maxi(entity.def.max_hp, 1)
		slot.progress_colour = UISkin.INK_GREEN if slot.progress > LOW_HP else UISkin.INK_RED
		slot.count = _ids.size() - GROUP_SLOTS + 1 if index == GROUP_SLOTS - 1 and _ids.size() > GROUP_SLOTS else 0
		slot.describe("%s · %d/%d" % [tr(entity.def.name_key), entity.hp, entity.def.max_hp])


func _set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.max_value = maxi(max_hp, 1)
	_hp_bar.value = hp
	var variation: StringName = UIThemeBuilder.GREEN_BAR if float(hp) / maxi(max_hp, 1) > LOW_HP else UIThemeBuilder.RED_BAR
	if _hp_bar.theme_type_variation != variation:  # changing it restyles the bar: only when it changes
		_hp_bar.theme_type_variation = variation
	_hp_label.text = "%d/%d" % [hp, max_hp]


## Shows `chips` ([icon id, text, tooltip key] each), rebuilding the row only
## when they changed since the last refresh (the panel refreshes 4 times a second).
func _set_chips(chips: Array[Array]) -> void:
	if chips == _chip_signature:
		return
	_chip_signature = chips
	for child: Node in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	for chip: Array in chips:
		var icon_id: StringName = chip[0]
		var text: String = chip[1]
		var tooltip_key: String = chip[2]
		_add_chip(icon_id, text, tooltip_key)


func _add_chip(icon_id: StringName, text: String, tooltip_key: String) -> void:
	var chip: HBoxContainer = HBoxContainer.new()
	chip.add_theme_constant_override(&"separation", 2)
	chip.tooltip_text = tooltip_key
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	var icon: PixelPicture = PixelPicture.new()
	icon.texture = UIAtlas.icon(icon_id)
	chip.add_child(icon)
	if not text.is_empty():
		var label: Label = Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.text = text
		chip.add_child(label)
	_chips.add_child(chip)


func _on_group_slot_pressed(index: int) -> void:
	if index < _ids.size():
		unit_focus_requested.emit(_ids[index])


func get_details_text() -> String:
	if _world == null:
		return ""
	if _ids.is_empty():
		return _building_text(_world.get_building(_building_id))
	if _ids.size() > 1:
		return "%s\n%s" % [group_text(_world, _ids), tr("SELECTION_GROUP_HINT")]
	var entity: Entity = _world.get_entity(_ids[0])
	if entity == null:
		return ""
	var loco: Locomotion = entity.locomotion
	var lines: PackedStringArray = [
		tr("SELECTION_UNIT") % [tr(entity.def.name_key), entity.id],
		tr("SELECTION_STATE") % tr("UNIT_STATE_" + Entity.STATE_NAMES[entity.state].to_upper()),
		tr("SELECTION_TASK") % tr("WORK_TASK_" + Work.TASK_NAMES[entity.work.task].to_upper()),
		tr("SELECTION_CELL") % _cell_text(entity.get_cell()),
		tr("SELECTION_DESTINATION") % (_cell_text(loco.destination) if loco.is_active() else tr("CELL_INFO_NONE_SHORT")),
		tr("SELECTION_STATS") % [entity.hp, entity.def.max_hp, entity.def.speed],
	]
	if entity.def.can_attack():
		lines.append_array(combat_lines(_world, entity))
	if entity.def.carry_capacity > 0:
		lines.insert(3, tr("SELECTION_CARRY") % [entity.work.carry_amount, entity.def.carry_capacity,
			tr("RESOURCE_NAME_" + String(entity.work.carry_type).to_upper()) if entity.work.carry_amount > 0 else "—"])
	return "\n".join(lines)


func _building_text(building: Building) -> String:
	if building == null:
		return ""
	var stage_key: String = "BUILDING_STAGE_" + Building.STAGE_NAMES[building.stage()].to_upper()
	var lines: PackedStringArray = [
		tr("SELECTION_OWNER") % building.owner,
		tr("SELECTION_BUILD_STAGE") % [tr(stage_key), roundi(building.progress * 100.0)],
		tr("SELECTION_HP") % [building.hp(), building.def.max_hp],
		tr("SELECTION_ARMOR") % [building.def.armor_melee, building.def.armor_pierce],
	]
	if not building.queue.is_empty():
		lines.append(tr("SELECTION_QUEUE") % building.queue.size())
	if not building.def.dropoff_types.is_empty():
		var names: PackedStringArray = []
		for resource_type: StringName in building.def.dropoff_types:
			names.append(tr("RESOURCE_NAME_" + String(resource_type).to_upper()))
		lines.append(tr("SELECTION_DROPOFF") % ", ".join(names))
	if building.def.population > 0:
		lines.append(tr("SELECTION_POPULATION") % building.def.population)
	if building.def.is_resource():
		lines.append(tr("SELECTION_RESOURCE_LEFT") % [_world.resource_left(building.id),
			tr("RESOURCE_NAME_" + String(building.def.resource_type).to_upper())])
	return "\n".join(lines)


## "3 Peão · 2 Arqueiro" in def id order: what a group is made of.
static func group_text(world: World, unit_ids: PackedInt32Array) -> String:
	var counts: Dictionary[StringName, int] = {}
	var names: Dictionary[StringName, String] = {}
	for unit_id: int in unit_ids:
		var entity: Entity = world.get_entity(unit_id)
		if entity != null:
			counts[entity.def.id] = counts.get(entity.def.id, 0) + 1
			names[entity.def.id] = TranslationServer.translate(entity.def.name_key)
	var ids: Array[StringName] = counts.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var parts: PackedStringArray = []
	for def_id: StringName in ids:
		parts.append("%d %s" % [counts[def_id], names[def_id]])
	return " · ".join(parts)


## Attack, armour, range, bonuses, rate of fire and current target of a fighter.
static func combat_lines(world: World, entity: Entity) -> PackedStringArray:
	var def: UnitDef = entity.def
	var lines: PackedStringArray = [
		TranslationServer.translate("SELECTION_ATTACK") % [def.attack_melee, def.attack_pierce, def.attack_cooldown],
		TranslationServer.translate("SELECTION_ARMOR") % [def.armor_melee, def.armor_pierce],
	]
	if def.is_ranged():
		var minimum: String = (TranslationServer.translate("SELECTION_MIN_RANGE") % def.attack_min_range) \
			if def.attack_min_range > 0.0 else ""
		lines.append(TranslationServer.translate("SELECTION_RANGE") % [def.attack_range, minimum])
	if def.area_radius > 0.0:
		lines.append(TranslationServer.translate("SELECTION_AREA") % def.area_radius)
	if not def.attack_bonus.is_empty():
		var bonuses: PackedStringArray = []
		for tag: StringName in def.attack_bonus:
			bonuses.append("+%d %s" % [def.attack_bonus[tag], TranslationServer.translate("TAG_" + String(tag).to_upper())])
		lines.append(TranslationServer.translate("SELECTION_BONUS") % ", ".join(bonuses))
	lines.append(TranslationServer.translate("SELECTION_TARGET") % _target_text(world, entity.combat))
	return lines


static func _target_text(world: World, combat: Combat) -> String:
	var unit: Entity = world.get_entity(combat.target_unit) if combat.target_unit != 0 else null
	if unit != null:
		return "%s #%d" % [TranslationServer.translate(unit.def.name_key), unit.id]
	var building: Building = world.get_building(combat.target_building) if combat.target_building != 0 else null
	if building != null:
		return TranslationServer.translate(building.def.name_key)
	return TranslationServer.translate("CELL_INFO_NONE_SHORT")


static func _cell_text(cell: Vector2i) -> String:
	return "(%d, %d)" % [cell.x, cell.y]
