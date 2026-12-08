class_name HistoryCard
extends PanelContainer
## A page of history (F9, CAMPAIGN.md §4): the status badge (documented fact,
## tradition or legend, the game's invention), the heading and date, the text
## and its sources. Shown as a card when a mission fires a historical event
## (with a Close button) and, without the button, in the briefing.

signal closed

## Badge colour of each HistoryNoteDef.Status.
const STATUS_COLOURS: Array[Color] = [UISkin.INK_GREEN, UISkin.INK_GOLD, Color("d9a0ff")]
const WIDTH: float = 360.0

var close_button: Button = Button.new()

var _badge: Label = Label.new()
var _title: Label = Label.new()
var _date: Label = Label.new()
var _text: Label = Label.new()
var _source: Label = Label.new()


func _init(closable: bool = true) -> void:
	close_button.visible = closable


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 4)
	add_child(page)
	var head: HBoxContainer = HBoxContainer.new()
	_badge.add_theme_color_override(&"font_shadow_color", UISkin.SHADOW)
	head.add_child(_badge)
	var filler: Control = Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(filler)
	_date.theme_type_variation = UIThemeBuilder.DIM_LABEL
	head.add_child(_date)
	page.add_child(head)
	_title.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_title)
	for label: Label in [_text, _source]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(WIDTH - 24, 0)
		page.add_child(label)
	_source.theme_type_variation = UIThemeBuilder.DIM_LABEL
	close_button.text = "CAMPAIGN_CLOSE"
	close_button.icon = UIAtlas.icon(&"cancel")
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_button.pressed.connect(close)
	page.add_child(close_button)


## Fills the card with `note` (title, date, status, text, sources).
func show_note(note: HistoryNoteDef) -> void:
	show_entry(note.status, note.title_key, note.date_key, note.text_key, note.source_key)


## Same layout for any page of history (notes and Codex entries).
func show_entry(status: HistoryNoteDef.Status, title_key: String, date_key: String, text_key: String,
		source_key: String) -> void:
	_badge.text = HistoryNoteDef.status_key(status)
	_badge.add_theme_color_override(&"font_color", STATUS_COLOURS[status])
	_title.text = title_key
	_date.text = date_key
	_date.visible = not date_key.is_empty()
	_text.text = text_key
	_source.text = tr("HISTORY_SOURCES") % tr(source_key) if not source_key.is_empty() else ""
	_source.visible = not source_key.is_empty()


func get_badge_text() -> String:
	return _badge.text


func close() -> void:
	hide()
	closed.emit()
