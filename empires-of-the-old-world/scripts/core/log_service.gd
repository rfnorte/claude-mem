extends Node
## Central logging and diagnostics sink (autoload "Log").
##
## Sinks: console (stdout/stderr), rotating file in user://logs/ and an in-memory
## ring buffer used by the diagnostics overlay. Also counts engine errors and
## warnings captured through EngineLogCapture.
## Command-line override: `-- --log-level=debug|info|warning|error`.

const LOG_DIR: String = "user://logs"
const LOG_FILE_PREFIX: String = "eotow_"
const MAX_LOG_FILES: int = 10
const BUFFER_CAPACITY: int = 500

var min_level: LogLevel.Value = LogLevel.Value.INFO
var console_enabled: bool = true

var _buffer: LogBuffer = LogBuffer.new(BUFFER_CAPACITY)
var _mutex: Mutex = Mutex.new()
var _file: FileAccess = null
var _file_path: String = ""
var _counts: Dictionary[LogLevel.Value, int] = {}
var _engine_errors: int = 0
var _engine_warnings: int = 0
var _engine_capture: EngineLogCapture = null
var _start_msec: int = 0
var _level_locked_by_cmdline: bool = false


func _init() -> void:
	_start_msec = Time.get_ticks_msec()
	for level: LogLevel.Value in LogLevel.Value.values():
		_counts[level] = 0


func _ready() -> void:
	_apply_cmdline_overrides(OS.get_cmdline_user_args())
	_engine_capture = EngineLogCapture.new(_on_engine_log)
	OS.add_logger(_engine_capture)


func _exit_tree() -> void:
	shutdown()


# --- Public API -----------------------------------------------------------------

func debug(category: StringName, message: String) -> void:
	write(LogLevel.Value.DEBUG, category, message)


func info(category: StringName, message: String) -> void:
	write(LogLevel.Value.INFO, category, message)


func warning(category: StringName, message: String) -> void:
	write(LogLevel.Value.WARNING, category, message)


func error(category: StringName, message: String) -> void:
	write(LogLevel.Value.ERROR, category, message)


func write(level: LogLevel.Value, category: StringName, message: String) -> void:
	if level < min_level:
		return
	var line: String = LogFormatter.format(level, category, message, Time.get_ticks_msec() - _start_msec)
	_mutex.lock()
	_buffer.append(line)
	_counts[level] += 1
	if _file != null:
		_file.store_line(line)
		if level >= LogLevel.Value.WARNING:
			_file.flush()
	_mutex.unlock()
	if console_enabled:
		if level >= LogLevel.Value.WARNING:
			printerr(line)
		else:
			print(line)


## Applies runtime configuration (called by the Settings service).
## A level given on the command line takes precedence over settings.
func configure(level: LogLevel.Value, file_logging: bool) -> void:
	if not _level_locked_by_cmdline:
		min_level = level
	if file_logging and _file == null:
		_open_log_file()
	elif not file_logging and _file != null:
		_close_log_file()


func get_recent_lines(count: int) -> PackedStringArray:
	_mutex.lock()
	var lines: PackedStringArray = _buffer.get_recent(count)
	_mutex.unlock()
	return lines


## Counts per level plus captured engine errors/warnings.
func get_stats() -> Dictionary:
	_mutex.lock()
	var stats: Dictionary = {
		"debug": _counts[LogLevel.Value.DEBUG],
		"info": _counts[LogLevel.Value.INFO],
		"warning": _counts[LogLevel.Value.WARNING],
		"error": _counts[LogLevel.Value.ERROR],
		"engine_errors": _engine_errors,
		"engine_warnings": _engine_warnings,
	}
	_mutex.unlock()
	return stats


func get_log_file_path() -> String:
	return _file_path


## Flushes and closes the file sink and detaches the engine logger. Idempotent.
func shutdown() -> void:
	if _engine_capture != null:
		OS.remove_logger(_engine_capture)
		_engine_capture = null
	_close_log_file()


# --- Internals ------------------------------------------------------------------

func _on_engine_log(is_warning: bool, text: String) -> void:
	_mutex.lock()
	if is_warning:
		_engine_warnings += 1
	else:
		_engine_errors += 1
	_buffer.append("[engine] %s %s" % ["warning:" if is_warning else "error:", text])
	_mutex.unlock()


func _apply_cmdline_overrides(args: PackedStringArray) -> void:
	for arg: String in args:
		if arg.begins_with("--log-level="):
			min_level = LogLevel.parse(arg.get_slice("=", 1), min_level)
			_level_locked_by_cmdline = true


func _open_log_file() -> void:
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	_rotate_old_files()
	var stamp: String = Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "_")
	var path: String = "%s/%s%s.log" % [LOG_DIR, LOG_FILE_PREFIX, stamp]
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("[Log] could not open log file %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	_mutex.lock()
	_file = file
	_file_path = path
	for line: String in _buffer.get_recent(_buffer.size()):
		_file.store_line(line)
	_file.flush()
	_mutex.unlock()


func _close_log_file() -> void:
	_mutex.lock()
	if _file != null:
		_file.flush()
		_file.close()
		_file = null
	_mutex.unlock()


## Keeps at most MAX_LOG_FILES - 1 previous log files (the new one makes MAX).
func _rotate_old_files() -> void:
	var files: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(LOG_DIR):
		if file_name.begins_with(LOG_FILE_PREFIX) and file_name.ends_with(".log"):
			files.append(file_name)
	files.sort()
	while files.size() >= MAX_LOG_FILES:
		DirAccess.remove_absolute("%s/%s" % [LOG_DIR, files[0]])
		files.remove_at(0)
