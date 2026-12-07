extends GutTest
## SelectionModel: limits, toggling, control groups, pruning.


func test_set_add_toggle_and_limit() -> void:
	var model: SelectionModel = SelectionModel.new()
	watch_signals(model)
	model.set_ids(PackedInt32Array([3, 1, 3, 0, 2]))
	assert_eq(model.get_ids(), PackedInt32Array([3, 1, 2]), "duplicates and invalid ids dropped, order kept")
	model.set_ids(PackedInt32Array([3, 1, 2]))
	assert_signal_emit_count(model, "changed", 1, "no signal when nothing changes")
	model.toggle(1)
	assert_false(model.has(1))
	model.add_ids(PackedInt32Array([7, 3]))
	assert_eq(model.get_ids(), PackedInt32Array([3, 2, 7]))
	var many: PackedInt32Array = PackedInt32Array()
	for unit_id: int in range(1, 100):
		many.append(unit_id)
	model.set_ids(many)
	assert_eq(model.count(), SelectionModel.MAX_SELECTED)
	model.clear()
	assert_true(model.is_empty())


func test_control_groups() -> void:
	var model: SelectionModel = SelectionModel.new()
	assert_false(model.recall_group(4), "empty group")
	model.set_ids(PackedInt32Array([5, 6]))
	model.assign_group(4)
	model.assign_group(12)
	model.clear()
	assert_true(model.recall_group(4))
	assert_eq(model.get_ids(), PackedInt32Array([5, 6]))
	assert_true(model.get_group(12).is_empty(), "groups are 1..9")


func test_prune_removes_dead_and_foreign_units() -> void:
	var world: World = World.new(WorldMap.create_default(Vector2i(16, 16)), World.load_unit_defs())
	var def: UnitDef = world.unit_defs.get_by_id(&"unit.villager") as UnitDef
	var mine: Entity = world.add_unit(def, 1, Vector2i(1, 1))
	var theirs: Entity = world.add_unit(def, 2, Vector2i(2, 2))
	var doomed: Entity = world.add_unit(def, 1, Vector2i(3, 3))
	var model: SelectionModel = SelectionModel.new()
	model.set_ids(PackedInt32Array([mine.id, theirs.id, doomed.id]))
	model.assign_group(1)
	world.remove_entity(doomed.id)
	model.prune(world, 1)
	assert_eq(model.get_ids(), PackedInt32Array([mine.id]))
	assert_eq(model.get_group(1), PackedInt32Array([mine.id]))
