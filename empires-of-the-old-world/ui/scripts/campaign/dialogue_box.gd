class_name DialogueBox
extends PanelContainer
## Dialogues of a mission (F9, CAMPAIGN.md §4): one line at a time with the
## speaker's portrait (CharacterPortraitArt), name and role; a click, Space or
## Enter shows the next line, Esc skips the rest. Dialogues fired while one is
## shown wait their turn. A pausing dialogue holds the simulation while it is
## open (the session listens to `closed`).

signal closed(dialogue_id: StringName, pause: bool)

const PORTRAIT_SCALE: int = 3
const WIDTH: float = 520.0

var next_button: Button = Button.new()

var _mission: MissionDef = null
## [DialogueDef, pause] waiting to be shown (the first is open).
var _queue: Array[Array] = []
var _line: int = 0
var _portrait: PixelPicture = PixelPicture.new()
var _portrait_frame: PanelContainer = PanelContainer.new()
var _name: Label = Label.new()
var _role: Label = Label.new()
var _text: Label = Label.new()


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_portrait_frame.theme_type_variation = UIThemeBuilder.INSET_PANEL
	_portrait.factor = PORTRAIT_SCALE
	_portrait_frame.add_child(_portrait)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait_frame)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	_name.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	head.add_child(_name)
	_role.theme_type_variation = UIThemeBuilder.DIM_LABEL
	head.add_child(_role)
	column.add_child(head)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(WIDTH - 150, 48)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	next_button.text = "DIALOGUE_NEXT"
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	next_button.pressed.connect(advance)
	column.add_child(next_button)
	hide()


func set_mission(mission: MissionDef) -> void:
	_mission = mission
	_queue.clear()
	hide()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_accept"):
		advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		skip()
		get_viewport().set_input_as_handled()


## Queues the dialogue `dialogue_id` of the mission (ignored when unknown or empty).
func play(dialogue_id: StringName, pause: bool) -> void:
	var dialogue: DialogueDef = _mission.get_dialogue(dialogue_id) if _mission != null else null
	if dialogue == null or dialogue.lines.is_empty():
		closed.emit(dialogue_id, pause)
		return
	_queue.append([dialogue, pause])
	if _queue.size() == 1:
		_line = 0
		_show_line()
		show()
		UIAnim.fade_in(self)


## Next line, or the next dialogue waiting, or closes.
func advance() -> void:
	if _queue.is_empty():
		return
	var dialogue: DialogueDef = _queue[0][0]
	_line += 1
	if _line < dialogue.lines.size():
		_show_line()
		return
	_finish_current()


## Skips the rest of the open dialogue.
func skip() -> void:
	if not _queue.is_empty():
		_finish_current()


func is_open() -> bool:
	return visible and not _queue.is_empty()


func get_speaker_text() -> String:
	return _name.text


func get_line_text() -> String:
	return _text.text


func _finish_current() -> void:
	var finished: Array = _queue.pop_front()
	var dialogue: DialogueDef = finished[0]
	var pause: bool = finished[1]
	_line = 0
	if _queue.is_empty():
		hide()
	else:
		_show_line()
	closed.emit(dialogue.id, pause)


func _show_line() -> void:
	var dialogue: DialogueDef = _queue[0][0]
	var line: DialogueLineDef = dialogue.lines[_line]
	var person: CharacterDef = _mission.get_character(line.speaker)
	_portrait_frame.visible = person != null
	_portrait.texture = CharacterPortraitArt.texture(person)
	_name.text = person.name_key if person != null else "DIALOGUE_NARRATOR"
	_role.text = person.role_key if person != null else ""
	_text.text = line.text_key
	var last: bool = _line == dialogue.lines.size() - 1 and _queue.size() == 1
	next_button.text = "DIALOGUE_CLOSE" if last else "DIALOGUE_NEXT"
