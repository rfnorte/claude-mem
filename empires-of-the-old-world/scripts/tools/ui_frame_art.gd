class_name UIFrameArt
extends RefCounted
## Draws the 9-slice pieces of the interface (UISkin.PIECES) into one atlas:
## dark walnut panels framed in bronze with corner plates in the civilization's
## accent, parchment, recessed insets, lacquered buttons in four states, icon
## slots, bars, a ribbon for titles and small widgets. Original pixel art, 1×
## (the UI scale enlarges it by whole factors). Deterministic.

const OUTLINE: Color = Color("140d08")
const BRONZE_LIGHT: Color = Color("e0b460")
const BRONZE: Color = Color("b0823a")
const BRONZE_DARK: Color = Color("6e4a20")
const BRONZE_DEEP: Color = Color("4a3016")
const WOOD: Color = Color("3a2a1f")
const WOOD_LIGHT: Color = Color("443224")
const WOOD_DARK: Color = Color("2e2118")
const INNER_LINE: Color = Color("1f150e")
const PARCHMENT: Color = Color("e6d3a6")
const PARCHMENT_LIGHT: Color = Color("efdfb8")
const PARCHMENT_DARK: Color = Color("cdb582")
const LACQUER: Color = Color("7a2e22")
const LACQUER_LIGHT: Color = Color("9a3e2c")
const LACQUER_DARK: Color = Color("561c14")
const GOLD: Color = Color("f2c84b")
const GOLD_LIGHT: Color = Color("fff2a0")
const GREY: Color = Color("4c443c")
const GREY_LIGHT: Color = Color("6e6458")
const SLOT_FILL: Color = Color("1e1610")


static func build_atlas() -> Image:
	var image: Image = Image.create(UISkin.FRAMES_SIZE.x, UISkin.FRAMES_SIZE.y, false, Image.FORMAT_RGBA8)
	for architecture: StringName in UISkin.ACCENTS:
		_panel(image, UISkin.region(UISkin.panel_for(architecture)), UISkin.ACCENTS[architecture])
	_parchment(image, UISkin.region(&"parchment"))
	_inset(image, UISkin.region(&"inset"))
	_button(image, UISkin.region(&"button"), LACQUER_LIGHT, LACQUER_DARK, BRONZE_LIGHT, BRONZE_DARK)
	_button(image, UISkin.region(&"button_hover"), Color("b8503a"), LACQUER, GOLD_LIGHT, BRONZE)
	_button(image, UISkin.region(&"button_pressed"), LACQUER_DARK, Color("3e140e"), BRONZE_DARK, BRONZE_LIGHT)
	_button(image, UISkin.region(&"button_disabled"), GREY_LIGHT, GREY, Color("8a8070"), Color("3a342e"))
	_focus(image, UISkin.region(&"focus"))
	_slot(image, UISkin.region(&"slot"), BRONZE_LIGHT, BRONZE_DARK, SLOT_FILL)
	_slot(image, UISkin.region(&"slot_hover"), GOLD_LIGHT, BRONZE, Color("2c2016"))
	_slot(image, UISkin.region(&"slot_pressed"), BRONZE_DARK, BRONZE_LIGHT, Color("140e0a"))
	_slot(image, UISkin.region(&"slot_disabled"), Color("7a7064"), Color("3a342e"), Color("221d19"))
	_slot(image, UISkin.region(&"slot_active"), GOLD_LIGHT, GOLD, Color("2c2016"))
	_bar(image, UISkin.region(&"bar"))
	_fill(image, UISkin.region(&"fill_gold"), GOLD_LIGHT, GOLD, Color("b8862a"))
	_fill(image, UISkin.region(&"fill_green"), Color("b8ee8a"), Color("6fb04a"), Color("3d7a2e"))
	_fill(image, UISkin.region(&"fill_red"), Color("ff9a8a"), Color("d0463a"), Color("8a2620"))
	_fill(image, UISkin.region(&"fill_blue"), Color("a8c8ff"), Color("5a8ad8"), Color("2f4f8f"))
	_ribbon(image, UISkin.region(&"ribbon"))
	_divider(image, UISkin.region(&"divider"))
	_check(image, UISkin.region(&"check_on"), true)
	_check(image, UISkin.region(&"check_off"), false)
	_arrow_down(image, UISkin.region(&"arrow_down"))
	_grabber(image, UISkin.region(&"grabber"))
	_button(image, UISkin.region(&"tab"), WOOD_LIGHT, WOOD_DARK, BRONZE, BRONZE_DEEP)
	_button(image, UISkin.region(&"tab_selected"), LACQUER_LIGHT, LACQUER, GOLD_LIGHT, BRONZE)
	return image


