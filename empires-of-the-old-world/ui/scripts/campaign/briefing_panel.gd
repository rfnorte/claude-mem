class_name BriefingPanel
extends VBoxContainer
## Briefing of a mission (F9, CAMPAIGN.md §4): title, place and date, the
## briefing, the people of the mission (portrait, name, role and whether they
## are historical) and its history notes, each marked as documented fact,
## tradition or invention; then the difficulty and Start.

signal start_requested(mission_id: StringName, difficulty: int)
signal back_requested

const DIFFICULTY_KEYS: PackedStringArray = ["AI_EASY", "AI_NORMAL", "AI_HARD"]
const PORTRAIT_SCALE: int = 2

var difficulty_option: OptionButton = OptionButton.new()
var start_button: Button = Button.new()
var back_button: Button = Button.new()

var _mission: MissionDef = null
var _title: Label = Label.new()
var _when: Label = Label.new()
var _briefing: Label = Label.new()
var _people: HBoxContainer = HBoxContainer.new()
var _notes: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	_title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	add_child(_title)
	_when.theme_type_variation = UIThemeBuilder.DIM_LABEL
	_when.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_when)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 8)
	scroll.add_child(body)
	_briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_briefing.custom_minimum_size = Vector2(560, 0)
	body.add_child(_briefing)
	body.add_child(_heading("BRIEFING_PEOPLE"))
	_people.add_theme_constant_override(&"separation", 10)
	body.add_child(_people)
	body.add_child(_heading("BRIEFING_HISTORY"))
	_notes.add_theme_constant_override(&"separation", 6)
	body.add_child(_notes)
	add_child(_footer())


func show_mission(mission: MissionDef, difficulty: int) -> void:
	_mission = mission
	_title.text = mission.title_key
	_when.text = "%s · %s" % [tr(mission.place_key), tr(mission.date_key)]
	_briefing.text = mission.briefing_key
	for child: Node in _people.get_children() + _notes.get_children():
		child.queue_free()
	for person: CharacterDef in mission.characters:
		_people.add_child(_person(person))
	for note: HistoryNoteDef in mission.history:
		var card: HistoryCard = HistoryCard.new(false)
		_notes.add_child(card)
		card.show_note(note)
	difficulty_option.select(clampi(difficulty, 0, DIFFICULTY_KEYS.size() - 1))


func get_mission() -> MissionDef:
	return _mission


func focus_default() -> void:
	start_button.grab_focus()


func _footer() -> HBoxContainer:
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 8)
	back_button.text = "SETUP_BACK"
	back_button.icon = UIAtlas.icon(&"retreat")
	back_button.pressed.connect(back_requested.emit)
	footer.add_child(back_button)
	var filler: Control = Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(filler)
	var label: Label = Label.new()
	label.text = "BRIEFING_DIFFICULTY"
	footer.add_child(label)
	for key: String in DIFFICULTY_KEYS:
		difficulty_option.add_item(key)
	footer.add_child(difficulty_option)
	start_button.text = "BRIEFING_START"
	start_button.icon = UIAtlas.icon(&"sword")
	start_button.pressed.connect(func() -> void:
		if _mission != null:
			start_requested.emit(_mission.id, difficulty_option.selected))
	footer.add_child(start_button)
	return footer


func _person(person: CharacterDef) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	var frame: PanelContainer = PanelContainer.new()
	frame.theme_type_variation = UIThemeBuilder.INSET_PANEL
	var picture: PixelPicture = PixelPicture.new()
	picture.factor = PORTRAIT_SCALE
	picture.texture = CharacterPortraitArt.texture(person)
	frame.add_child(picture)
	row.add_child(frame)
	var column: VBoxContainer = VBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = person.name_key
	name_label.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	column.add_child(name_label)
	var role: Label = Label.new()
	role.text = person.role_key
	role.theme_type_variation = UIThemeBuilder.DIM_LABEL
	column.add_child(role)
	var badge: Label = Label.new()
	badge.text = HistoryNoteDef.status_key(person.status)
	badge.add_theme_color_override(&"font_color", HistoryCard.STATUS_COLOURS[person.status])
	column.add_child(badge)
	row.add_child(column)
	row.tooltip_text = person.bio_key
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	return row


func _heading(key: String) -> Label:
	var label: Label = Label.new()
	label.text = key
	label.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	return label
