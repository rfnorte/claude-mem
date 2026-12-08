class_name ResourceBar
extends HBoxContainer
## Top-bar stock of the local player (ECONOMY.md §1, §7): an icon and an amount
## for food, wood, stone and gold, then population used/cap (red when capped),
## and (F6) the civilization's emblem with its age and the button that opens the
## technology tree. Each chip's tooltip names the resource. Read-only view of a
## PlayerState; refreshed by the session a few times per second. F8: an amount
## that went up flashes green, one that went down flashes red; the population
## chip shakes when it becomes full.

signal tech_tree_requested

const TYPES: Array[StringName] = [&"food", &"wood", &"stone", &"gold"]
const CHIP_WIDTH: float = 58.0

var _player: PlayerState = null
var _world: World = null
var _labels: Dictionary[StringName, Label] = {}
var _population_label: Label = null
var _emblem: PixelPicture = PixelPicture.new()
var _age_label: Label = Label.new()
var _age_row: HBoxContainer = HBoxContainer.new()
var _tree_button: Button = Button.new()
## Amounts last shown (to flash the changes) and the direction of each one's last flash.
var _shown: Dictionary[StringName, int] = {}
var _flashes: Dictionary[StringName, int] = {}
var _was_capped: bool = false


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	for resource_type: StringName in TYPES:
		_labels[resource_type] = _add_chip(resource_type, "RESOURCE_NAME_" + String(resource_type).to_upper())
	_population_label = _add_chip(&"population", "HUD_POPULATION")
	_age_row.add_theme_constant_override(&"separation", 4)
	_age_row.add_child(_emblem)
	_age_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_age_label.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	_age_row.add_child(_age_label)
	_tree_button.icon = UIAtlas.icon(&"tech")
	_tree_button.tooltip_text = "COMMAND_TECH_TREE"
	_tree_button.focus_mode = Control.FOCUS_NONE
	_tree_button.pressed.connect(tech_tree_requested.emit)
	_age_row.add_child(_tree_button)
	add_child(_age_row)
	refresh()


## Moves the civilization and age (with the tech tree button) into `container`.
func move_age_row_to(container: Container) -> void:
	_age_row.reparent(container)


func get_tree_button() -> Button:
	return _tree_button


func set_player(player: PlayerState, world: World = null) -> void:
	_player = player
	_world = world
	_shown.clear()
	_flashes.clear()
	_was_capped = false
	refresh()


func refresh() -> void:
	if _population_label == null:
		return
	for resource_type: StringName in TYPES:
		var amount: int = _player.stock.amount(resource_type) if _player != null else 0
		_labels[resource_type].text = str(amount)
		_flash_change(resource_type, amount)
	var used: int = _player.population_used if _player != null else 0
	var cap: int = _player.population_cap if _player != null else 0
	_population_label.text = "%d/%d" % [used, cap]
	var capped: bool = _player != null and used >= cap
	_population_label.add_theme_color_override(&"font_color", UISkin.INK_RED if capped else UISkin.INK_LIGHT)
	if capped and not _was_capped and _player != null and used > 0:
		UIAnim.shake(_population_label.get_parent() as Control, 3.0)
	_was_capped = capped
	var known: bool = _player != null and _world != null
	_age_label.text = tr("HUD_AGE") % TechTexts.age_name(_player.age) if known else ""
	_age_row.tooltip_text = TechTexts.civ_name(_world, _player.civ) if known else ""
	_emblem.texture = UIAtlas.icon(_emblem_id()) if known else null


## "Byzantines · Age: Foundation" (empty before a match).
func get_age_text() -> String:
	if _player == null or _world == null:
		return ""
	return "%s · %s" % [TechTexts.civ_name(_world, _player.civ), _age_label.text]


## Amount shown for a resource ("120"), or the population ("3/5").
func get_text(resource_type: StringName) -> String:
	return _labels[resource_type].text if _labels.has(resource_type) else _population_label.text


## +1 if `resource_type` last flashed up, -1 down, 0 never.
func get_flash(resource_type: StringName) -> int:
	return _flashes.get(resource_type, 0)


func _flash_change(resource_type: StringName, amount: int) -> void:
	var before: int = _shown.get(resource_type, amount)
	_shown[resource_type] = amount
	if amount == before:
		return
	_flashes[resource_type] = 1 if amount > before else -1
	UIAnim.flash_label(_labels[resource_type], UISkin.INK_GREEN if amount > before else UISkin.INK_RED, UISkin.INK_LIGHT)


func _emblem_id() -> StringName:
	var civ: CivilizationDef = _world.civ_defs.get_by_id(_player.civ) as CivilizationDef if not _player.civ.is_empty() else null
	return StringName("civ_" + String(civ.architecture)) if civ != null else &"banner"


func _add_chip(icon_id: StringName, tooltip_key: String) -> Label:
	var chip: HBoxContainer = HBoxContainer.new()
	chip.add_theme_constant_override(&"separation", 3)
	chip.custom_minimum_size.x = CHIP_WIDTH
	chip.tooltip_text = tooltip_key
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	var icon: PixelPicture = PixelPicture.new()
	icon.texture = UIAtlas.icon(icon_id)
	chip.add_child(icon)
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	chip.add_child(label)
	add_child(chip)
	return label