## Walnut panel: outline, two-tone bronze bevel, inner line, grained fill and
## bronze corner plates holding an accent stud.
static func _panel(image: Image, rect: Rect2i, accent: Color) -> void:
	_grain(image, rect.grow(-4), WOOD, WOOD_LIGHT, WOOD_DARK, rect.position.x)
	_bevel(image, rect, BRONZE_LIGHT, BRONZE_DARK, 1)
	_frame(image, rect.grow(-2), BRONZE)
	_frame(image, rect.grow(-3), INNER_LINE)
	_frame(image, rect, OUTLINE)
	for corner: Vector2i in _corners(rect, 9):
		var plate: Rect2i = Rect2i(corner, Vector2i(9, 9))
		image.fill_rect(plate, BRONZE)
		_bevel(image, plate, BRONZE_LIGHT, BRONZE_DARK, 1)
		_frame(image, plate, OUTLINE)
		var stud: Rect2i = Rect2i(corner + Vector2i(3, 3), Vector2i(3, 3))
		image.fill_rect(stud, accent)
		image.set_pixelv(stud.position, accent.lightened(0.45))
		image.set_pixelv(stud.end - Vector2i.ONE, accent.darkened(0.4))


static func _parchment(image: Image, rect: Rect2i) -> void:
	_grain(image, rect, PARCHMENT, PARCHMENT_LIGHT, PARCHMENT_DARK, 7)
	_frame(image, rect.grow(-1), Color("8a6a3a"))
	_frame(image, rect.grow(-2), PARCHMENT_DARK)
	_frame(image, rect, Color("4a3016"))


static func _inset(image: Image, rect: Rect2i) -> void:
	image.fill_rect(rect, SLOT_FILL)
	_bevel(image, rect.grow(-1), Color("0e0906"), Color("5a4430"), 1)
	_frame(image, rect, OUTLINE)


## Lacquered button: vertical two-tone fill, bevel (light, dark), outline.
static func _button(image: Image, rect: Rect2i, top: Color, bottom: Color, light: Color, dark: Color) -> void:
	for y: int in rect.size.y:
		var colour: Color = top if y < rect.size.y / 2 else bottom
		image.fill_rect(Rect2i(rect.position.x, rect.position.y + y, rect.size.x, 1), colour)
	_bevel(image, rect.grow(-1), light, dark, 2)
	_frame(image, rect, OUTLINE)


static func _focus(image: Image, rect: Rect2i) -> void:
	_frame(image, rect, GOLD)
	_frame(image, rect.grow(-1), GOLD_LIGHT)


static func _slot(image: Image, rect: Rect2i, light: Color, dark: Color, fill: Color) -> void:
	image.fill_rect(rect, fill)
	_bevel(image, rect.grow(-1), light, dark, 2)
	_bevel(image, rect.grow(-3), Color("0a0705"), fill.lightened(0.12), 1)
	_frame(image, rect, OUTLINE)


static func _bar(image: Image, rect: Rect2i) -> void:
	image.fill_rect(rect, Color("120c08"))
	_bevel(image, rect.grow(-1), Color("080504"), Color("3a2a1f"), 1)
	_frame(image, rect, OUTLINE)


static func _fill(image: Image, rect: Rect2i, light: Color, mid: Color, dark: Color) -> void:
	image.fill_rect(rect, mid)
	image.fill_rect(Rect2i(rect.position, Vector2i(rect.size.x, 2)), light)
	image.fill_rect(Rect2i(rect.position.x, rect.end.y - 1, rect.size.x, 1), dark)


