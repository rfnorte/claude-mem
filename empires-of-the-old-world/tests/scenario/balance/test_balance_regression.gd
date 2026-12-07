extends GutTest
## Balance regression (F6): the numbers players get (per civilization, before
## and after the whole tree) and the economy, training and battle outcomes of
## each civilization must match the golden snapshot. An intended change is
## made by regenerating it (BalanceSnapshot) and documenting it.


func test_balance_matches_the_golden_snapshot() -> void:
	var golden: Dictionary = BalanceSnapshot.load_golden()
	assert_false(golden.is_empty(), "the golden snapshot exists")
	var changes: Array[String] = BalanceSnapshot.differences(golden, BalanceSnapshot.build())
	for change: String in changes.slice(0, 25):
		gut.p(change)
	assert_eq(changes.size(), 0, "unintended balance change(s): see the list above")


func test_the_snapshot_is_deterministic() -> void:
	var first: Dictionary = BalanceSnapshot.build()
	var second: Dictionary = BalanceSnapshot.build()
	assert_eq(BalanceSnapshot.to_text(first), BalanceSnapshot.to_text(second))


func test_a_changed_number_is_reported_with_its_path() -> void:
	var golden: Dictionary = {"units": {"unit.a": {"max_hp": 45, "speed": 1.6}}}
	var changed: Dictionary = golden.duplicate(true)
	var units: Dictionary = changed["units"]
	var unit: Dictionary = units["unit.a"]
	unit["max_hp"] = 46
	unit["speed"] = 1.60001
	assert_eq(BalanceSnapshot.differences(golden, changed), ["/units/unit.a/max_hp: 45 -> 46"] as Array[String],
		"below the precision is not a change")
	units.erase("unit.a")
	assert_eq(BalanceSnapshot.differences(golden, changed).size(), 1, "a removed unit is a change")
