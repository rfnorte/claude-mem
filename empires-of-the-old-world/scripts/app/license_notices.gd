class_name LicenseNotices
extends RefCounted
## Third-party notices of the engine the game ships with (F11): the Godot
## licence, every bundled component with its copyright holders and licence,
## and the full text of each licence. Read from the running engine, so the
## credits screen and the release package always match the exported binary.


## Godot's own licence (MIT/Expat).
static func engine_license() -> String:
	return Engine.get_license_text().strip_edges()


## One line per bundled component: "name — © holders (licence)".
static func components() -> PackedStringArray:
	var lines: PackedStringArray = []
	for component: Dictionary in Engine.get_copyright_info():
		var holders: PackedStringArray = []
		var licenses: PackedStringArray = []
		for part: Dictionary in component["parts"]:
			for holder: String in part["copyright"]:
				if not holders.has(holder):
					holders.append(holder)
			var license: String = part["license"]
			if not licenses.has(license):
				licenses.append(license)
		lines.append("%s — © %s (%s)" % [component["name"], "; ".join(holders), ", ".join(licenses)])
	return lines


## The full text of every licence named by the components, sorted by name.
static func license_texts() -> String:
	var info: Dictionary = Engine.get_license_info()
	var names: Array = info.keys()
	names.sort()
	var blocks: PackedStringArray = []
	for license_name: String in names:
		blocks.append("== %s ==\n\n%s" % [license_name, str(info[license_name]).strip_edges()])
	return "\n\n".join(blocks)


## The whole notice as one plain-text document (used for THIRD_PARTY_LICENSES.txt).
static func full_text() -> String:
	var parts: PackedStringArray = [
		"Empires of the Old World — third-party notices",
		"",
		"This game uses the Godot Engine (https://godotengine.org).",
		"",
		engine_license(),
		"",
		"Components bundled with the engine:",
		"",
		"\n".join(components()),
		"",
		"Licence texts:",
		"",
		license_texts(),
	]
	return "\n".join(parts) + "\n"
