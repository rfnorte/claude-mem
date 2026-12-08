class_name BattleSetup
extends PanelContainer
## Battle set-up (free battle against the AI, GDD §2): the player's
## civilization chosen from emblem cards with its details sheet, the opponent's
## civilization and difficulty, and the map (type, size, seed). Shows a
## MapRequest-like state and emits it; the application shell owns the request.

signal civilizations_changed(player_civ: StringName, enemy_civ: StringName)
signal ai_changed(level: StringName)
signal map_changed(template: int, size: int, map_seed: int)
signal start_requested
signal back_requested

## Templates offered in the menu: the GDD §10 map types (F10), then the
## technical ones (test_pattern stays a command-line debug map).
const MENU_TEMPLATES: Array[int] = [
	MapRequest.Template.DANUBE_PLAINS, MapRequest.Template.FJORDS, MapRequest.Template.YELLOW_RIVER,
	MapRequest.Template.ANATOLIAN_HILLS, MapRequest.Template.ARENA, MapRequest.Template.CONTINENTAL,
	MapRequest.Template.FLAT,
]
const MENU_SIZES: Array[int] = [96, 128, 160]
const SIZE_KEYS: Dictionary[int, String] = {96: "SETUP_SIZE_SMALL", 128: "SETUP_SIZE_MEDIUM", 160: "SETUP_SIZE_LARGE"}
const CARD_SIZE: Vector2 = Vector2(96, 64)
const FIELD_WIDTH: float = 150.0

var start_button: Button = Button.new()
var back_button: Button = Button.new()
var enemy_civ_option: OptionButton = OptionButton.new()
var ai_option: OptionButton = OptionButton.new()
var template_option: OptionButton = OptionButton.new()
var size_option: OptionButton = OptionButton.new()
var seed_edit: LineEdit = LineEdit.new()
## Description of the selected map type and the civilization it favours.
var map_note: Label = Label.new()

var _civs: DefCatalog = World.load_civ_defs()
## Player cards, in catalog order; enemy options: "" (none) first.
var _civ_ids: Array[StringName] = []
var _cards: Array[Button] = []
var _enemy_ids: Array[StringName] = [&""]
var _ai_levels: Array[StringName] = [MapRequest.AI_NONE]
var _templates: Array[int] = []
var _sizes: Array[int] = []
var _player_civ: StringName = &""
var _details: CivDetails = CivDetails.new()


func _init() -> void:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 8)
	add_child(page)
	page.add_child(_title())
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_player_column())
	body.add_child(_settings_column())
	page.add_child(body)
	page.add_child(_footer())


func _title() -> Label:
	var title: Label = Label.new()
	title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	title.text = "SETUP_TITLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return title


func _player_column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_heading("SETUP_YOUR_CIV"))
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override(&"separation", 6)
	var group: ButtonGroup = ButtonGroup.new()
	for civ_id: StringName in _civs.ids():
		var civ: CivilizationDef = _civs.get_by_id(civ_id) as CivilizationDef
		var card: Button = _card(civ)
		card.pressed.connect(_on_card_pressed.bind(civ_id))
		card.button_group = group
		cards.add_child(card)
		_civ_ids.append(civ_id)
		_cards.append(card)
	column.add_child(cards)
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_details)
	return column


## A toggle card: the civilization's emblem at ×2 over its name.
func _card(civ: CivilizationDef) -> Button:
	var card: Button = Button.new()
	card.theme_type_variation = UIThemeBuilder.SLOT_BUTTON
	card.toggle_mode = true
	card.custom_minimum_size = CARD_SIZE
	card.tooltip_text = civ.motto_key
	var content: VBoxContainer = VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override(&"separation", 1)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var emblem: PixelPicture = PixelPicture.new()
	emblem.texture = UIAtlas.icon(StringName("civ_" + String(civ.architecture)))
	emblem.factor = 2
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(emblem)
	var label: Label = Label.new()
	label.text = civ.name_key
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(label)
	card.add_child(content)
	return card


func _settings_column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(290, 0)
	column.add_child(_heading("SETUP_OPPONENT"))
	enemy_civ_option.add_item("CIV_NONE")
	for civ_id: StringName in _civs.ids():
		_enemy_ids.append(civ_id)
		enemy_civ_option.add_item((_civs.get_by_id(civ_id) as CivilizationDef).name_key)
	enemy_civ_option.item_selected.connect(func(_index: int) -> void: _emit_civs())
	column.add_child(_row("MENU_CIV_ENEMY", enemy_civ_option))
	ai_option.add_item("AI_NONE")
	for level: String in MapRequest.AI_LEVELS:
		_ai_levels.append(StringName(level))
		ai_option.add_item("AI_" + level.to_upper())
	ai_option.item_selected.connect(func(index: int) -> void: ai_changed.emit(_ai_levels[index]))
	column.add_child(_row("MENU_AI", ai_option))
	column.add_child(_heading("SETUP_MAP"))
	template_option.item_selected.connect(func(_index: int) -> void:
		_show_map_note()
		_emit_map())
	size_option.item_selected.connect(func(_index: int) -> void: _emit_map())
	column.add_child(_row("SETUP_MAP_TYPE", template_option))
	map_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_note.custom_minimum_size = Vector2(FIELD_WIDTH * 1.8, 0)
	map_note.theme_type_variation = UIThemeBuilder.DIM_LABEL
	column.add_child(map_note)
	column.add_child(_row("SETUP_MAP_SIZE", size_option))
	seed_edit.placeholder_text = "SETUP_SEED_RANDOM"
	seed_edit.max_length = 6
	seed_edit.text_changed.connect(_on_seed_changed)
	column.add_child(_row("SETUP_SEED", seed_edit))
	return column


