class_name LogBuffer
extends RefCounted
## Fixed-capacity ring buffer of formatted log lines (most recent kept).
## Not thread-safe by itself: the Log service guards it with a mutex.

var _capacity: int
var _lines: PackedStringArray = []
var _start: int = 0


func _init(capacity: int = 500) -> void:
	_capacity = maxi(capacity, 1)


func append(line: String) -> void:
	if _lines.size() < _capacity:
		_lines.append(line)
		return
	_lines[_start] = line
	_start = (_start + 1) % _capacity


func size() -> int:
	return _lines.size()


func get_capacity() -> int:
	return _capacity


## Returns up to `count` most recent lines, oldest first.
func get_recent(count: int) -> PackedStringArray:
	var result: PackedStringArray = []
	var available: int = _lines.size()
	var take: int = clampi(count, 0, available)
	for i: int in range(available - take, available):
		result.append(_lines[(_start + i) % available])
	return result


func clear() -> void:
	_lines.clear()
	_start = 0
