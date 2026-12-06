class_name LogFormatter
extends RefCounted
## Formats log records as single lines: "[HH:MM:SS.mmm] [LEVEL] [category] message".
## The "[WARN]" and "[ERROR]" markers are what tests/tools/check_console.sh searches for.


static func format(level: LogLevel.Value, category: StringName, message: String, elapsed_msec: int) -> String:
	return "[%s] [%s] [%s] %s" % [format_elapsed(elapsed_msec), LogLevel.label(level), category, message]


## Formats milliseconds since start as HH:MM:SS.mmm.
static func format_elapsed(elapsed_msec: int) -> String:
	var total: int = maxi(elapsed_msec, 0)
	var msec: int = total % 1000
	var seconds: int = (total / 1000) % 60
	var minutes: int = (total / 60000) % 60
	var hours: int = total / 3600000
	return "%02d:%02d:%02d.%03d" % [hours, minutes, seconds, msec]
