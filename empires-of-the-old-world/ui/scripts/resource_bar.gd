class_name ResourceBar
extends HBoxContainer
## Top-bar stock of the local player (ECONOMY.md §1, §7): food, wood, stone,
## gold and population used/cap. Read-only view of a PlayerState; refreshed by
## the session a few times per second.

const TYPES: Array[StringName] = [&"food", &"wood", &"stone", &"gold"]
const COLORS: Dictionary[StringName, Color] = {
	&"food": Color("e0a060"), &"wood": Color("b88a52"), &"stone": Color("c8c2b8"), &"gold": Color("f0cc48"),
}

var _player: PlayerState = null
var _labels: Dictionary[StringName, Label] = {}
var _population_label: Label = null


func _ready() -> void:
	add_theme_constant_override(&"separation", 18)
	for resource_type: StringName in TYPES:
		_labels[resource_type] = _add_label(COLORS[resource_type])
	_population_label = _add_label(Color.WHITE)
	refresh()


func set_player(player: PlayerState) -> void:
	_player = player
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


func get_text(resource_type: StringName) -> String:
	return _labels[resource_type].text if _labels.has(resource_type) else _population_label.text


func _add_label(colour: Color) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override(&"font_color", colour)
	add_child(label)
	return label
