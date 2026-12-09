extends SceneTree
## Export parity check (F11): every resource in data/ must load from an
## exported pack with the same property values as from the project. Godot's
## export can rewrite resources (text -> binary), and a value lost there only
## shows in the shipped game (F11: mission map rows came back empty).
## Usage (tools/export.sh runs both steps):
##   godot --headless --path . -s res://tests/tools/export_parity.gd -- --write=<file.json>
##   godot --headless --main-pack <build.pck|exe> -s <abs path>/tests/tools/export_parity.gd -- --check=<file.json>

const ROOTS: Array[String] = ["res://data"]
const MAX_DEPTH: int = 12
## Engine bookkeeping that legitimately differs between the project and a pack.
const SKIPPED: PackedStringArray = ["resource_path", "resource_local_to_scene", "resource_scene_unique_id", "script", "metadata/_custom_type_script"]


func _initialize() -> void:
	var write_path: String = ""
	var check_path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--write="):
			write_path = arg.get_slice("=", 1)
		elif arg.begins_with("--check="):
			check_path = arg.get_slice("=", 1)
	if not write_path.is_empty():
		quit(_write(write_path))
	elif not check_path.is_empty():
		quit(_check(check_path))
	else:
		push_error("[export_parity] pass --write=<file> or --check=<file>")
		quit(2)


func _write(path: String) -> int:
	var digests: Dictionary = {}
	for file: String in _resource_files():
		digests[file] = _field_digests(file)
	var out: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		push_error("[export_parity] cannot write %s" % path)
		return 2
	out.store_string(JSON.stringify(digests, "\t", true))
	print("[export_parity] %d resources written to %s" % [digests.size(), path])
	return 0


func _check(path: String) -> int:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("[export_parity] cannot read %s" % path)
		return 2
	var expected: Dictionary = parsed
	var differing: PackedStringArray = []
	for file: String in expected:
		if not ResourceLoader.exists(file):
			differing.append("%s: missing from the pack" % file)
			continue
		var actual: Dictionary = _field_digests(file)
		var fields: Dictionary = expected[file]
		var changed: PackedStringArray = []
		for field: String in fields:
			if str(actual.get(field, "")) != str(fields[field]):
				changed.append(field)
		if not changed.is_empty():
			differing.append("%s: %s" % [file, ", ".join(changed)])
	for line: String in differing:
		print("[export_parity] DIFFERS %s" % line)
	print("[export_parity] %d resources checked, %d differ" % [expected.size(), differing.size()])
	return 1 if not differing.is_empty() else 0


func _resource_files() -> PackedStringArray:
	var files: PackedStringArray = []
	var pending: Array[String] = ROOTS.duplicate()
	while not pending.is_empty():
		var dir: String = pending.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			pending.append(dir.path_join(sub))
		for file: String in DirAccess.get_files_at(dir):
			if file.get_extension() == "tres":
				files.append(dir.path_join(file))
	files.sort()
	return files


## One digest per stored top-level property, so a report names the field.
func _field_digests(file: String) -> Dictionary:
	var description: Variant = _describe(load(file), 0)
	var digests: Dictionary = {}
	if description is Dictionary:
		for field: Variant in description:
			digests[str(field)] = var_to_str((description as Dictionary)[field]).sha256_text()
	return digests


## The values of the stored properties, resources expanded in place (by path
## when they live in their own file, so shared ones are not repeated).
func _describe(value: Variant, depth: int) -> Variant:
	if depth > MAX_DEPTH:
		return "<deep>"
	if value is Resource:
		var resource: Resource = value
		var fields: Dictionary = {}
		for property: Dictionary in resource.get_property_list():
			var usage: int = property["usage"]
			var name: StringName = property["name"]
			if usage & PROPERTY_USAGE_STORAGE == 0 or String(name) in SKIPPED:
				continue
			var field: Variant = resource.get(name)
			if field is Resource and not (field as Resource).resource_path.is_empty() and not (field as Resource).resource_path.contains("::"):
				fields[name] = "ref:" + (field as Resource).resource_path
			else:
				fields[name] = _describe(field, depth + 1)
		return fields
	if value is Array:
		var items: Array = []
		for item: Variant in value:
			items.append(_describe(item, depth + 1))
		return items
	if value is Dictionary:
		var entries: Dictionary = {}
		for key: Variant in value:
			entries[str(key)] = _describe((value as Dictionary)[key], depth + 1)
		return entries
	return value
