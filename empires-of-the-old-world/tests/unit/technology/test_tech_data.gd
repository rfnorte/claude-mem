extends GutTest
## Validation of the F6 content (data/technologies, data/ages,
## data/civilizations and the tech tree fields of units and buildings): every
## reference resolves, modifiers name real stats, each technology has a place
## to be researched, the asymmetry rules of GDD §8 hold.

var _units: DefCatalog
var _objects: DefCatalog
var _techs: DefCatalog
var _civs: DefCatalog


func before_all() -> void:
	_units = World.load_unit_defs()
	_objects = DefCatalog.load_directory(WorldMap.BUILDING_DIR)
	_techs = World.load_tech_defs()
	_civs = World.load_civ_defs()


func _buildings() -> Array[BuildingDef]:
	var result: Array[BuildingDef] = []
	for def_id: StringName in _objects.ids():
		var def: BuildingDef = _objects.get_by_id(def_id) as BuildingDef
		if def != null:
			result.append(def)
	return result


func test_ages_form_one_chain() -> void:
	var reached: Array[int] = []
	for tech_id: StringName in _techs.ids():
		var def: TechDef = _techs.get_by_id(tech_id) as TechDef
		if def is AgeDef:
			var age: AgeDef = def
			assert_eq(age.age_reached, age.age + 1, "%s goes one age up" % tech_id)
			assert_gt(age.required_buildings, 0)
			reached.append(age.age_reached)
	reached.sort()
	assert_eq(reached, [2, 3, 4] as Array[int], "Expansion, Empire, Hegemony")


func test_technologies_reference_known_content() -> void:
	for tech_id: StringName in _techs.ids():
		var def: TechDef = _techs.get_by_id(tech_id) as TechDef
		assert_true(def.age >= PlayerState.FIRST_AGE and def.age <= PlayerState.LAST_AGE, "%s age" % tech_id)
		assert_gt(def.research_time, 0.0, "%s takes time" % tech_id)
		assert_true(ResourceStock.is_valid_cost(def.cost) and not def.cost.is_empty(), "%s has a cost" % tech_id)
		for required: StringName in def.prerequisites:
			var prerequisite: TechDef = _techs.get_by_id(required) as TechDef
			assert_not_null(prerequisite, "%s needs a known %s" % [tech_id, required])
			if prerequisite != null:
				assert_lte(prerequisite.age, def.age, "%s: prerequisite of an earlier or the same age" % tech_id)
		if not def.civ.is_empty():
			var civ: CivilizationDef = _civs.get_by_id(def.civ) as CivilizationDef
			assert_true(civ != null and civ.unique_techs.has(tech_id), "%s listed by its civilization" % tech_id)
		assert_false(def.modifiers.is_empty() and def.effects.is_empty() and not def is AgeDef, "%s does something" % tech_id)


func test_modifiers_name_real_stats_of_real_targets() -> void:
	var lists: Dictionary[String, Array] = {}
	for tech_id: StringName in _techs.ids():
		lists[String(tech_id)] = (_techs.get_by_id(tech_id) as TechDef).modifiers
	for civ_id: StringName in _civs.ids():
		lists[String(civ_id)] = (_civs.get_by_id(civ_id) as CivilizationDef).modifiers
	for owner_id: String in lists:
		for entry: Variant in lists[owner_id]:
			var modifier: ModifierDef = entry
			var targets: Array[Resource] = _targets_of(modifier)
			assert_false(targets.is_empty(), "%s: %s targets something" % [owner_id, modifier.stat])
			for def: Resource in targets:
				assert_true(ModifierMath.is_valid_stat(def, modifier.stat), "%s: %s.%s" % [owner_id, def.get(&"id"), modifier.stat])
			assert_true(modifier.op != ModifierDef.Op.MUL or modifier.value > 0.0, "%s: positive factor" % owner_id)


func _targets_of(modifier: ModifierDef) -> Array[Resource]:
	var catalog: DefCatalog = _units if modifier.kind == &"unit" else _techs if modifier.kind == &"tech" else _objects
	var result: Array[Resource] = []
	for def_id: StringName in catalog.ids():
		var def: Resource = catalog.get_by_id(def_id)
		if modifier.kind == &"building" and not def is BuildingDef:
			continue
		var single: Array[ModifierDef] = [modifier]
		if not ModifierMath.matching(single, modifier.kind, def).is_empty():
			result.append(def)
	return result


