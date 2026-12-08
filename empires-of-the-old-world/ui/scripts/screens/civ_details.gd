class_name CivDetails
extends PanelContainer
## Parchment sheet describing a civilization in the battle set-up: emblem, name
## and motto, its bonuses, what is unique to it (unit, building, technologies),
## what it lacks, and its look (the Village Hall in its architecture and the
## unique unit in team colours). Fed with a CivilizationDef.

const PORTRAIT_SCALE: int = 2

var _emblem: PixelPicture = PixelPicture.new()
var _name: Label = Label.new()
var _motto: Label = Label.new()
var _sections: VBoxContainer = VBoxContainer.new()
var _unit_picture: PixelPicture = PixelPicture.new()
var _unit_name: Label = Label.new()
var _hall_picture: PixelPicture = PixelPicture.new()
var _unit_defs: DefCatalog = null
var _tech_defs: DefCatalog = null
var _object_defs: DefCatalog = null


func _init() -> void:
	theme_type_variation = UIThemeBuilder.PARCHMENT_PANEL
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 10)
	add_child(columns)
	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override(&"separation", 3)
	columns.add_child(text)
	text.add_child(_heading())
	text.add_child(HSeparator.new())
	_sections.add_theme_constant_override(&"separation", 2)
	text.add_child(_sections)
	columns.add_child(_pictures())


func _heading() -> HBoxContainer:
	var heading: HBoxContainer = HBoxContainer.new()
	heading.add_theme_constant_override(&"separation", 6)
	_emblem.factor = 2
	heading.add_child(_emblem)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.add_theme_constant_override(&"separation", 0)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	_name.theme_type_variation = UIThemeBuilder.DARK_LABEL
	_name.add_theme_font_size_override(&"font_size", UISkin.FONT_TITLE)
	_motto.theme_type_variation = UIThemeBuilder.DARK_LABEL
	_motto.modulate = Color(1, 1, 1, 0.75)
	titles.add_child(_name)
	titles.add_child(_motto)
	heading.add_child(titles)
	return heading


func _pictures() -> VBoxContainer:
	var pictures: VBoxContainer = VBoxContainer.new()
	pictures.alignment = BoxContainer.ALIGNMENT_CENTER
	pictures.add_theme_constant_override(&"separation", 4)
	_hall_picture.factor = PORTRAIT_SCALE
	_unit_picture.factor = PORTRAIT_SCALE
	pictures.add_child(_hall_picture)
	pictures.add_child(_unit_picture)
	_unit_name.theme_type_variation = UIThemeBuilder.DARK_LABEL
	_unit_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pictures.add_child(_unit_name)
	return pictures


func show_civ(civ: CivilizationDef) -> void:
	_load_catalogs()
	_emblem.texture = UIAtlas.icon(StringName("civ_" + String(civ.architecture)))
	_name.text = civ.name_key
	_motto.text = civ.motto_key
	for child: Node in _sections.get_children():
		_sections.remove_child(child)
		child.queue_free()
	_add_section("TECHTREE_BONUSES", &"star", civ.bonus_keys)
	var unique: Array[String] = _names(_unit_defs, civ.unique_units)
	unique.append_array(_names(_object_defs, civ.unique_buildings))
	unique.append_array(_names(_tech_defs, civ.unique_techs))
	_add_section("TECHTREE_UNIQUE", &"banner", unique)
	var gaps: Array[String] = _names(_unit_defs, civ.disabled_units)
	gaps.append_array(_names(_object_defs, civ.disabled_buildings))
	gaps.append_array(_names(_tech_defs, civ.disabled_techs))
	_add_section("TECHTREE_GAPS", &"cancel", gaps)
	_hall_picture.texture = UIAtlas.building_portrait(&"building.town_center", civ.architecture)
	var unit: UnitDef = _unit_defs.get_by_id(civ.unique_units[0]) as UnitDef if not civ.unique_units.is_empty() else null
	_unit_picture.texture = UIAtlas.unit_portrait(unit.visual_id) if unit != null else null
	_unit_picture.material = TeamColours.material_for(1)
	_unit_name.text = unit.name_key if unit != null else ""


## Number of item rows shown (bonuses, unique and gaps), for tests.
func item_count() -> int:
	var count: int = 0
	for child: Node in _sections.get_children():
		if child is HBoxContainer:
			count += 1
	return count


func _load_catalogs() -> void:
	if _unit_defs == null:
		_unit_defs = World.load_unit_defs()
		_tech_defs = World.load_tech_defs()
		_object_defs = WorldMap.load_object_defs()


func _names(catalog: DefCatalog, ids: Array[StringName]) -> Array[String]:
	var names: Array[String] = []
	for def_id: StringName in ids:
		var def: Resource = catalog.get_by_id(def_id)
		var key: Variant = def.get(&"name_key") if def != null else null
		names.append(key as String if key is String else String(def_id))
	return names


func _add_section(heading_key: String, icon_id: StringName, keys: Array[String]) -> void:
	if keys.is_empty():
		return
	var heading: Label = Label.new()
	heading.theme_type_variation = UIThemeBuilder.DARK_LABEL
	heading.text = heading_key
	heading.uppercase = true
	heading.modulate = Color(1, 1, 1, 0.7)
	_sections.add_child(heading)
	for key: String in keys:
		_sections.add_child(_item_row(icon_id, key))


func _item_row(icon_id: StringName, key: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var bullet: PixelPicture = PixelPicture.new()
	bullet.texture = UIAtlas.icon(icon_id)
	row.add_child(bullet)
	var label: Label = Label.new()
	label.theme_type_variation = UIThemeBuilder.DARK_LABEL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = key
	row.add_child(label)
	return row
