class_name UISkin
extends RefCounted
## The interface skin (ART_GUIDELINES §7, ADR-056): where each 9-slice piece of
## the frame atlas (assets/ui/frames.png, drawn by UIFrameArt) lives, its
## margins, the UI colours and the text styles. Shared by the art generator, the
## theme builder and the HUD, so the three never disagree.

const FRAMES_PATH: String = "res://assets/ui/frames.png"
const ICONS_PATH: String = "res://assets/ui/icons.png"
const ICON_INDEX_PATH: String = "res://assets/ui/icons.json"
const PORTRAITS_PATH: String = "res://assets/ui/portraits.png"
const PORTRAIT_INDEX_PATH: String = "res://assets/ui/portraits.json"
const BACKDROP_PATH: String = "res://assets/ui/backdrop.png"
const LOGO_PATH: String = "res://assets/ui/logo.png"
const FONT_PATH: String = "res://assets/ui/fonts/old_world_pixel.fnt"
const FRAMES_SIZE: Vector2i = Vector2i(256, 256)
## Grids of the icon and portrait atlases (cells of N×N, row-major, in index order).
const ICON_CELL: int = 16
const ICON_COLUMNS: int = 16
const PORTRAIT_CELL: int = 32
const PORTRAIT_COLUMNS: int = 16

## Piece -> [region, margin (all four sides)].
const PIECES: Dictionary[StringName, Array] = {
	&"panel": [Rect2i(0, 0, 48, 48), 14],
	&"panel_byzantine": [Rect2i(48, 0, 48, 48), 14],
	&"panel_viking": [Rect2i(96, 0, 48, 48), 14],
	&"panel_mongol": [Rect2i(144, 0, 48, 48), 14],
	&"panel_chinese": [Rect2i(192, 0, 48, 48), 14],
	&"parchment": [Rect2i(0, 48, 32, 32), 8],
	&"inset": [Rect2i(32, 48, 24, 24), 6],
	&"button": [Rect2i(64, 48, 32, 24), 6],
	&"button_hover": [Rect2i(96, 48, 32, 24), 6],
	&"button_pressed": [Rect2i(128, 48, 32, 24), 6],
	&"button_disabled": [Rect2i(160, 48, 32, 24), 6],
	&"focus": [Rect2i(192, 48, 24, 24), 6],
	&"slot": [Rect2i(0, 96, 40, 40), 6],
	&"slot_hover": [Rect2i(40, 96, 40, 40), 6],
	&"slot_pressed": [Rect2i(80, 96, 40, 40), 6],
	&"slot_disabled": [Rect2i(120, 96, 40, 40), 6],
	&"slot_active": [Rect2i(160, 96, 40, 40), 6],
	&"bar": [Rect2i(0, 144, 12, 10), 3],
	&"fill_gold": [Rect2i(16, 144, 6, 6), 2],
	&"fill_green": [Rect2i(24, 144, 6, 6), 2],
	&"fill_red": [Rect2i(32, 144, 6, 6), 2],
	&"fill_blue": [Rect2i(40, 144, 6, 6), 2],
	&"ribbon": [Rect2i(64, 144, 64, 28), 14],
	&"divider": [Rect2i(0, 160, 32, 6), 2],
	&"check_on": [Rect2i(136, 144, 14, 14), 0],
	&"check_off": [Rect2i(152, 144, 14, 14), 0],
	&"arrow_down": [Rect2i(168, 144, 10, 7), 0],
	&"grabber": [Rect2i(184, 144, 10, 16), 0],
	&"tab": [Rect2i(200, 144, 32, 24), 6],
	&"tab_selected": [Rect2i(200, 176, 32, 24), 6],
}

## Accent of each civilization's panel corners (ART_GUIDELINES §4 accents).
const ACCENTS: Dictionary[StringName, Color] = {
	&"": Color("c8963c"), &"byzantine": Color("8a4ab0"), &"viking": Color("b85a32"),
	&"mongol": Color("3a8ac8"), &"chinese": Color("c83a2a"),
}

## Text colours: on dark wood and on parchment.
const INK_LIGHT: Color = Color("f0e6cc")
const INK_DIM: Color = Color("b8a888")
const INK_DARK: Color = Color("2a1a10")
const INK_GOLD: Color = Color("f2c84b")
const INK_RED: Color = Color("ff7a64")
const INK_GREEN: Color = Color("9ad870")
const SHADOW: Color = Color(0.05, 0.03, 0.02, 0.85)
## Font sizes: the font is drawn for LINE (1:1) and scaled by whole factors.
const FONT_BODY: int = 15
const FONT_TITLE: int = 30
const FONT_HERO: int = 45
## Resource colours, consistent with the world (ART_GUIDELINES §6.6).
const RESOURCE_COLOURS: Dictionary[StringName, Color] = {
	&"food": Color("ff9a7a"), &"wood": Color("d8a868"), &"stone": Color("c8c8d0"), &"gold": Color("f2c84b"),
}


static func region(piece: StringName) -> Rect2i:
	return PIECES[piece][0]


static func margin(piece: StringName) -> int:
	return PIECES[piece][1]


## Portrait index keys: "unit.<visual_id>" and "<building_id>@<architecture>" ("" = generic).
static func unit_portrait_key(visual_id: StringName) -> String:
	return "unit." + String(visual_id)


static func building_portrait_key(building_id: StringName, architecture: StringName) -> String:
	return String(building_id) + "@" + String(architecture)


## The panel piece of a civilization's architecture (neutral when unknown).
static func panel_for(architecture: StringName) -> StringName:
	var piece: StringName = StringName("panel_" + String(architecture))
	return piece if PIECES.has(piece) else &"panel"
