class_name LogLevel
extends RefCounted
## Log severity levels used by the Log service.

enum Value { DEBUG, INFO, WARNING, ERROR }

const _LABELS: PackedStringArray = ["DEBUG", "INFO", "WARN", "ERROR"]


static func label(level: Value) -> String:
	return _LABELS[level] if level >= 0 and level < _LABELS.size() else "?"


## Parses names such as "debug", "info", "warning"/"warn", "error".
## Returns `fallback` when the name is not recognised.
static func parse(text: String, fallback: Value) -> Value:
	match text.strip_edges().to_lower():
		"debug":
			return Value.DEBUG
		"info":
			return Value.INFO
		"warn", "warning":
			return Value.WARNING
		"error":
			return Value.ERROR
		_:
			return fallback
