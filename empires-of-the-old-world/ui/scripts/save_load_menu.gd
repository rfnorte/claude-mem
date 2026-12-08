class_name SaveLoadMenu
extends Control
## Save/load screen (F10, GDD §13): the slots with what each holds (name, date
## and time, civilizations, map, mode, time played), a name for a new save,
## confirmation before overwriting or deleting, and the result of the last
## action. Shows rows prepared by the shell (SaveListing) and emits intents only.

signal save_requested(slot: StringName, title: String)
signal load_requested(slot: StringName)
signal delete_requested(slot: StringName)
signal closed

enum Mode { SAVE, LOAD }

const PANEL_SIZE: Vector2 = Vector2(620, 360)
const LIST_WIDTH: float = 250.0
const TITLE_MAX: int = 40
const DETAIL_FIELDS: Array[String] = ["when", "civs", "map", "mode", "played"]
const DETAIL_KEYS: Dictionary[String, String] = {
	"when": "SAVE_FIELD_WHEN", "civs": "SAVE_FIELD_CIVS", "map": "SAVE_FIELD_MAP", "mode": "SAVE_FIELD_MODE",
	"played": "SAVE_FIELD_PLAYED",
}

var mode: Mode = Mode.LOAD
var title_label: Label = Label.new()
var name_edit: LineEdit = LineEdit.new()
var action_button: Button = Button.new()
var delete_button: Button = Button.new()
var back_button: Button = Button.new()
var status_label: Label = Label.new()

var _rows: Array[Dictionary] = []
var _slot_buttons: Array[Button] = []
var _slot_list: VBoxContainer = VBoxContainer.new()
var _name_row: VBoxContainer = VBoxContainer.new()
var _detail_values: Dictionary[String, Label] = {}
var _selected: int = -1
## The slot whose overwrite or deletion waits for a second press ("" when none).
var _confirming: StringName = &""
var _confirming_delete: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	centre.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	title_label.theme_type_variation = &"TitleLabel"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title_label)
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 12)
	column.add_child(body)
	body.add_child(_build_list())
	body.add_child(_build_details())
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	column.add_child(status_label)
	column.add_child(_build_buttons())
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Opens the screen to save or load, listing `rows` (SaveListing.rows).
func open(open_mode: Mode, rows: Array[Dictionary]) -> void:
	mode = open_mode
	title_label.text = "SAVE_TITLE_SAVE" if mode == Mode.SAVE else "SAVE_TITLE_LOAD"
	action_button.text = "SAVE_ACTION_SAVE" if mode == Mode.SAVE else "SAVE_ACTION_LOAD"
	_name_row.visible = mode == Mode.SAVE
	status_label.text = ""
	_selected = -1
	set_rows(rows)
	show()
	UIAnim.fade_in(self)
	if not _slot_buttons.is_empty():
		_select(_first_selectable())
	back_button.grab_focus()


## Replaces the rows (after a save or a deletion), keeping the selected slot.
func set_rows(rows: Array[Dictionary]) -> void:
	var keep: StringName = selected_slot()
	_rows = rows
	for button: Button in _slot_buttons:
		button.queue_free()
	_slot_buttons.clear()
	for index: int in _rows.size():
		_slot_buttons.append(_make_slot_button(index))
	var again: int = _index_of(keep)
	_select(again if again >= 0 else _first_selectable())


func close() -> void:
	if not visible:
		return
	hide()
	_clear_confirmation()
	closed.emit()


func is_open() -> bool:
	return visible


## Shows the result of the last action (already translated).
func show_status(text: String, ok: bool) -> void:
	status_label.text = text
	status_label.modulate = UISkin.INK_LIGHT if ok else UISkin.INK_RED


func selected_slot() -> StringName:
	return _rows[_selected]["slot"] if _selected >= 0 and _selected < _rows.size() else &""


func get_row_count() -> int:
	return _rows.size()


## Selects the row of `slot` (tests and keyboard users); false when it is not listed.
func select_slot(slot: StringName) -> bool:
	var index: int = _index_of(slot)
	if index < 0:
		return false
	_select(index)
	return true


func press_action() -> void:
	var slot: StringName = selected_slot()
	if slot.is_empty():
		return
	var row: Dictionary = _rows[_selected]
	if mode == Mode.LOAD:
		if row["filled"] or row["damaged"]:  # a damaged one is reported and set aside by the shell
			load_requested.emit(slot)
		return
	if row["filled"] and (_confirming != slot or _confirming_delete):
		_ask_confirmation(slot, false)
		return
	_clear_confirmation()
	save_requested.emit(slot, name_edit.text.strip_edges())