## Red ribbon with notched ends, for screen and panel titles.
static func _ribbon(image: Image, rect: Rect2i) -> void:
	var body: Rect2i = rect.grow_individual(-6, -2, -6, -2)
	image.fill_rect(body, LACQUER)
	image.fill_rect(Rect2i(body.position, Vector2i(body.size.x, 2)), LACQUER_LIGHT)
	image.fill_rect(Rect2i(body.position.x, body.end.y - 3, body.size.x, 3), LACQUER_DARK)
	_frame(image, body.grow(-2), GOLD)
	for side: int in 2:
		var x0: int = rect.position.x if side == 0 else rect.end.x - 8
		for y: int in range(4, rect.size.y - 4):
			var depth: int = absi(y - rect.size.y / 2) / 2
			for x: int in 8:
				var inner: bool = x >= depth if side == 0 else x < 8 - depth
				if inner:
					image.set_pixel(x0 + x, rect.position.y + y, LACQUER_DARK)
	_frame(image, body, OUTLINE)


static func _divider(image: Image, rect: Rect2i) -> void:
	image.fill_rect(Rect2i(rect.position.x, rect.position.y + 2, rect.size.x, 1), GOLD)
	image.fill_rect(Rect2i(rect.position.x, rect.position.y + 3, rect.size.x, 1), BRONZE_DARK)
	image.fill_rect(Rect2i(rect.position.x, rect.position.y + 4, rect.size.x, 1), OUTLINE)


static func _check(image: Image, rect: Rect2i, checked: bool) -> void:
	image.fill_rect(rect, SLOT_FILL)
	_bevel(image, rect.grow(-1), BRONZE_DARK, BRONZE_LIGHT, 1)
	_frame(image, rect, OUTLINE)
	if checked:
		for step: int in 3:
			image.fill_rect(Rect2i(rect.position + Vector2i(3 + step, 6 + step), Vector2i(2, 2)), GOLD)
		for step: int in 5:
			image.fill_rect(Rect2i(rect.position + Vector2i(6 + step, 7 - step), Vector2i(2, 2)), GOLD_LIGHT)


static func _arrow_down(image: Image, rect: Rect2i) -> void:
	for row: int in 5:
		image.fill_rect(Rect2i(rect.position.x + row, rect.position.y + row + 1, rect.size.x - row * 2, 1), GOLD)
	image.fill_rect(Rect2i(rect.position.x, rect.position.y, rect.size.x, 1), OUTLINE)


static func _grabber(image: Image, rect: Rect2i) -> void:
	image.fill_rect(rect, BRONZE)
	_bevel(image, rect.grow(-1), GOLD_LIGHT, BRONZE_DARK, 1)
	_frame(image, rect, OUTLINE)
	for y: int in [6, 8, 10]:
		image.fill_rect(Rect2i(rect.position.x + 3, rect.position.y + y, 4, 1), BRONZE_DARK)


## Fill with horizontal grain: short streaks of `light`/`dark` from a hash.
static func _grain(image: Image, rect: Rect2i, base: Color, light: Color, dark: Color, seed_value: int) -> void:
	image.fill_rect(rect, base)
	for y: int in rect.size.y:
		for x: int in rect.size.x:
			var h: int = _hash(x / 3, y, seed_value)
			if h % 11 == 0:
				image.set_pixel(rect.position.x + x, rect.position.y + y, light)
			elif h % 13 == 0:
				image.set_pixel(rect.position.x + x, rect.position.y + y, dark)


## Top/left lines in `light`, bottom/right in `dark`, `width` pixels thick.
static func _bevel(image: Image, rect: Rect2i, light: Color, dark: Color, width: int) -> void:
	for step: int in width:
		var r: Rect2i = rect.grow(-step)
		image.fill_rect(Rect2i(r.position, Vector2i(r.size.x, 1)), light)
		image.fill_rect(Rect2i(r.position, Vector2i(1, r.size.y)), light)
		image.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), dark)
		image.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), dark)


static func _frame(image: Image, rect: Rect2i, colour: Color) -> void:
	_bevel(image, rect, colour, colour, 1)


static func _corners(rect: Rect2i, size: int) -> Array[Vector2i]:
	return [rect.position, Vector2i(rect.end.x - size, rect.position.y),
		Vector2i(rect.position.x, rect.end.y - size), rect.end - Vector2i(size, size)]


static func _hash(x: int, y: int, seed_value: int) -> int:
	var h: int = (x * 374761393 + y * 668265263 + seed_value * 2246822519) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)
