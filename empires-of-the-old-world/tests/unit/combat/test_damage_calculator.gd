extends GutTest
## DamageCalculator (COMBAT.md §2) with the real unit data: the 1v1 table of
## GAME_BALANCE §4.1, armour, bonuses by tag, minimum 1 and area falloff.

var _defs: DefCatalog
var _objects: DefCatalog


func before_all() -> void:
	_defs = World.load_unit_defs()
	_objects = WorldMap.create_default(Vector2i(32, 32)).obstacle_defs


func _unit(def_id: StringName) -> UnitDef:
	return _defs.get_by_id(def_id) as UnitDef


func _building(def_id: StringName) -> BuildingDef:
	return _objects.get_by_id(def_id) as BuildingDef


func test_balance_table_of_hits() -> void:
	var cases: Array[Array] = [
		[&"unit.spearman", &"unit.scout", 18, "3 + 15 vs cavalry"],
		[&"unit.scout", &"unit.archer", 8, "4 + 4 vs archers"],
		[&"unit.archer", &"unit.spearman", 7, "4 + 3 vs spears"],
		[&"unit.skirmisher", &"unit.archer", 5, "2 + 3 vs archers"],
		[&"unit.militia", &"unit.spearman", 5, "no bonus"],
		[&"unit.militia", &"unit.ram", 9, "5 + 4 vs siege"],
		[&"unit.archer", &"unit.scout", 2, "4 pierce - 2 armour"],
		[&"unit.archer", &"unit.skirmisher", 1, "4 - 3 armour = 1"],
		[&"unit.spearman", &"unit.knight", 16, "3 - 2 + 15"],
		[&"unit.knight", &"unit.militia", 10, "melee armour 0"],
	]
	for case: Array in cases:
		var attacker: StringName = case[0]
		var target: StringName = case[1]
		var expected: int = case[2]
		assert_eq(DamageCalculator.against_unit(_unit(attacker), _unit(target)), expected, "%s -> %s: %s" % [attacker, target, case[3]])


func test_minimum_damage_is_one() -> void:
	assert_eq(DamageCalculator.against_unit(_unit(&"unit.archer"), _unit(&"unit.ram")), 1, "4 pierce vs 150 armour")
	assert_eq(DamageCalculator.damage(_unit(&"unit.villager"), 50, 50, []), 1)


func test_bonus_against_buildings() -> void:
	var barracks: BuildingDef = _building(&"building.barracks")
	assert_eq(DamageCalculator.against_building(_unit(&"unit.ram"), barracks), 127, "2 + 125 vs building")
	assert_eq(DamageCalculator.against_building(_unit(&"unit.militia"), barracks), 8, "5 + 3 vs building")
	assert_eq(DamageCalculator.against_building(_unit(&"unit.archer"), barracks), 1, "4 pierce vs 5 armour")
	assert_eq(DamageCalculator.against_building(_unit(&"unit.catapult"), barracks), 75, "35 + 40")


func test_area_falloff_and_multiplier() -> void:
	assert_eq(DamageCalculator.area_falloff(0.0, 1.0), 1.0)
	assert_eq(DamageCalculator.area_falloff(1.0, 1.0), 0.5)
	assert_eq(DamageCalculator.area_falloff(5.0, 1.0), 0.5, "clamped at the edge")
	assert_eq(DamageCalculator.area_falloff(3.0, 0.0), 1.0, "no area")
	assert_eq(DamageCalculator.against_unit(_unit(&"unit.catapult"), _unit(&"unit.spearman"), 0.5), 18, "35 * 0.5 rounded")


func test_every_military_unit_has_combat_data() -> void:
	for def_id: StringName in _defs.ids():
		var unit: UnitDef = _unit(def_id)
		if not unit.tags.has(&"military"):
			continue
		# F10: support units (skald) carry an aura instead of a weapon.
		assert_true(unit.can_attack() or unit.has_support(), "%s attacks or supports" % unit.id)
		assert_true(unit.auto_attack or not unit.can_attack(), "%s defends itself" % unit.id)
		assert_gt(unit.attack_cooldown, unit.attack_windup, "%s: windup inside the cooldown" % unit.id)
		assert_false(unit.cost.is_empty(), "%s has a cost" % unit.id)
		assert_true(ResourceStock.is_valid_cost(unit.cost), "%s cost uses known resources" % unit.id)
		if unit.is_ranged():
			assert_gt(unit.projectile_speed, 0.0, "%s shoots projectiles" % unit.id)


func test_every_trained_unit_exists_once() -> void:
	# F6: the common buildings train each unit once; a civilization's own
	# building (hippodrome, longhall, ordu) may add a second place to train a
	# common unit, but never a unit that no common building trains.
	var trained: Dictionary[StringName, StringName] = {}
	var from_civ_buildings: Array[StringName] = []
	for def_id: StringName in _objects.ids():
		var building: BuildingDef = _building(def_id)
		if building == null:
			continue
		for unit_id: StringName in building.trains:
			assert_not_null(_defs.get_by_id(unit_id), "%s trains a known unit %s" % [building.id, unit_id])
			if building.civ != &"":
				from_civ_buildings.append(unit_id)
				continue
			assert_false(trained.has(unit_id), "%s trained in one common building only" % unit_id)
			trained[unit_id] = building.id
	for unit_id: StringName in from_civ_buildings:
		assert_true(trained.has(unit_id), "%s is also trained in a common building" % unit_id)
	assert_eq(trained.size(), 18, "villager + 9 military units (F10: horse archer) + 8 unique units")