func press_delete() -> void:
	var slot: StringName = selected_slot()
	if slot.is_empty() or not (_rows[_selected]["filled"] or _rows[_selected]["damaged"]):
		return
	if _confirming != slot or not _confirming_delete:
		_ask_confirmation(slot, true)
		return
	_clear_confirmation()
	delete_requested.emit(slot)


func _build_list() -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(LIST_WIDTH, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_slot_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slot_list.add_theme_constant_override(&"separation", 3)
	scroll.add_child(_slot_list)
	return scroll


func _build_details() -> VBoxContainer:
	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override(&"separation", 4)
	for field: String in DETAIL_FIELDS:
		var line: HBoxContainer = HBoxContainer.new()
		var caption: Label = Label.new()
		caption.text = DETAIL_KEYS[field]
		caption.theme_type_variation = UIThemeBuilder.DIM_LABEL
		caption.custom_minimum_size = Vector2(110, 0)
		var value: Label = Label.new()
		value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_detail_values[field] = value
		line.add_child(caption)
		line.add_child(value)
		details.add_child(line)
	var name_caption: Label = Label.new()
	name_caption.text = "SAVE_FIELD_NAME"
	name_caption.theme_type_variation = UIThemeBuilder.DIM_LABEL
	name_edit.max_length = TITLE_MAX
	name_edit.placeholder_text = "SAVE_NAME_PLACEHOLDER"
	name_edit.text_submitted.connect(func(_text: String) -> void: press_action())
	_name_row.add_child(name_caption)
	_name_row.add_child(name_edit)
	details.add_child(_name_row)
	return details


func _build_buttons() -> HBoxContainer:
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override(&"separation", 8)
	var entries: Array[Array] = [[delete_button, "SAVE_ACTION_DELETE", &"cancel", press_delete],
		[back_button, "SAVE_ACTION_BACK", &"retreat", close], [action_button, "SAVE_ACTION_LOAD", &"time", press_action]]
	for entry: Array in entries:
		var button: Button = entry[0]
		button.text = entry[1]
		var icon_id: StringName = entry[2]
		button.icon = UIAtlas.icon(icon_id)
		button.custom_minimum_size = Vector2(120, 26)
		var action: Callable = entry[3]
		button.pressed.connect(action)
		buttons.add_child(button)
	return buttons


func _make_slot_button(index: int) -> Button:
	var row: Dictionary = _rows[index]
	var button: Button = Button.new()
	button.toggle_mode = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size = Vector2(0, 32)
	var label: String = row["label"]
	var title: String = row["title"]
	if row["filled"] or row["damaged"]:
		button.text = "%s · %s\n%s" % [label, title, row["when"]]
	else:
		button.text = "%s · %s" % [label, tr("SAVE_EMPTY")]
	button.disabled = mode == Mode.LOAD and not row["filled"] and not row["damaged"]
	button.pressed.connect(_select.bind(index))
	_slot_list.add_child(button)
	return button


func _select(index: int) -> void:
	_selected = index
	for other: int in _slot_buttons.size():
		_slot_buttons[other].set_pressed_no_signal(other == index)
	_clear_confirmation()
	var row: Dictionary = _rows[index] if index >= 0 and index < _rows.size() else {}
	for field: String in DETAIL_FIELDS:
		_detail_values[field].text = str(row.get(field, ""))
	if mode == Mode.SAVE and row.get("filled", false):
		name_edit.text = row["title"]
	elif mode == Mode.SAVE:
		name_edit.text = ""
	var filled: bool = row.get("filled", false)
	action_button.disabled = index < 0 or (mode == Mode.LOAD and not filled and not row.get("damaged", false))
	delete_button.disabled = index < 0 or not (filled or row.get("damaged", false))


func _ask_confirmation(slot: StringName, deleting: bool) -> void:
	_confirming = slot
	_confirming_delete = deleting
	show_status(tr("SAVE_CONFIRM_DELETE" if deleting else "SAVE_CONFIRM_OVERWRITE"), false)
	(delete_button if deleting else action_button).text = "SAVE_ACTION_CONFIRM"


func _clear_confirmation() -> void:
	_confirming = &""
	_confirming_delete = false
	delete_button.text = "SAVE_ACTION_DELETE"
	action_button.text = "SAVE_ACTION_SAVE" if mode == Mode.SAVE else "SAVE_ACTION_LOAD"


func _index_of(slot: StringName) -> int:
	for index: int in _rows.size():
		if _rows[index]["slot"] == slot:
			return index
	return -1


func _first_selectable() -> int:
	for index: int in _rows.size():
		if mode == Mode.SAVE or _rows[index]["filled"] or _rows[index]["damaged"]:
			return index
	return -1
