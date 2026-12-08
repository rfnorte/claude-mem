class_name TechTexts
extends RefCounted
## Texts of the tech tree for the interface (CIVILIZATIONS.md §6): age names,
## civilization names, why something is not available yet, and the button
## lines of units and technologies with the player's effective costs and times.

const AGE_KEYS: Array[String] = ["AGE_FOUNDATION", "AGE_EXPANSION", "AGE_EMPIRE", "AGE_HEGEMONY"]


static func age_name(age: int) -> String:
	return TranslationServer.translate(AGE_KEYS[clampi(age, PlayerState.FIRST_AGE, PlayerState.LAST_AGE) - 1])


static func civ_name(world: World, civ_id: StringName) -> String:
	var civ: CivilizationDef = world.civ_defs.get_by_id(civ_id) as CivilizationDef if not civ_id.is_empty() else null
	return TranslationServer.translate(civ.name_key if civ != null else "CIV_NONE")


## "Food 60 · Gold 20 · 18 s"-style line: cost and seconds at the building's work rate.
static func cost_and_time(cost: Dictionary[StringName, int], seconds: float, work_rate: float = 1.0) -> String:
	return TranslationServer.translate("RESEARCH_TIME") % [CommandPanel.cost_text(cost), roundi(seconds / maxf(work_rate, 0.01))]


## Ticks the first queue item needs in `building` (units and technologies).
static func queue_ticks(world: World, building: Building, item_id: StringName) -> int:
	if world.tech_defs.has_id(item_id):
		return Building.ticks_for(world.tech_def_for(building.owner, item_id).research_time, building.def.work_rate)
	return Building.ticks_to_train(world.unit_def_for(building.owner, item_id), building.def.work_rate)


static func item_name(world: World, owner: int, item_id: StringName) -> String:
	if world.tech_defs.has_id(item_id):
		return TranslationServer.translate(world.tech_def_for(owner, item_id).name_key)
	return TranslationServer.translate(world.unit_def_for(owner, item_id).name_key)


## Why a unit (first of its line) cannot be trained now ("" when it can).
static func unit_reason(world: World, player_id: int, line_id: StringName) -> String:
	var status: StringName = TechTree.unit_status(world, player_id, line_id)
	if status == TechTree.AGE:
		var def: UnitDef = world.unit_defs.get_by_id(line_id) as UnitDef
		return TranslationServer.translate("REQUIRES_AGE") % age_name(def.age)
	return "" if status == TechTree.OK else TranslationServer.translate("REJECT_" + String(status))


static func building_reason(world: World, player_id: int, building_id: StringName) -> String:
	var status: StringName = TechTree.building_status(world, player_id, building_id)
	if status == TechTree.AGE:
		var def: BuildingDef = world.map.obstacle_defs.get_by_id(building_id) as BuildingDef
		return TranslationServer.translate("REQUIRES_AGE") % age_name(def.age)
	return "" if status == TechTree.OK else TranslationServer.translate("REJECT_" + String(status))


## Why a technology cannot be researched now, with what is missing ("" when it can).
static func tech_reason(world: World, player_id: int, tech_id: StringName) -> String:
	var status: StringName = TechTree.tech_status(world, player_id, tech_id)
	var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
	match status:
		TechTree.OK:
			return ""
		TechTree.AGE:
			return TranslationServer.translate("REQUIRES_AGE") % age_name(def.age)
		TechTree.BUILDINGS:
			var age_def: AgeDef = def as AgeDef
			return TranslationServer.translate("REQUIRES_BUILDINGS") % [
				TechTree.age_buildings(world, player_id, age_def.age), age_def.required_buildings]
		TechTree.PREREQUISITE:
			return TranslationServer.translate("REQUIRES_TECH") % ", ".join(_missing(world, player_id, def))
	return TranslationServer.translate("REJECT_" + String(status))


static func _missing(world: World, player_id: int, def: TechDef) -> PackedStringArray:
	var names: PackedStringArray = []
	var player: PlayerState = world.get_player(player_id)
	for required: StringName in def.prerequisites:
		var required_def: TechDef = world.tech_defs.get_by_id(required) as TechDef
		if not player.has_researched(required) and required_def != null:
			names.append(TranslationServer.translate(required_def.name_key))
	return names


## Icon of a technology (its def's `icon`; ages: the age icon; else the book).
static func tech_icon(tech: TechDef) -> StringName:
	if tech != null and not tech.icon.is_empty():
		return tech.icon
	return &"age" if tech != null and tech.id.begins_with("age.") else &"book"


## Architecture of a player's civilization (its buildings' look; "" without one).
static func architecture_of(world: World, player_id: int) -> StringName:
	var player: PlayerState = world.get_player(player_id)
	var civ: CivilizationDef = world.civ_defs.get_by_id(player.civ) as CivilizationDef \
		if player != null and not player.civ.is_empty() else null
	return civ.architecture if civ != null else &""
