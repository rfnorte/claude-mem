class_name ObjectivesPanel
extends PanelContainer
## Objectives of the running mission (F9, CAMPAIGN.md §4), top right under the
## top bar: primary objectives first, then the secondary ones (dimmer), each
## with its state (open, done, failed); the countdown of a mission timer above
## them. A row that changes state flashes. The panel can be folded (O).

## Values of MissionState.Objective (the interface receives plain ints).
const HIDDEN: int = 0
const ACTIVE: int = 1
const COMPLETED: int = 2
const FAILED: int = 3
const STATE_ICONS: Array[StringName] = [&"", &"chevron", &"star", &"skull"]
const STATE_COLOURS: Array[Color] = [UISkin.INK_DIM, UISkin.INK_LIGHT, UISkin.INK_GREEN, UISkin.INK_RED]
const WIDTH: float = 250.0

var fold_button: Button = Button.new()

var _rows: VBoxContainer = VBoxContainer.new()
var _timer_label: Label = Label.new()
## objective id -> last state shown (to flash changes).
var _shown: Dictionary[StringName, int] = {}
var _texts: PackedStringArray = []


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 3)
	add_child(page)
	var head: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	title.text = "MISSION_OBJECTIVES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	fold_button.text = "-"
	fold_button.tooltip_text = "MISSION_OBJECTIVES_FOLD"
	fold_button.focus_mode = Control.FOCUS_NONE
	fold_button.pressed.connect(toggle_folded)
	head.add_child(fold_button)
	page.add_child(head)
	_timer_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_timer_label.add_theme_color_override(&"font_color", UISkin.INK_GOLD)
	_timer_label.hide()
	page.add_child(_timer_label)
	_rows.add_theme_constant_override(&"separation", 2)
	page.add_child(_rows)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"toggle_objectives"):
		toggle_folded()
		get_viewport().set_input_as_handled()


## `rows`: [{text_key, primary, state}] in data order; hidden objectives are not shown.
func set_objectives(rows: Array[Dictionary]) -> void:
	for child: Node in _rows.get_children():
		child.queue_free()
	_texts.clear()
	for primary: bool in [true, false]:
		for row: Dictionary in rows:
			var is_primary: bool = row["primary"]
			var state: int = row["state"]
			if is_primary == primary and state != HIDDEN:
				_add_row(row, state, is_primary)


## Countdown "<label>: m:ss"; an empty label hides it.
func set_timer(label_key: String, seconds: int) -> void:
	_timer_label.visible = not label_key.is_empty()
	_timer_label.text = "%s %s" % [tr(label_key), UIFormat.clock(maxi(seconds, 0))]


func get_timer_text() -> String:
	return _timer_label.text if _timer_label.visible else ""


## Translated texts of the rows shown, in order.
func get_texts() -> PackedStringArray:
	return _texts


func toggle_folded() -> void:
	_rows.visible = not _rows.visible
	fold_button.text = "-" if _rows.visible else "+"


func _add_row(row: Dictionary, state: int, primary: bool) -> void:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 4)
	var icon: PixelPicture = PixelPicture.new()
	icon.texture = UIAtlas.icon(STATE_ICONS[state])
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(icon)
	var label: Label = Label.new()
	var text: String = tr(str(row["text_key"]))
	label.text = text if primary else "%s %s" % [tr("MISSION_SECONDARY"), text]
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 40, 0)
	label.add_theme_color_override(&"font_color", STATE_COLOURS[state] if primary or state != ACTIVE else UISkin.INK_DIM)
	line.add_child(label)
	_rows.add_child(line)
	_texts.append(label.text)
	var key: StringName = StringName(str(row["text_key"]))
	if _shown.get(key, state) != state:
		UIAnim.pop(line)
	_shown[key] = state
