extends GutTest
## LogLevel, LogFormatter, LogBuffer and the Log service (instantiated
## standalone, console and file sinks disabled).

const LOG_SERVICE_SCRIPT: GDScript = preload("res://scripts/core/log_service.gd")


func test_level_labels_and_parse() -> void:
	assert_eq(LogLevel.label(LogLevel.Value.WARNING), "WARN")
	assert_eq(LogLevel.parse(" Warning ", LogLevel.Value.INFO), LogLevel.Value.WARNING)
	assert_eq(LogLevel.parse("warn", LogLevel.Value.INFO), LogLevel.Value.WARNING)
	assert_eq(LogLevel.parse("DEBUG", LogLevel.Value.INFO), LogLevel.Value.DEBUG)
	assert_eq(LogLevel.parse("nonsense", LogLevel.Value.ERROR), LogLevel.Value.ERROR)


func test_formatter_line_layout() -> void:
	var line: String = LogFormatter.format(LogLevel.Value.ERROR, &"net", "boom", 3_723_004)
	assert_eq(line, "[01:02:03.004] [ERROR] [net] boom")


func test_formatter_clamps_negative_elapsed() -> void:
	assert_eq(LogFormatter.format_elapsed(-5), "00:00:00.000")


func test_buffer_keeps_most_recent_in_order() -> void:
	var buffer: LogBuffer = LogBuffer.new(3)
	for i: int in 5:
		buffer.append("line%d" % i)
	assert_eq(buffer.size(), 3)
	assert_eq(buffer.get_recent(3), PackedStringArray(["line2", "line3", "line4"]))
	assert_eq(buffer.get_recent(2), PackedStringArray(["line3", "line4"]))
	assert_eq(buffer.get_recent(99).size(), 3)


func test_buffer_before_wraparound_and_clear() -> void:
	var buffer: LogBuffer = LogBuffer.new(4)
	buffer.append("a")
	buffer.append("b")
	assert_eq(buffer.get_recent(10), PackedStringArray(["a", "b"]))
	buffer.clear()
	assert_eq(buffer.size(), 0)
	assert_eq(buffer.get_capacity(), 4)


func test_buffer_minimum_capacity() -> void:
	assert_eq(LogBuffer.new(0).get_capacity(), 1)


func test_service_filters_by_level_and_counts() -> void:
	var service: Node = _new_service()
	service.set(&"min_level", LogLevel.Value.WARNING)
	service.call(&"info", &"t", "hidden")
	service.call(&"warning", &"t", "shown")
	service.call(&"error", &"t", "also shown")
	var stats: Dictionary[String, int] = _stats(service)
	assert_eq(stats["info"], 0)
	assert_eq(stats["warning"], 1)
	assert_eq(stats["error"], 1)
	var lines: PackedStringArray = service.call(&"get_recent_lines", 10)
	assert_eq(lines.size(), 2)
	assert_string_contains(lines[0], "[WARN] [t] shown")
	service.free()


func test_service_configure_respects_cmdline_lock() -> void:
	var service: Node = _new_service()
	service.call(&"_apply_cmdline_overrides", PackedStringArray(["--log-level=error"]))
	service.call(&"configure", LogLevel.Value.DEBUG, false)
	var level: int = service.get(&"min_level")
	assert_eq(level, LogLevel.Value.ERROR)
	service.free()


func test_service_engine_capture_counts() -> void:
	var service: Node = _new_service()
	service.call(&"_on_engine_log", false, "E")
	service.call(&"_on_engine_log", true, "W")
	var stats: Dictionary[String, int] = _stats(service)
	assert_eq(stats["engine_errors"], 1)
	assert_eq(stats["engine_warnings"], 1)
	service.free()


func _new_service() -> Node:
	var service: Node = LOG_SERVICE_SCRIPT.new()
	service.set(&"console_enabled", false)
	return service


static func _stats(service: Node) -> Dictionary[String, int]:
	var raw: Dictionary = service.call(&"get_stats")
	var result: Dictionary[String, int] = {}
	for key: String in raw:
		var count: int = raw[key]
		result[key] = count
	return result
