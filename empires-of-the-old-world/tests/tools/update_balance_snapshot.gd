extends SceneTree
## Regenerates the balance snapshot (tests/fixtures/balance/balance_snapshot.json)
## and prints what changed. Run only for a deliberate balance change:
##   godot --headless --path . -s res://tests/tools/update_balance_snapshot.gd


func _initialize() -> void:
	var golden: Dictionary = BalanceSnapshot.load_golden()
	var snapshot: Dictionary = BalanceSnapshot.build()
	var changes: Array[String] = BalanceSnapshot.differences(golden, snapshot)
	for change: String in changes.slice(0, 60):
		print(change.left(200))
	if changes.size() > 60:
		print("... and %d more" % (changes.size() - 60))
	var file: FileAccess = FileAccess.open(BalanceSnapshot.GOLDEN_PATH, FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s" % BalanceSnapshot.GOLDEN_PATH)
		quit(1)
		return
	file.store_string(BalanceSnapshot.to_text(snapshot))
	file.close()
	print("balance snapshot written: %d change(s)" % changes.size())
	quit(0)
