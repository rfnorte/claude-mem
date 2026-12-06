class_name Diagnostics
extends RefCounted
## Builds the system/diagnostic report written to the log at boot and
## attached to bug reports.


static func build_report() -> Dictionary:
	var memory: Dictionary = OS.get_memory_info()
	var physical_bytes: int = memory.get("physical", 0)
	return {
		"game_version": str(ProjectSettings.get_setting("application/config/version", "?")),
		"godot_version": str(Engine.get_version_info().get("string", "?")),
		"debug_build": OS.is_debug_build(),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"os_locale": OS.get_locale(),
		"cpu": "%s (%d threads)" % [OS.get_processor_name(), OS.get_processor_count()],
		"memory_mb": physical_bytes / 1048576,
		"display_server": DisplayServer.get_name(),
		"rendering_method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
		"video_adapter": RenderingServer.get_video_adapter_name(),
		"user_data_dir": OS.get_user_data_dir(),
		"cmdline_user_args": " ".join(OS.get_cmdline_user_args()),
	}


static func format_report(report: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	var keys: Array = report.keys()
	keys.sort()
	for key: Variant in keys:
		lines.append("%s = %s" % [str(key), str(report[key])])
	return lines
