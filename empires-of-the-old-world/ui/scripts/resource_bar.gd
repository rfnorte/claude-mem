class_name ResourceBar
extends HBoxContainer
## Top-bar stock of the local player (ECONOMY.md §1, §7): food, wood, stone,
## gold and population used/cap, and (F6) the civilization, the age and a button
## that opens the technology tree (the HUD may move those two into a container of
## its own, see move_age_row_to). Read-only view of a PlayerState; refreshed by
## the session a few times per second.

signal tech_tree_requested

const TYPES: Array[StringName] = [&"food", &"wood", &"stone", &"gold"]
const COLORS: Dictionary[StringName, Color] = {
	&"food": Color("e0a060"), &"wood": Color("b88a52"), &"stone": Color("c8c2b8"), &"gold": Color("f0cc48"),
}

var _player: PlayerState = null
var _labels: Dictionary[StringName, Label] = {}
var _population_label: Label = null
var _world: World = null
var _age_label: Label = null
var _tree_button: Button = null


func _ready() -> void:
	add_theme_constant_override(&"separation", 18)
	for resource_type: StringName in TYPES:
		_labels[resource_type] = _add_label(COLORS[resource_type])
	_population_label = _add_label(Color.WHITE)
	_age_label = _add_label(Color("e8dcc0"))
	_tree_button = Button.new()
	_tree_button.text = "COMMAND_TECH_TREE"
	_tree_button.focus_mode = Control.FOCUS_NONE
	_tree_button.pressed.connect(tech_tree_requested.emit)
	add_child(_tree_button)
	refresh()


## Moves the civilization/age label and the tech tree button into `container`
## (the top bar has no room for them at 1280×720).
func move_age_row_to(container: Container) -> void:
	for control: Control in [_age_label, _tree_button]:
		control.reparent(container)


func set_player(player: PlayerState, world: World = null) -> void:
	_player = player
	_world = world
	refresh()


func refresh() -> void:
	if _population_label == null:
		return
	for resource_type: StringName in TYPES:
		var amount: int = _player.stock.amount(resource_type) if _player != null else 0
		_labels[resource_type].text = tr("RESOURCE_" + String(resource_type).to_upper()) % amount
	var used: int = _player.population_used if _player != null else 0
	var cap: int = _player.population_cap if _player != null else 0
	_population_label.text = tr("RESOURCE_POPULATION") % [used, cap]
	_population_label.modulate = Color(1.0, 0.55, 0.45) if _player != null and used >= cap else Color.WHITE
	_age_label.text = "" if _player == null or _world == null else "%s · %s" % [
		TechTexts.civ_name(_world, _player.civ), tr("HUD_AGE") % TechTexts.age_name(_player.age)]


## "Byzantines · Age: Foundation" (empty before a match).
func get_age_text() -> String:
	return _age_label.text if _age_label != null else ""


func get_text(resource_type: StringName) -> String:
	return _labels[resource_type].text if _labels.has(resource_type) else _population_label.text


func _add_label(colour: Color) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override(&"font_color", colour)
	add_child(label)
	return label
