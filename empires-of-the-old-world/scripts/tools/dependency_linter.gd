class_name DependencyLinter
extends RefCounted
## Static checker for the module rules in TECHNICAL_ARCHITECTURE §5 and
## .claude/rules/architecture.md:
##  1. a module may only reference modules it is allowed to depend on (transitively);
##  2. simulation modules must not use nodes, scenes, input, viewport or media types;
##  3. scripts must not exceed MAX_SCRIPT_LINES (unless explicitly allow-listed).
## Dependencies are detected from `class_name` usage, autoload names and
## res:// script paths, ignoring comments and string contents.

const SCRIPT_ROOTS: PackedStringArray = ["res://scripts", "res://ui/scripts"]
const MAX_SCRIPT_LINES: int = 400
const LONG_SCRIPT_ALLOWLIST: PackedStringArray = []

const SIMULATION_MODULES: PackedStringArray = [
	"core", "defs", "world", "commands", "units", "navigation", "formations", "economy",
	"construction", "production", "combat", "technology", "civilizations", "vision", "victory", "ai",
	"campaign", "persistence",
]
## Autoloads of the core module are Node containers by necessity (rule exception).
const NODE_CONTAINER_EXCEPTIONS: PackedStringArray = [
	"res://scripts/core/log_service.gd",
	"res://scripts/core/event_bus.gd",
]
const FORBIDDEN_SIMULATION_TOKENS: PackedStringArray = [
	"get_tree(", "Input.", "get_viewport(", "PackedScene", "Texture2D", "AudioStream", "DisplayServer.",
]
const FORBIDDEN_SIMULATION_PATHS: PackedStringArray = ["res://scenes/", "res://ui/", "res://assets/", "res://audio/"]
const NODE_BASE_CLASSES: PackedStringArray = [
	"Node", "Node2D", "Node3D", "Control", "CanvasItem", "CanvasLayer", "Sprite2D", "AnimatedSprite2D",
]
const AUTOLOAD_MODULES: Dictionary[String, String] = {
	"Log": "core",
	"EventBus": "core",
	"Settings": "app",
	"GameManager": "app",
}
## Direct dependencies per module (graph §5.2 plus the application shell, ADR-011).
## The transitive closure is allowed. "tools" may depend on everything.
const DIRECT_DEPENDENCIES: Dictionary[String, PackedStringArray] = {
	"defs": [],
	"core": ["defs"],
	"world": ["core", "defs"],
	"commands": ["world"],
	"persistence": ["world"],
	"units": ["world"],
	"navigation": ["world"],
	"technology": ["world", "commands"],
	"vision": ["world"],
	"victory": ["world"],
	"civilizations": ["technology"],
	"formations": ["navigation", "units", "commands"],
	"economy": ["units", "navigation", "commands"],
	"construction": ["units", "navigation", "commands", "economy"],
	"production": ["units", "navigation", "commands"],
	"combat": ["units", "navigation", "commands", "technology"],
	"ai": ["commands", "vision", "victory", "construction", "production", "combat"],
	"campaign": ["commands", "victory"],
	"presentation": ["world"],
	"selection": ["commands", "presentation", "construction"],
	"ui": ["commands", "presentation"],
	"app": [
		"ui", "selection", "ai", "campaign", "persistence", "civilizations", "technology",
		"formations", "economy", "construction", "production", "combat",
	],
}


## Lints every script under SCRIPT_ROOTS. Returns human-readable violations.
static func lint_project() -> PackedStringArray:
	var sources: Dictionary[String, String] = {}
	for root: String in SCRIPT_ROOTS:
		for path: String in list_scripts(root):
			sources[path] = FileAccess.get_file_as_string(path)
	return lint_sources(sources)


static func lint_sources(sources: Dictionary[String, String]) -> PackedStringArray:
	var class_modules: Dictionary[String, String] = build_class_map(sources)
	var violations: PackedStringArray = []
	for path: String in sources:
		violations.append_array(lint_source(path, sources[path], class_modules))
	return violations


## Maps every `class_name` declared in `sources` to its module.
static func build_class_map(sources: Dictionary[String, String]) -> Dictionary[String, String]:
	var regex: RegEx = RegEx.create_from_string("(?m)^class_name\\s+([A-Za-z_][A-Za-z0-9_]*)")
	var result: Dictionary[String, String] = {}
	for path: String in sources:
		var found: RegExMatch = regex.search(sources[path])
		if found != null:
			result[found.get_string(1)] = module_of(path)
	return result


