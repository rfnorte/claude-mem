class_name CampaignMapView
extends Control
## The campaign map (F9, CAMPAIGN.md §5): the parchment chart of the campaign
## (CampaignMapArt, at a whole scale) with its place names and one marker per
## chapter, joined by a dotted route in story order. A marker shows whether
## the chapter is done, open, locked or still in preparation (no mission yet);
## clicking one selects the chapter.

signal chapter_selected(index: int)

## Values of CampaignProgress.Status (the interface receives plain ints).
const LOCKED: int = 0
const AVAILABLE: int = 1
const COMPLETED: int = 2
const SCALE: int = 2
const MARKER_SIZE: Vector2 = Vector2(22, 22)
const ROUTE: Color = Color("5a4630")
const LABEL_INK: Color = Color("3a2a1a")
## Marker icon per status; a chapter in preparation has none of these.
const MARKER_ICONS: Array[StringName] = [&"chevron", &"banner", &"star"]

var markers: Array[Button] = []

var _campaign: CampaignDef = null
var _picture: PixelPicture = PixelPicture.new()
var _labels: Control = Control.new()
var _selected: int = -1


func _ready() -> void:
	_picture.factor = SCALE
	add_child(_picture)
	_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_labels)
	custom_minimum_size = Vector2(CampaignMapArt.SIZE * SCALE)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## `statuses`: mission id -> status (LOCKED, AVAILABLE, COMPLETED).
func show_campaign(campaign: CampaignDef, statuses: Dictionary[StringName, int]) -> void:
	_campaign = campaign
	_picture.texture = CampaignMapArt.texture(campaign)
	for child: Node in _labels.get_children():
		child.queue_free()
	markers.clear()
	for index: int in campaign.map_labels.size():
		var place: Label = Label.new()
		place.text = campaign.map_labels[index]
		place.add_theme_color_override(&"font_color", LABEL_INK)
		place.position = _at(campaign.map_label_positions[index]) - Vector2(0, 8)
		_labels.add_child(place)
	for index: int in campaign.chapters.size():
		_labels.add_child(_marker(index, campaign.chapters[index], statuses))
	queue_redraw()


## Status of a chapter: its first mission's status; -1 when it has no mission yet.
static func chapter_status(chapter: ChapterDef, statuses: Dictionary[StringName, int]) -> int:
	if chapter.missions.is_empty():
		return -1
	return statuses.get(chapter.missions[0].id, LOCKED)


func select(index: int) -> void:
	_selected = index
	for marker_index: int in markers.size():
		markers[marker_index].button_pressed = marker_index == index
	chapter_selected.emit(index)


func get_selected() -> int:
	return _selected


func _draw() -> void:
	if _campaign == null:
		return
	for index: int in range(1, _campaign.chapters.size()):
		var from: Vector2 = _at(_campaign.chapters[index - 1].map_position)
		var to: Vector2 = _at(_campaign.chapters[index].map_position)
		draw_dashed_line(from, to, ROUTE, 2.0, 6.0)


func _marker(index: int, chapter: ChapterDef, statuses: Dictionary[StringName, int]) -> Button:
	var status: int = chapter_status(chapter, statuses)
	var marker: Button = Button.new()
	marker.toggle_mode = true
	marker.focus_mode = Control.FOCUS_ALL
	marker.custom_minimum_size = MARKER_SIZE
	marker.size = MARKER_SIZE
	marker.position = _at(chapter.map_position) - MARKER_SIZE / 2.0
	marker.icon = UIAtlas.icon(MARKER_ICONS[status] if status >= 0 else &"time")
	marker.text = ""
	marker.tooltip_text = "%s · %s" % [tr(chapter.title_key), tr(chapter.date_key)]
	marker.modulate = Color(1, 1, 1, 0.55) if status == LOCKED or status < 0 else Color.WHITE
	marker.pressed.connect(select.bind(index))
	markers.append(marker)
	return marker


func _at(fraction: Vector2) -> Vector2:
	return (fraction * Vector2(CampaignMapArt.SIZE * SCALE)).floor()