func test_upgrades_follow_their_line() -> void:
	for tech_id: StringName in _techs.ids():
		for effect: EffectDef in (_techs.get_by_id(tech_id) as TechDef).effects:
			if effect.type != EffectDef.Type.UPGRADE_UNIT:
				continue
			var from: UnitDef = _units.get_by_id(effect.from_id) as UnitDef
			var to: UnitDef = _units.get_by_id(effect.to_id) as UnitDef
			assert_true(from != null and to != null, "%s upgrades known units" % tech_id)
			if from != null and to != null:
				assert_eq(to.line_id(), from.line_id(), "%s stays in the line" % tech_id)
				assert_gt(to.age, from.age - 1, "%s: never an earlier age" % tech_id)
				assert_eq(to.age, (_techs.get_by_id(tech_id) as TechDef).age, "%s: unit of the tech's age" % tech_id)
	for unit_id: StringName in _units.ids():
		var unit: UnitDef = _units.get_by_id(unit_id) as UnitDef
		if not unit.line.is_empty():
			assert_not_null(_units.get_by_id(unit.line), "%s: line %s exists" % [unit_id, unit.line])


func test_every_technology_has_a_building_of_its_civilization() -> void:
	for tech_id: StringName in _techs.ids():
		var def: TechDef = _techs.get_by_id(tech_id) as TechDef
		var places: Array[StringName] = []
		for building: BuildingDef in _buildings():
			if building.researches.has(tech_id) and (building.civ.is_empty() or building.civ == def.civ):
				places.append(building.id)
		assert_false(places.is_empty(), "%s is researched somewhere" % tech_id)
		if not def.civ.is_empty():
			var civ: CivilizationDef = _civs.get_by_id(def.civ) as CivilizationDef
			assert_true(places.has(civ.unique_buildings[0]), "%s at the characteristic building" % tech_id)


func test_civilizations_follow_the_asymmetry_rules() -> void:
	var seen_gaps: Array[String] = []
	for civ_id: StringName in _civs.ids():
		var civ: CivilizationDef = _civs.get_by_id(civ_id) as CivilizationDef
		for unit_id: StringName in civ.unique_units:
			var unit: UnitDef = _units.get_by_id(unit_id) as UnitDef
			assert_true(unit != null and unit.civ == civ_id, "%s owns %s" % [civ_id, unit_id])
			assert_true(_trained_by_common_building(unit_id), "%s is trained somewhere" % unit_id)
		for building_id: StringName in civ.unique_buildings:
			var building: BuildingDef = _objects.get_by_id(building_id) as BuildingDef
			assert_true(building != null and building.civ == civ_id, "%s owns %s" % [civ_id, building_id])
		for tech_id: StringName in civ.disabled_techs:
			var gap: TechDef = _techs.get_by_id(tech_id) as TechDef
			assert_true(gap != null and not gap is AgeDef and gap.civ.is_empty(), "%s: %s is a common tech" % [civ_id, tech_id])
		assert_gte(civ.modifiers.size() + civ.effects.size(), 2, "%s: at least two bonuses" % civ_id)
		var gaps: Array[StringName] = civ.disabled_techs.duplicate()
		gaps.sort()
		seen_gaps.append(str(gaps))
	for i: int in seen_gaps.size():
		assert_eq(seen_gaps.count(seen_gaps[i]), 1, "every civilization has its own gaps")


func _trained_by_common_building(unit_id: StringName) -> bool:
	for building: BuildingDef in _buildings():
		if building.civ.is_empty() and building.trains.has(unit_id):
			return true
	return false


func test_content_has_translations() -> void:
	var text: String = FileAccess.get_file_as_string("res://localization/ui.csv")
	var keys: Array[String] = []
	for def_id: StringName in _techs.ids():
		var def: TechDef = _techs.get_by_id(def_id) as TechDef
		keys.append_array([def.name_key, def.description_key])
	for def_id: StringName in _civs.ids():
		var civ: CivilizationDef = _civs.get_by_id(def_id) as CivilizationDef
		keys.append_array([civ.name_key, civ.motto_key])
		keys.append_array(civ.bonus_keys)
	for def_id: StringName in _units.ids():
		keys.append((_units.get_by_id(def_id) as UnitDef).name_key)
	for building: BuildingDef in _buildings():
		keys.append(building.name_key)
	for key: String in keys:
		assert_true(text.contains("\n%s," % key), "%s translated" % key)
