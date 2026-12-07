extends GutTest
## ModifierMath (F6, ADR-040): targeting by kind, ids, tags and exclusions;
## (set or base + adds) * muls whatever the order; integer rounding and floor
## at zero; dictionary stats by entry; the base def is never changed.

var _militia: UnitDef
var _archer: UnitDef


func before_each() -> void:
	var units: DefCatalog = World.load_unit_defs()
	_militia = units.get_by_id(&"unit.militia") as UnitDef
	_archer = units.get_by_id(&"unit.archer") as UnitDef


func _mod(stat: StringName, op: ModifierDef.Op, value: float, key: StringName = &"") -> ModifierDef:
	var modifier: ModifierDef = ModifierDef.new()
	modifier.stat = stat
	modifier.op = op
	modifier.value = value
	modifier.key = key
	return modifier


func _list(modifiers: Array) -> Array[ModifierDef]:
	var result: Array[ModifierDef] = []
	result.assign(modifiers)
	return result


func test_targets_by_kind_ids_tags_and_exclusions() -> void:
	var modifier: ModifierDef = _mod(&"max_hp", ModifierDef.Op.ADD, 1.0)
	var infantry: Array[StringName] = [&"military", &"infantry"]
	assert_true(ModifierMath.targets(modifier, &"unit", &"unit.x", infantry), "no ids nor tags: every unit")
	assert_false(ModifierMath.targets(modifier, &"building", &"unit.x", infantry), "another kind")
	modifier.target_tags = [&"cavalry"]
	assert_false(ModifierMath.targets(modifier, &"unit", &"unit.x", infantry))
	modifier.target_ids = [&"unit.x"]
	assert_true(ModifierMath.targets(modifier, &"unit", &"unit.x", infantry), "ids or tags")
	modifier.exclude_tags = [&"infantry"]
	assert_false(ModifierMath.targets(modifier, &"unit", &"unit.x", infantry), "an exclusion wins")


func test_result_does_not_depend_on_the_order() -> void:
	var add: ModifierDef = _mod(&"speed", ModifierDef.Op.ADD, 0.5)
	var mul: ModifierDef = _mod(&"speed", ModifierDef.Op.MUL, 1.1)
	var first: UnitDef = ModifierMath.apply(_militia, _list([add, mul])) as UnitDef
	var second: UnitDef = ModifierMath.apply(_militia, _list([mul, add])) as UnitDef
	assert_almost_eq(first.speed, (_militia.speed + 0.5) * 1.1, 0.0001, "(base + adds) * muls")
	assert_almost_eq(second.speed, first.speed, 0.0001)
	assert_almost_eq(ModifierMath.combine(10.0, _list([mul, _mod(&"s", ModifierDef.Op.SET, 20.0), add])), 22.55, 0.0001,
		"(set + adds) * muls")


func test_integer_stats_round_and_never_go_negative() -> void:
	var hp: UnitDef = ModifierMath.apply(_militia, _list([_mod(&"max_hp", ModifierDef.Op.MUL, 1.15)])) as UnitDef
	assert_eq(hp.max_hp, roundi(_militia.max_hp * 1.15))
	var armour: UnitDef = ModifierMath.apply(_militia, _list([_mod(&"armor_melee", ModifierDef.Op.ADD, -10.0)])) as UnitDef
	assert_eq(armour.armor_melee, 0, "floor at zero")


func test_dictionary_entries_by_key_or_all() -> void:
	var gold: UnitDef = ModifierMath.apply(_militia, _list([_mod(&"cost", ModifierDef.Op.MUL, 0.5, &"gold")])) as UnitDef
	var food_cost: int = _militia.cost[&"food"]
	var gold_cost: int = _militia.cost[&"gold"]
	assert_eq(gold.cost, {&"food": food_cost, &"gold": roundi(gold_cost * 0.5)} as Dictionary[StringName, int])
	var all: UnitDef = ModifierMath.apply(_militia, _list([_mod(&"cost", ModifierDef.Op.MUL, 0.8)])) as UnitDef
	for resource_type: StringName in _militia.cost:
		var scaled: int = all.cost[resource_type]
		var base: int = _militia.cost[resource_type]
		assert_eq(scaled, roundi(base * 0.8), "every entry")
	var wood: UnitDef = ModifierMath.apply(_militia, _list([_mod(&"cost", ModifierDef.Op.MUL, 2.0, &"wood")])) as UnitDef
	assert_false(wood.cost.has(&"wood"), "scaling a missing entry leaves it absent")
	var added: UnitDef = ModifierMath.apply(_militia, _list([_mod(&"attack_bonus", ModifierDef.Op.ADD, 3.0, &"cavalry")])) as UnitDef
	var before: int = _militia.attack_bonus.get(&"cavalry", 0)
	var after: int = added.attack_bonus.get(&"cavalry", 0)
	assert_eq(after, before + 3, "adding creates it")


func test_the_base_def_is_never_changed() -> void:
	var hp: int = _archer.max_hp
	var cost: Dictionary[StringName, int] = _archer.cost.duplicate()
	var copy: UnitDef = ModifierMath.apply(_archer, _list([_mod(&"max_hp", ModifierDef.Op.ADD, 10.0),
		_mod(&"cost", ModifierDef.Op.MUL, 2.0)])) as UnitDef
	assert_ne(copy, _archer)
	assert_eq(_archer.max_hp, hp)
	assert_eq(_archer.cost, cost)
	assert_eq(ModifierMath.apply(_archer, _list([])), _archer, "no modifiers: the def itself")


func test_stat_validation_for_the_data() -> void:
	assert_true(ModifierMath.is_valid_stat(_militia, &"max_hp"))
	assert_true(ModifierMath.is_valid_stat(_militia, &"cost"))
	assert_false(ModifierMath.is_valid_stat(_militia, &"tags"), "not numeric")
	assert_false(ModifierMath.is_valid_stat(_militia, &"armour"), "misspelt")
