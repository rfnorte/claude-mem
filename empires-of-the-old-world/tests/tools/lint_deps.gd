extends SceneTree
## CLI entry point: godot --headless --path . -s res://tests/tools/lint_deps.gd
## Exit code 0 when the module dependency rules hold, 1 otherwise.


func _initialize() -> void:
	var violations: PackedStringArray = DependencyLinter.lint_project()
	for violation: String in violations:
		printerr("[lint_deps] ", violation)
	print("[lint_deps] %d violation(s)" % violations.size())
	quit(0 if violations.is_empty() else 1)
