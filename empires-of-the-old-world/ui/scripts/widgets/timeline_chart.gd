class_name TimelineChart
extends Control
## Line chart of the match timeline (MatchStats samples): one line per player
## in its team colour, over an inset frame with faint guide lines. Draws in
## whole UI pixels (lines one pixel wide, square ends) to match the pixel art.

const PADDING: float = 6.0
const GUIDES: int = 4
const GUIDE_COLOUR: Color = Color(1, 1, 1, 0.08)

## player id -> samples (values, oldest first); colours by player id.
var _series: Dictionary[int, PackedFloat32Array] = {}
var _colours: Dictionary[int, Color] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_series(player: int, values: PackedFloat32Array, colour: Color) -> void:
	_series[player] = values
	_colours[player] = colour
	queue_redraw()


func clear() -> void:
	_series.clear()
	_colours.clear()
	queue_redraw()


## Highest value of all series (at least 1, so empty charts still scale).
func peak() -> float:
	var highest: float = 1.0
	for values: PackedFloat32Array in _series.values():
		for value: float in values:
			highest = maxf(highest, value)
	return highest


func _draw() -> void:
	var area: Rect2 = Rect2(Vector2.ONE * PADDING, size - Vector2.ONE * PADDING * 2.0)
	for guide: int in range(1, GUIDES):
		var y: float = roundf(area.position.y + area.size.y * guide / GUIDES)
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), GUIDE_COLOUR, 1.0)
	var highest: float = peak()
	for player: int in _series:
		var values: PackedFloat32Array = _series[player]
		if values.size() < 2:
			continue
		var points: PackedVector2Array = []
		for index: int in values.size():
			var x: float = area.position.x + area.size.x * index / float(values.size() - 1)
			var y: float = area.end.y - area.size.y * values[index] / highest
			points.append(Vector2(x, y).round())
		draw_polyline(points, _colours[player], 1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
