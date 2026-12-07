class_name TechTreePanel
extends PanelContainer
## Technology tree of the local player's civilization (CIVILIZATIONS.md §6):
## name and motto, its bonuses, its unique unit, building and technologies, the
## gaps of its tree, and every technology it can research by age, the ones
## already researched marked. Read-only; rebuilt each time it opens.

const RESEARCHED_MARK: String = "✓ "
const WIDTH: float = 560.0
const HEIGHT: float = 420.0

var _world: World = null
var _player: int = 1
var _rows: VBoxContainer = null


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	hide()


func set_world(world: World, player: int) -> void:
	_world = world
	_player = player
	if visible:
		rebuild()


func toggle() -> void:
	visible = not visible and _world != null
	if visible:
		rebuild()


func rebuild() -> void:
	for child: Node in _rows.get_children():
		child.free()
	var player: PlayerState = _world.get_player(_player)
	var civ: CivilizationDef = player.stats.civ if player != null and player.stats != null else null
	_add_line(tr("TECHTREE_TITLE") % TechTexts.civ_name(_world, player.civ if player != null else &""), true)
	if civ != null:
		_add_line(tr(civ.motto_key))
		_add_line(tr("TECHTREE_BONUSES"), true)
		for key: String in civ.bonus_keys:
			_add_line("• " + tr(key))
		_add_line(tr("TECHTREE_UNIQUE"), true)
		_add_line("• " + ", ".join(_names(civ.unique_units + civ.unique_buildings + civ.unique_techs)))
		_add_line(tr("TECHTREE_GAPS"), true)
		_add_line("• " + ", ".join(_names(civ.disabled_techs + civ.disabled_units + civ.disabled_buildings)))
	_add_line(tr("TECHTREE_TECHS"), true)
	for age: int in range(PlayerState.FIRST_AGE, PlayerState.LAST_AGE + 1):
		_add_line("%s: %s" % [TechTexts.age_name(age), ", ".join(_techs_of_age(player, age))])
	var close: Button = Button.new()
	close.text = "TECHTREE_CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide)
	_rows.add_child(close)


## Texts of every line shown (tests).
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for child: Node in _rows.get_children():
		var label: Label = child as Label
		if label != null:
			lines.append(label.text)
	return lines


func _techs_of_age(player: PlayerState, age: int) -> PackedStringArray:
	var entries: Array[TechDef] = []
	for tech_id: StringName in _world.tech_defs.ids():
		var def: TechDef = _world.tech_defs.get_by_id(tech_id) as TechDef
		var visibility: StringName = TechTree.tech_visibility(_world, player, def)
		if def.age == age and not def is AgeDef and (visibility == TechTree.OK or visibility == TechTree.RESEARCHED):
			entries.append(def)
	entries.sort_custom(func(a: TechDef, b: TechDef) -> bool:
		return a.menu_order < b.menu_order or (a.menu_order == b.menu_order and String(a.id) < String(b.id)))
	var names: PackedStringArray = []
	for def: TechDef in entries:
		names.append((RESEARCHED_MARK if player.has_researched(def.id) else "") + tr(def.name_key))
	return names


func _names(ids: Array[StringName]) -> PackedStringArray:
	var names: PackedStringArray = []
	for def_id: StringName in ids:
		var def: Resource = _world.unit_defs.get_by_id(def_id)
		if def == null:
			def = _world.tech_defs.get_by_id(def_id)
		if def == null:
			def = _world.map.obstacle_defs.get_by_id(def_id)
		var key: String = str(def.get(&"name_key")) if def != null else String(def_id)
		names.append(tr(key))
	return names if not names.is_empty() else PackedStringArray(["—"])


func _add_line(text: String, heading: bool = false) -> void:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 32.0, 0.0)
	label.text = text
	if heading:
		label.add_theme_color_override(&"font_color", Color("f0d890"))
	_rows.add_child(label)