static func lint_source(path: String, source: String, class_modules: Dictionary[String, String]) -> PackedStringArray:
	var violations: PackedStringArray = []
	var module: String = module_of(path)
	if module.is_empty():
		return violations
	var allowed: PackedStringArray = allowed_dependencies(module)
	var is_simulation: bool = SIMULATION_MODULES.has(module)
	var identifier_regex: RegEx = RegEx.create_from_string("\\b[A-Z][A-Za-z0-9_]*\\b")
	var path_regex: RegEx = RegEx.create_from_string("res://(scripts/([a-z_]+)/|ui/)")
	var lines: PackedStringArray = source.split("\n")
	if lines.size() > MAX_SCRIPT_LINES and not LONG_SCRIPT_ALLOWLIST.has(path):
		violations.append("%s: %d lines exceeds the %d-line limit" % [path, lines.size(), MAX_SCRIPT_LINES])
	for index: int in lines.size():
		var raw: String = lines[index]
		var code: String = strip_strings_and_comments(raw)
		var location: String = "%s:%d" % [path, index + 1]
		for found: RegExMatch in path_regex.search_all(raw):
			var target: String = "ui" if found.get_string(1) == "ui/" else found.get_string(2)
			_check_dependency(module, target, allowed, location, violations)
		for found: RegExMatch in identifier_regex.search_all(code):
			var name: String = found.get_string()
			var target_module: String = class_modules.get(name, AUTOLOAD_MODULES.get(name, ""))
			_check_dependency(module, target_module, allowed, location, violations)
		if is_simulation:
			_check_simulation_purity(path, raw, code, location, violations)
	return violations


## Transitive closure of DIRECT_DEPENDENCIES for `module` ("tools" -> everything).
static func allowed_dependencies(module: String) -> PackedStringArray:
	var result: PackedStringArray = []
	if module == "tools":
		for key: String in DIRECT_DEPENDENCIES:
			result.append(key)
		result.append("app")
		return result
	var pending: PackedStringArray = DIRECT_DEPENDENCIES.get(module, PackedStringArray())
	pending = pending.duplicate()
	while not pending.is_empty():
		var current: String = pending[pending.size() - 1]
		pending.remove_at(pending.size() - 1)
		if result.has(current):
			continue
		result.append(current)
		var next: PackedStringArray = DIRECT_DEPENDENCIES.get(current, PackedStringArray())
		pending.append_array(next)
	return result


## "res://scripts/<module>/..." -> module; "res://ui/..." -> "ui"; otherwise "".
static func module_of(path: String) -> String:
	if path.begins_with("res://ui/"):
		return "ui"
	if path.begins_with("res://scripts/"):
		return path.trim_prefix("res://scripts/").get_slice("/", 0)
	return ""


## Removes comments and the contents of string literals (keeps the quotes).
static func strip_strings_and_comments(line: String) -> String:
	var result: String = ""
	var quote: String = ""
	var escaped: bool = false
	for i: int in line.length():
		var character: String = line[i]
		if quote.is_empty():
			if character == "#":
				break
			if character == "\"" or character == "'":
				quote = character
			result += character
		elif escaped:
			escaped = false
		elif character == "\\":
			escaped = true
		elif character == quote:
			quote = ""
			result += character
	return result


static func list_scripts(root: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(root):
		if file_name.ends_with(".gd"):
			result.append(root.path_join(file_name))
	for directory: String in DirAccess.get_directories_at(root):
		result.append_array(list_scripts(root.path_join(directory)))
	return result


static func _check_dependency(module: String, target: String, allowed: PackedStringArray,
		location: String, violations: PackedStringArray) -> void:
	if target.is_empty() or target == module or allowed.has(target):
		return
	violations.append("%s: module '%s' must not depend on '%s'" % [location, module, target])


static func _check_simulation_purity(path: String, raw: String, code: String, location: String,
		violations: PackedStringArray) -> void:
	for token: String in FORBIDDEN_SIMULATION_TOKENS:
		if code.contains(token):
			violations.append("%s: simulation code must not use '%s'" % [location, token])
	for forbidden_path: String in FORBIDDEN_SIMULATION_PATHS:
		if raw.contains(forbidden_path):
			violations.append("%s: simulation code must not reference '%s'" % [location, forbidden_path])
	var stripped: String = code.strip_edges()
	if stripped.begins_with("extends ") and not NODE_CONTAINER_EXCEPTIONS.has(path):
		var base_class: String = stripped.trim_prefix("extends ").strip_edges()
		if NODE_BASE_CLASSES.has(base_class):
			violations.append("%s: simulation code must not extend %s" % [location, base_class])