func _footer() -> HBoxContainer:
	var footer: HBoxContainer = HBoxContainer.new()
	back_button.text = "SETUP_BACK"
	back_button.custom_minimum_size = Vector2(120, 26)
	back_button.pressed.connect(back_requested.emit)
	footer.add_child(back_button)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	start_button.text = "SETUP_START"
	start_button.icon = UIAtlas.icon(&"sword")
	start_button.custom_minimum_size = Vector2(180, 26)
	start_button.pressed.connect(start_requested.emit)
	footer.add_child(start_button)
	return footer


func _heading(key: String) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	label.text = key
	return label


func _row(key: String, field: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = key
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	field.custom_minimum_size.x = FIELD_WIDTH
	row.add_child(field)
	return row


# --- State ------------------------------------------------------------------------

## Shows the request's civilizations (unknown player civ: the first card).
func set_civilizations(player_civ: StringName, enemy_civ: StringName) -> void:
	_select_player(player_civ if _civ_ids.has(player_civ) else _civ_ids[0])
	enemy_civ_option.select(maxi(_enemy_ids.find(enemy_civ), 0))


func set_ai(level: StringName) -> void:
	ai_option.select(maxi(_ai_levels.find(level), 0))


## Shows the map of the request; `map_seed` < 0: a new random seed per battle.
func set_map(template: int, map_size: int, map_seed: int) -> void:
	_templates.assign(MENU_TEMPLATES)
	if not _templates.has(template):
		_templates.append(template)
	template_option.clear()
	for item: int in _templates:
		template_option.add_item("MAP_" + MapRequest.template_name(item).to_upper())
	template_option.select(_templates.find(template))
	_show_map_note()
	_sizes.assign(MENU_SIZES)
	if not _sizes.has(map_size):
		_sizes.append(map_size)
	size_option.clear()
	for item: int in _sizes:
		size_option.add_item(SIZE_KEYS[item] if SIZE_KEYS.has(item) else "%d × %d" % [item, item])
		size_option.set_item_metadata(size_option.item_count - 1, item)
	size_option.select(_sizes.find(map_size))
	seed_edit.text = "" if map_seed < 0 else str(map_seed)


func get_player_civ() -> StringName:
	return _player_civ


## The card of `civ_id` (null when unknown), for tests and focus.
func card_for(civ_id: StringName) -> Button:
	var index: int = _civ_ids.find(civ_id)
	return _cards[index] if index >= 0 else null


func focus_default() -> void:
	start_button.grab_focus()


func _select_player(civ_id: StringName) -> void:
	_player_civ = civ_id
	var card: Button = card_for(civ_id)
	if card != null:
		card.set_pressed_no_signal(true)
	_details.show_civ(_civs.get_by_id(civ_id) as CivilizationDef)


func _on_card_pressed(civ_id: StringName) -> void:
	_select_player(civ_id)
	_emit_civs()


func _on_seed_changed(text: String) -> void:
	var digits: String = ""
	for character: String in text:
		if character >= "0" and character <= "9":
			digits += character
	if digits != text:
		seed_edit.text = digits
		seed_edit.caret_column = digits.length()
	_emit_map()


func _emit_civs() -> void:
	civilizations_changed.emit(_player_civ, _enemy_ids[maxi(enemy_civ_option.selected, 0)])


func _show_map_note() -> void:
	var template: MapRequest.Template = _templates[maxi(template_option.selected, 0)] as MapRequest.Template
	var def: MapTypeDef = MapGenerator.map_type(template)
	var key: String = "MAP_%s_DESC" % MapRequest.template_name(template).to_upper()
	var text: String = tr(key) if def == null else tr(def.description_key)
	if def != null and not def.favoured_civ.is_empty():
		var civ: CivilizationDef = _civs.get_by_id(def.favoured_civ) as CivilizationDef
		text += "\n" + tr("SETUP_MAP_FAVOURS") % tr(civ.name_key)
	map_note.text = text


func _emit_map() -> void:
	var map_seed: int = seed_edit.text.to_int() if not seed_edit.text.is_empty() else -1
	map_changed.emit(_templates[maxi(template_option.selected, 0)], _sizes[maxi(size_option.selected, 0)], map_seed)
