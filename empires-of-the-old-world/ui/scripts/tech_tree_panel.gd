class_name TechTreePanel
extends PanelContainer
## Technology tree of the local player's civilization (CIVILIZATIONS.md §6, F8
## layout): on the left the civilization's sheet (CivDetails: bonuses, unique
## unit, building and technologies, gaps, architecture), on the right one column
## per age with every technology the player can research there, each with its
## icon; the ones already researched in gold with a star, the current age
## highlighted. Read-only; rebuilt each time it opens.

const SIZE: Vector2 = Vector2(900, 440)
const COLUMN_WIDTH: float = 136.0

var _world: World = null
var _player: int = 1
var _title: Label = Label.new()
var _details: CivDetails = CivDetails.new()
var _columns: HBoxContainer = HBoxContainer.new()
## Technology id -> its row, for tests.
var _rows: Dictionary[StringName, Control] = {}


func _ready() -> void:
	custom_minimum_size = SIZE
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 6)
	add_child(page)
	var header: HBoxContainer = HBoxContainer.new()
	_title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close: Button = Button.new()
	close.icon = UIAtlas.icon(&"cancel")
	close.tooltip_text = "TECHTREE_CLOSE"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide)
	header.add_child(close)
	page.add_child(header)
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.custom_minimum_size.x = 290
	body.add_child(_details)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_columns.add_theme_constant_override(&"separation", 4)
	scroll.add_child(_columns)
	body.add_child(scroll)
	page.add_child(body)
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
		UIAnim.fade_in(self)


func rebuild() -> void:
	var player: PlayerState = _world.get_player(_player)
	_title.text = tr("TECHTREE_TITLE") % TechTexts.civ_name(_world, player.civ if player != null else &"")
	var civ: CivilizationDef = player.stats.civ if player != null and player.stats != null else null
	_details.visible = civ != null
	if civ != null:
		_details.show_civ(civ)
	for child: Node in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	_rows.clear()
	for age: int in range(PlayerState.FIRST_AGE, PlayerState.LAST_AGE + 1):
		_columns.add_child(_age_column(player, age))


## Texts of every label shown, translated, in order (tests).
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for node: Node in find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.is_visible_in_tree() and not label.text.is_empty():
			lines.append(tr(label.text))
	return lines


func is_marked_researched(tech_id: StringName) -> bool:
	return _rows.has(tech_id) and _rows[tech_id].has_meta(&"researched")


func _age_column(player: PlayerState, age: int) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = COLUMN_WIDTH
	column.add_theme_constant_override(&"separation", 2)
	var header: HBoxContainer = HBoxContainer.new()
	var age_icon: PixelPicture = PixelPicture.new()
	age_icon.texture = UIAtlas.icon(&"age")
	header.add_child(age_icon)
	var name_label: Label = Label.new()
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_label.text = TechTexts.age_name(age)
	var current: bool = player != null and player.age == age
	name_label.theme_type_variation = UIThemeBuilder.GOLD_LABEL if current else UIThemeBuilder.DIM_LABEL
	header.add_child(name_label)
	column.add_child(header)
	column.add_child(HSeparator.new())
	for def: TechDef in _techs_of_age(player, age):
		column.add_child(_tech_row(player, def))
	return column


func _tech_row(player: PlayerState, def: TechDef) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 3)
	row.tooltip_text = "%s\n%s" % [tr(def.name_key), tr(def.description_key)]
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var researched: bool = player != null and player.has_researched(def.id)
	var icon: PixelPicture = PixelPicture.new()
	icon.texture = UIAtlas.icon(&"star" if researched else TechTexts.tech_icon(def))
	row.add_child(icon)
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = tr(def.name_key)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.theme_type_variation = UIThemeBuilder.GOLD_LABEL if researched else &""
	row.add_child(label)
	if researched:
		row.set_meta(&"researched", true)
	_rows[def.id] = row
	return row


func _techs_of_age(player: PlayerState, age: int) -> Array[TechDef]:
	var entries: Array[TechDef] = []
	for tech_id: StringName in _world.tech_defs.ids():
		var def: TechDef = _world.tech_defs.get_by_id(tech_id) as TechDef
		var visibility: StringName = TechTree.tech_visibility(_world, player, def)
		if def.age == age and not def is AgeDef and (visibility == TechTree.OK or visibility == TechTree.RESEARCHED):
			entries.append(def)
	entries.sort_custom(func(a: TechDef, b: TechDef) -> bool:
		return a.menu_order < b.menu_order or (a.menu_order == b.menu_order and String(a.id) < String(b.id)))
	return entries
