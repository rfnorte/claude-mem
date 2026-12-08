class_name UIThemeBuilder
extends RefCounted
## Builds the interface Theme (ui/themes/old_world_theme.tres, ADR-056) from the
## frame atlas and the pixel font: every built-in control the game uses, plus
## the type variations the screens ask for by name. Run by
## tools/generate_ui_art.gd (stage "theme"); test_ui_art.gd checks the saved
## theme against a fresh build. Content margins are in UI pixels (1×).

## Variations (theme_type_variation) the screens use.
const PARCHMENT_PANEL: StringName = &"ParchmentPanel"
const INSET_PANEL: StringName = &"InsetPanel"
const RIBBON_PANEL: StringName = &"RibbonPanel"
const SLOT_BUTTON: StringName = &"SlotButton"
const TAB_BUTTON: StringName = &"TabButton"
const TITLE_LABEL: StringName = &"TitleLabel"
const HERO_LABEL: StringName = &"HeroLabel"
const DIM_LABEL: StringName = &"DimLabel"
const GOLD_LABEL: StringName = &"GoldLabel"
const DARK_LABEL: StringName = &"DarkLabel"
const RED_BAR: StringName = &"RedBar"
const GREEN_BAR: StringName = &"GreenBar"
const BLUE_BAR: StringName = &"BlueBar"
## "Panel" + architecture in PascalCase, e.g. PanelByzantine (civ-accented panels).
const CIV_PANEL_PREFIX: String = "Panel"

## Pieces with texture (grain) in the centre: tiled, never stretched.
const TILED_PIECES: Array[StringName] = [
	&"panel", &"panel_byzantine", &"panel_viking", &"panel_mongol", &"panel_chinese", &"parchment",
]
const BUTTON_TYPES: Array[StringName] = [&"Button", &"OptionButton", &"MenuButton"]
const BUTTON_STATES: Dictionary[StringName, StringName] = {
	&"normal": &"button", &"hover": &"button_hover", &"pressed": &"button_pressed",
	&"disabled": &"button_disabled", &"hover_pressed": &"button_pressed",
}
const SLOT_STATES: Dictionary[StringName, StringName] = {
	&"normal": &"slot", &"hover": &"slot_hover", &"pressed": &"slot_active",
	&"disabled": &"slot_disabled", &"hover_pressed": &"slot_active",
}

## Pieces built during one build(), shared and named after what they are, so the
## saved theme has stable sub-resource ids (regenerating it changes nothing).
static var _shared: Dictionary[String, Resource] = {}


static func build(frames: Texture2D, font: Font) -> Theme:
	_shared.clear()
	var theme: Theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = UISkin.FONT_BODY
	_panels(theme, frames)
	_buttons(theme, frames)
	_labels(theme)
	_ranges(theme, frames)
	_toggles(theme, frames)
	_lists(theme, frames)
	return theme


## The civ-accented panel variation for `architecture` (plain when unknown).
static func panel_variation(architecture: StringName) -> StringName:
	if not UISkin.PIECES.has(StringName("panel_" + String(architecture))):
		return &"PanelContainer"
	return StringName(CIV_PANEL_PREFIX + String(architecture).to_pascal_case())


## A StyleBoxTexture of `piece` with `content` UI pixels of padding inside.
static func piece_box(frames: Texture2D, piece: StringName, content: int) -> StyleBoxTexture:
	var key: String = "%s_%d" % [piece, content]
	if _shared.has(key):
		return _shared[key] as StyleBoxTexture
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.resource_scene_unique_id = key
	_shared[key] = box
	box.texture = frames
	box.region_rect = Rect2(UISkin.region(piece))
	if TILED_PIECES.has(piece):
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	var margin: float = float(UISkin.margin(piece))
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, margin)
		box.set_content_margin(side, float(content))
	return box


static func piece_icon(frames: Texture2D, piece: StringName) -> AtlasTexture:
	var key: String = "icon_" + String(piece)
	if _shared.has(key):
		return _shared[key] as AtlasTexture
	var icon: AtlasTexture = AtlasTexture.new()
	icon.resource_scene_unique_id = key
	_shared[key] = icon
	icon.atlas = frames
	icon.region = Rect2(UISkin.region(piece))
	return icon


