class_name EngineLogCapture
extends Logger
## Captures engine/script errors and warnings (push_error, script errors,
## shader errors...) so they can be counted and shown in diagnostics.
##
## Engine loggers may be called from any thread: the receiving callable must be
## thread-safe (the Log service guards its state with a mutex).
## Plain print()/printerr() output arrives in _log_message and is ignored on
## purpose, otherwise the Log service would capture its own console output.

var _sink: Callable


func _init(sink: Callable) -> void:
	_sink = sink


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	var is_warning: bool = error_type == Logger.ERROR_TYPE_WARNING
	var text: String = rationale if not rationale.is_empty() else code
	var where: String = "%s:%d (%s)" % [file, line, function]
	if _sink.is_valid():
		_sink.call(is_warning, "%s @ %s" % [text, where])


func _log_message(_message: String, _error: bool) -> void:
	pass
