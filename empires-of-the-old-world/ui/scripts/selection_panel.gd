class_name SelectionPanel
extends PanelContainer
## Shows the current selection: for units the count, and for a single unit its
## type, id, state, task, load, cell, destination, speed and hit points, and
## for fighters (F5) attack, armour, range, bonuses, rate and target; for a
## building its owner, construction stage and progress, hit points, armour,
## accepted resources, population, production queue and what is left to harvest. Reads the World; the
## session refreshes it when the selection changes and a few times per second.

var _world: World = null
var _ids: PackedInt32Array = PackedInt32Array()
var _building_id: int = 0

@onready var _title_label: Label = %TitleLabel
@onready var _details_label: Label = %DetailsLabel


func set_world(world: World) -> void:
	_world = world
	show_selection(PackedInt32Array())


func show_selection(unit_ids: PackedInt32Array, building_id: int = 0) -> void:
	_ids = unit_ids
	_building_id = building_id
	refresh()


func refresh() -> void:
	var building: Building = _world.get_building(_building_id) if _world != null else null
	visible = _world != null and (not _ids.is_empty() or building != null)
	if not visible:
		return
	_title_label.text = tr(building.def.name_key) if building != null and _ids.is_empty() else tr("SELECTION_COUNT") % _ids.size()
	_details_label.text = get_details_text()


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