static func _panels(theme: Theme, frames: Texture2D) -> void:
	var panel: StyleBoxTexture = piece_box(frames, &"panel", 10)
	theme.set_stylebox(&"panel", &"PanelContainer", panel)
	theme.set_stylebox(&"panel", &"Panel", panel)
	for architecture: StringName in UISkin.ACCENTS:
		if architecture.is_empty():
			continue
		var variation: StringName = panel_variation(architecture)
		theme.set_type_variation(variation, &"PanelContainer")
		theme.set_stylebox(&"panel", variation, piece_box(frames, UISkin.panel_for(architecture), 10))
	for pair: Array in [[PARCHMENT_PANEL, &"parchment", 8], [INSET_PANEL, &"inset", 4], [RIBBON_PANEL, &"ribbon", 0]]:
		var variation: StringName = pair[0]
		var piece: StringName = pair[1]
		var content: int = pair[2]
		theme.set_type_variation(variation, &"PanelContainer")
		theme.set_stylebox(&"panel", variation, piece_box(frames, piece, content))
	theme.set_stylebox(&"panel", &"TooltipPanel", piece_box(frames, &"parchment", 6))
	theme.set_color(&"font_color", &"TooltipLabel", UISkin.INK_DARK)
	theme.set_color(&"font_shadow_color", &"TooltipLabel", Color.TRANSPARENT)
	theme.set_stylebox(&"panel", &"PopupMenu", piece_box(frames, &"panel", 6))
	theme.set_stylebox(&"hover", &"PopupMenu", piece_box(frames, &"button_hover", 2))
	theme.set_color(&"font_color", &"PopupMenu", UISkin.INK_LIGHT)
	theme.set_color(&"font_hover_color", &"PopupMenu", UISkin.INK_GOLD)
	theme.set_stylebox(&"separator", &"HSeparator", piece_box(frames, &"divider", 0))
	theme.set_constant(&"separation", &"HSeparator", 6)


static func _buttons(theme: Theme, frames: Texture2D) -> void:
	var focus: StyleBoxTexture = piece_box(frames, &"focus", 0)
	for type: StringName in BUTTON_TYPES:
		for state: StringName in BUTTON_STATES:
			theme.set_stylebox(state, type, piece_box(frames, BUTTON_STATES[state], 6))
		theme.set_stylebox(&"focus", type, focus)
		_button_colours(theme, type)
	theme.set_icon(&"arrow", &"OptionButton", piece_icon(frames, &"arrow_down"))
	for variation: StringName in [SLOT_BUTTON, TAB_BUTTON]:
		theme.set_type_variation(variation, &"Button")
		theme.set_stylebox(&"focus", variation, focus)
	for state: StringName in SLOT_STATES:
		theme.set_stylebox(state, SLOT_BUTTON, piece_box(frames, SLOT_STATES[state], 4))
	for state: StringName in BUTTON_STATES:
		var selected: bool = state == &"pressed" or state == &"hover_pressed"
		theme.set_stylebox(state, TAB_BUTTON, piece_box(frames, &"tab_selected" if selected else &"tab", 5))


static func _button_colours(theme: Theme, type: StringName) -> void:
	theme.set_color(&"font_color", type, UISkin.INK_LIGHT)
	theme.set_color(&"font_hover_color", type, Color("fff2d0"))
	theme.set_color(&"font_pressed_color", type, UISkin.INK_GOLD)
	theme.set_color(&"font_hover_pressed_color", type, UISkin.INK_GOLD)
	theme.set_color(&"font_focus_color", type, UISkin.INK_LIGHT)
	theme.set_color(&"font_disabled_color", type, UISkin.INK_DIM.darkened(0.2))
	theme.set_color(&"font_outline_color", type, UISkin.SHADOW)
	theme.set_constant(&"h_separation", type, 4)


