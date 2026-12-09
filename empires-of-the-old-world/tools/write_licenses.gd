extends SceneTree
## Writes the engine's third-party notices (LicenseNotices.full_text()) to a
## file, for THIRD_PARTY_LICENSES.txt of the release package (F11).
##   godot --headless --path . -s res://tools/write_licenses.gd -- --out=<file>


func _initialize() -> void:
	var out: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	var file: FileAccess = FileAccess.open(out, FileAccess.WRITE) if not out.is_empty() else null
	if file == null:
		printerr("write_licenses: --out=<file> is required and must be writable")
		quit(1)
		return
	file.store_string(LicenseNotices.full_text())
	file.close()
	print("write_licenses: %s" % out)
	quit(0)
