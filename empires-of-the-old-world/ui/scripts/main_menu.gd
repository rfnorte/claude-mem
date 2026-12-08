class_name MainMenu
extends Control
## Temporary main menu (F0.1): New game, Continue, Options, Quit; (F6) the
## civilizations of the player and of the opponent and (F7) the AI opponent's
## difficulty (or none: the sandbox) for the next new game.
## Emits intent signals only; the application shell decides what happens.

signal new_game_requested
signal civilizations_changed(player_civ: StringName, enemy_civ: StringName)
signal ai_changed(level: StringName)
signal continue_requested
signal options_requested
signal quit_requested

@onready var new_game_button: Button = %NewGameButton
@onready var continue_button: Button = %ContinueButton
@onready var options_button: Button = %OptionsButton
@onready var quit_button: Button = %QuitButton
@onready var _version_label: Label = %VersionLabel

## Civilization ids in the order of the option lists (first: no civilization).
var _civ_ids: Array[StringName] = [&""]
var player_civ_option: OptionButton = null
var enemy_civ_option: OptionButton = null
## AI levels in the order of the option list (MapRequest ids; "none" first).
var _ai_levels: Array[StringName] = [MapRequest.AI_NONE]
var ai_option: OptionButton = null


func _ready() -> void:
	new_game_button.pressed.connect(new_game_requested.emit)
	continue_button.pressed.connect(continue_requested.emit)
	options_button.pressed.connect(options_requested.emit)
	quit_button.pressed.connect(quit_requested.emit)
	_version_label.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	set_continue_available(false)
	_add_civ_options()


## Selects the AI level shown (MapRequest id; unknown -> none).
func set_ai(level: StringName) -> void:
	ai_option.select(maxi(_ai_levels.find(level), 0))


## Selects the civilizations shown (ids of data/civilizations; unknown -> none).
func set_civilizations(player_civ: StringName, enemy_civ: StringName) -> void:
	player_civ_option.select(maxi(_civ_ids.find(player_civ), 0))
	enemy_civ_option.select(maxi(_civ_ids.find(enemy_civ), 0))


func _add_civ_options() -> void:
	var civs: DefCatalog = World.load_civ_defs()
	var civ_keys: PackedStringArray = ["CIV_NONE"]
	for civ_id: StringName in civs.ids():
		_civ_ids.append(civ_id)
		civ_keys.append((civs.get_by_id(civ_id) as CivilizationDef).name_key)
	var emit_civs: Callable = func(_index: int) -> void:
		civilizations_changed.emit(_civ_ids[player_civ_option.selected], _civ_ids[enemy_civ_option.selected])
	player_civ_option = _option_row("MENU_CIV_PLAYER", civ_keys, emit_civs)
	enemy_civ_option = _option_row("MENU_CIV_ENEMY", civ_keys, emit_civs)
	var ai_keys: PackedStringArray = ["AI_NONE"]
	for level: String in MapRequest.AI_LEVELS:
		_ai_levels.append(StringName(level))
		ai_keys.append("AI_" + level.to_upper())
	ai_option = _option_row("MENU_AI", ai_keys, func(index: int) -> void: ai_changed.emit(_ai_levels[index]))


## A labelled option list placed above the New game button.
func _option_row(label_key: String, item_keys: PackedStringArray, on_selected: Callable) -> OptionButton:
	var items: Node = new_game_button.get_parent()
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = label_key
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var option: OptionButton = OptionButton.new()
	for key: String in item_keys:
		option.add_item(key)
	option.item_selected.connect(on_selected)
	row.add_child(option)
	items.add_child(row)
	items.move_child(row, new_game_button.get_index())
	return option


func set_continue_available(available: bool) -> void:
	continue_button.disabled = not available
	continue_button.tooltip_text = "" if available else "MENU_CONTINUE_UNAVAILABLE"


func focus_default_button() -> void:
	if not continue_button.disabled:
		continue_button.grab_focus()
	else:
		new_game_button.grab_focus()