static func _labels(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", UISkin.INK_LIGHT)
	theme.set_color(&"font_shadow_color", &"Label", UISkin.SHADOW)
	theme.set_constant(&"shadow_offset_x", &"Label", 1)
	theme.set_constant(&"shadow_offset_y", &"Label", 1)
	theme.set_color(&"default_color", &"RichTextLabel", UISkin.INK_LIGHT)
	theme.set_color(&"font_shadow_color", &"RichTextLabel", UISkin.SHADOW)
	theme.set_constant(&"shadow_offset_x", &"RichTextLabel", 1)
	theme.set_constant(&"shadow_offset_y", &"RichTextLabel", 1)
	var variations: Array[Array] = [
		[TITLE_LABEL, UISkin.INK_GOLD, UISkin.FONT_TITLE], [HERO_LABEL, UISkin.INK_GOLD, UISkin.FONT_HERO],
		[DIM_LABEL, UISkin.INK_DIM, UISkin.FONT_BODY], [GOLD_LABEL, UISkin.INK_GOLD, UISkin.FONT_BODY],
		[DARK_LABEL, UISkin.INK_DARK, UISkin.FONT_BODY],
	]
	for row: Array in variations:
		var variation: StringName = row[0]
		var colour: Color = row[1]
		var size: int = row[2]
		theme.set_type_variation(variation, &"Label")
		theme.set_color(&"font_color", variation, colour)
		theme.set_font_size(&"font_size", variation, size)
	theme.set_color(&"font_shadow_color", DARK_LABEL, Color.TRANSPARENT)
	for variation: StringName in [TITLE_LABEL, HERO_LABEL]:
		theme.set_constant(&"shadow_offset_x", variation, 2)
		theme.set_constant(&"shadow_offset_y", variation, 2)


static func _ranges(theme: Theme, frames: Texture2D) -> void:
	theme.set_stylebox(&"background", &"ProgressBar", piece_box(frames, &"bar", 0))
	theme.set_stylebox(&"fill", &"ProgressBar", piece_box(frames, &"fill_gold", 0))
	theme.set_color(&"font_color", &"ProgressBar", UISkin.INK_LIGHT)
	for pair: Array in [[RED_BAR, &"fill_red"], [GREEN_BAR, &"fill_green"], [BLUE_BAR, &"fill_blue"]]:
		var variation: StringName = pair[0]
		var piece: StringName = pair[1]
		theme.set_type_variation(variation, &"ProgressBar")
		theme.set_stylebox(&"fill", variation, piece_box(frames, piece, 0))
	theme.set_stylebox(&"slider", &"HSlider", piece_box(frames, &"bar", 2))
	theme.set_stylebox(&"grabber_area", &"HSlider", piece_box(frames, &"fill_gold", 2))
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", piece_box(frames, &"fill_gold", 2))
	for name: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		theme.set_icon(name, &"HSlider", piece_icon(frames, &"grabber"))
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		theme.set_stylebox(&"scroll", type, piece_box(frames, &"inset", 1))
		theme.set_stylebox(&"grabber", type, piece_box(frames, &"button", 2))
		theme.set_stylebox(&"grabber_highlight", type, piece_box(frames, &"button_hover", 2))
		theme.set_stylebox(&"grabber_pressed", type, piece_box(frames, &"button_pressed", 2))


static func _toggles(theme: Theme, frames: Texture2D) -> void:
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	empty.resource_scene_unique_id = "empty"
	for type: StringName in [&"CheckBox", &"CheckButton"]:
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			theme.set_stylebox(state, type, empty)
		for name: StringName in [&"checked", &"checked_disabled", &"radio_checked", &"checked_mirrored"]:
			theme.set_icon(name, type, piece_icon(frames, &"check_on"))
		for name: StringName in [&"unchecked", &"unchecked_disabled", &"radio_unchecked", &"unchecked_mirrored"]:
			theme.set_icon(name, type, piece_icon(frames, &"check_off"))
		_button_colours(theme, type)


static func _lists(theme: Theme, frames: Texture2D) -> void:
	theme.set_stylebox(&"panel", &"ScrollContainer", theme.get_stylebox(&"normal", &"CheckBox"))
	theme.set_stylebox(&"panel", &"ItemList", piece_box(frames, &"inset", 4))
	theme.set_stylebox(&"normal", &"LineEdit", piece_box(frames, &"inset", 4))
	theme.set_color(&"font_color", &"LineEdit", UISkin.INK_LIGHT)
	theme.set_color(&"font_color", &"ItemList", UISkin.INK_LIGHT)
	theme.set_stylebox(&"panel", &"TabContainer", piece_box(frames, &"panel", 8))
	theme.set_stylebox(&"tab_selected", &"TabContainer", piece_box(frames, &"tab_selected", 5))
	theme.set_stylebox(&"tab_unselected", &"TabContainer", piece_box(frames, &"tab", 5))
	theme.set_stylebox(&"tab_hovered", &"TabContainer", piece_box(frames, &"tab", 5))
