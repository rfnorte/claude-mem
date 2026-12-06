extends GutTest
## DependencyLinter rules on synthetic sources, plus the real project.


func test_project_has_no_violations() -> void:
	var violations: PackedStringArray = DependencyLinter.lint_project()
	assert_eq(violations.size(), 0, "\n".join(violations))


func test_module_of() -> void:
	assert_eq(DependencyLinter.module_of("res://scripts/world/world.gd"), "world")
	assert_eq(DependencyLinter.module_of("res://ui/scripts/hud.gd"), "ui")
	assert_eq(DependencyLinter.module_of("res://tests/x.gd"), "")


func test_allowed_dependencies_are_transitive() -> void:
	var allowed: PackedStringArray = DependencyLinter.allowed_dependencies("combat")
	for module: String in ["units", "technology", "world", "core", "defs"]:
		assert_true(allowed.has(module), module)
	assert_false(allowed.has("ai"))
	assert_false(DependencyLinter.allowed_dependencies("core").has("app"))


func test_lower_layer_referencing_upper_layer_is_reported() -> void:
	var sources: Dictionary[String, String] = {
		"res://scripts/core/a.gd": "class_name CoreThing\nextends RefCounted\nvar x: AppThing\n",
		"res://scripts/app/b.gd": "class_name AppThing\nextends RefCounted\nvar y: CoreThing\n",
	}
	var violations: PackedStringArray = DependencyLinter.lint_sources(sources)
	assert_eq(violations.size(), 1)
	assert_string_contains(violations[0], "module 'core' must not depend on 'app'")


func test_autoload_usage_counts_as_dependency() -> void:
	var sources: Dictionary[String, String] = {
		"res://scripts/core/a.gd": "extends RefCounted\nfunc f() -> void:\n\tGameManager.request_quit()\n",
	}
	assert_eq(DependencyLinter.lint_sources(sources).size(), 1)


func test_res_path_counts_as_dependency() -> void:
	var sources: Dictionary[String, String] = {
		"res://scripts/world/a.gd": "extends RefCounted\nconst S: Script = preload(\"res://scripts/ai/brain.gd\")\n",
	}
	var violations: PackedStringArray = DependencyLinter.lint_sources(sources)
	assert_eq(violations.size(), 1)
	assert_string_contains(violations[0], "'ai'")


func test_simulation_purity() -> void:
	var sources: Dictionary[String, String] = {
		"res://scripts/units/a.gd": "extends Node2D\nfunc f() -> void:\n\tget_tree().quit()\n\tvar t: Texture2D\n",
	}
	var violations: PackedStringArray = DependencyLinter.lint_sources(sources)
	assert_eq(violations.size(), 3, "\n".join(violations))


func test_core_autoload_exception() -> void:
	var sources: Dictionary[String, String] = {
		"res://scripts/core/event_bus.gd": "extends Node\n",
	}
	assert_eq(DependencyLinter.lint_sources(sources).size(), 0)


func test_comments_and_strings_are_ignored() -> void:
	var sources: Dictionary[String, String] = {
		"res://scripts/core/a.gd": "extends RefCounted\n# GameManager and get_tree( here\nvar s: String = \"Input. GameManager\"\n",
	}
	assert_eq(DependencyLinter.lint_sources(sources).size(), 0)


func test_long_scripts_are_reported() -> void:
	var body: String = "extends RefCounted\n" + "\n".repeat(DependencyLinter.MAX_SCRIPT_LINES + 1)
	var sources: Dictionary[String, String] = {"res://scripts/core/long.gd": body}
	var violations: PackedStringArray = DependencyLinter.lint_sources(sources)
	assert_eq(violations.size(), 1)
	assert_string_contains(violations[0], "exceeds")
