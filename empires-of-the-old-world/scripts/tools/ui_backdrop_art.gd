class_name UIBackdropArt
extends RefCounted
## The front-end illustration and the logo (ART_GUIDELINES §7). The backdrop is
## a dusk landscape at 480×270 (shown at a whole multiple of it, cropped to
## cover): dithered sky, layered ridges, a western castle on the left hill and
## an eastern pagoda on the right, fields and trees, darkened at the bottom so
## menus stay legible. The logo is the title set in the "Old World Pixel" glyphs
## in gold, outlined and shadowed. Original, procedural and deterministic.

const SIZE: Vector2i = Vector2i(480, 270)
const SKY_TOP: Color = Color("1c2244")
const SKY_MID: Color = Color("4a3d6a")
const SKY_LOW: Color = Color("c86a4a")
const SKY_HORIZON: Color = Color("f0b46a")
const SUN: Color = Color("ffe0a0")
const RIDGE_FAR: Color = Color("5a4a78")
const RIDGE_MID: Color = Color("3a3456")
const HILL: Color = Color("2a2c3a")
const SILHOUETTE: Color = Color("1a1a26")
const WINDOW: Color = Color("ffc860")
const FIELD: Color = Color("232a22")
const FIELD_LINE: Color = Color("2e3a2a")
const FIELD_GOLD: Color = Color("4a4026")
const GROUND: Color = Color("14141a")
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const LOGO_TITLE: String = "EMPIRES"
const LOGO_SUBTITLE: String = "OF THE OLD WORLD"
const LOGO_TITLE_SCALE: int = 3
const LOGO_GOLD: Array[Color] = [Color("fff2a0"), Color("f2c84b"), Color("d89a32"), Color("a8661e")]
const LOGO_OUTLINE: Color = Color("2a140a")
const LOGO_SHADOW: Color = Color(0.04, 0.02, 0.01, 0.7)


static func build_backdrop() -> Image:
	var image: Image = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_sky(image)
	_ridge(image, RIDGE_FAR, 128, 22.0, 3, 0.85)
	_ridge(image, RIDGE_MID, 150, 16.0, 11, 0.6)
	var left_top: int = _hill(image, 120.0, 168, 34.0)
	var right_top: int = _hill(image, 380.0, 172, 30.0)
	_castle(image, Vector2i(104, left_top + 1))
	_pagoda(image, Vector2i(374, right_top + 1))
	_fields(image, 196)
	_trees(image)
	_shade_bottom(image, 200)
	return image


## Logo: subtitle under a ×3 title, gold gradient, 1-pixel outline and shadow.
static func build_logo(font_source: String) -> Image:
	var marks: Dictionary[String, UIFontArt.Glyph] = {}
	var glyphs: Dictionary[int, UIFontArt.Glyph] = UIFontArt.parse(font_source, marks)
	var title: Image = _text_mask(glyphs, LOGO_TITLE, LOGO_TITLE_SCALE)
	var subtitle: Image = _text_mask(glyphs, LOGO_SUBTITLE, 1)
	var width: int = maxi(title.get_width(), subtitle.get_width()) + 6
	var height: int = title.get_height() + subtitle.get_height() + 12
	var mask: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	mask.blend_rect(title, Rect2i(Vector2i.ZERO, title.get_size()), Vector2i((width - title.get_width()) / 2, 2))
	var sub_y: int = title.get_height() + 8
	mask.blend_rect(subtitle, Rect2i(Vector2i.ZERO, subtitle.get_size()), Vector2i((width - subtitle.get_width()) / 2, sub_y))
	var logo: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y: int in height:
		for x: int in width:
			if mask.get_pixel(x, y).a > 0.5:
				continue
			if _near_ink(mask, x, y, 1):
				logo.set_pixel(x, y, LOGO_OUTLINE)
			elif _ink(mask, x - 2, y - 2):
				logo.set_pixel(x, y, LOGO_SHADOW)
	var rule_y: int = title.get_height() + 4
	for x: int in range(width / 2 - 40, width / 2 + 40):
		logo.set_pixel(x, rule_y, LOGO_GOLD[2] if absi(x - width / 2) > 3 else LOGO_GOLD[0])
	for y: int in height:
		for x: int in width:
			if _ink(mask, x, y):
				var band: float = _band(y, sub_y, title.get_height(), subtitle.get_height())
				logo.set_pixel(x, y, LOGO_GOLD[clampi(int(band * LOGO_GOLD.size()), 0, LOGO_GOLD.size() - 1)])
	return logo


static func _sky(image: Image) -> void:
	var stops: Array[Color] = [SKY_TOP, SKY_MID, SKY_LOW, SKY_HORIZON]
	var sun: Vector2 = Vector2(262.0, 112.0)
	for y: int in 170:
		var t: float = clampf(y / 160.0, 0.0, 1.0) * (stops.size() - 1)
		for x: int in SIZE.x:
			var threshold: float = (BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16.0
			var lower: int = mini(int(t), stops.size() - 2)
			var colour: Color = stops[lower + int(t - lower > threshold)]
			if Vector2(x, y * 1.6).distance_to(Vector2(sun.x, sun.y * 1.6)) < 22.0:
				colour = SUN
			elif _hash(x / 9, y / 2, 5) % 37 == 0 and y < 120 and y > 30:
				colour = colour.lightened(0.12)  # wisps of cloud
			image.set_pixel(x, y, colour)
	for star: int in 40:
		var h: int = _hash(star, 3, 17)
		image.set_pixel(h % SIZE.x, (h >> 9) % 60, Color("c8c8e8"))


## A ridge line from summed sines; everything below it takes `colour`.
static func _ridge(image: Image, colour: Color, base: int, amplitude: float, seed_value: int, roughness: float) -> void:
	for x: int in SIZE.x:
		var height: float = sin(x * 0.013 + seed_value) * amplitude + sin(x * 0.041 + seed_value * 2.0) * amplitude * 0.45
		height += float(_hash(x / 4, 0, seed_value) % 5) * roughness
		var top: int = base - int(height)
		image.fill_rect(Rect2i(x, top, 1, SIZE.y - top), colour)
		image.set_pixel(x, top, colour.lightened(0.18))


## A rounded hill centred at `centre`; returns the height of its crown.
static func _hill(image: Image, centre: float, base: int, height: float) -> int:
	for x: int in SIZE.x:
		var d: float = (x - centre) / 110.0
		var top: int = base - int(height * maxf(1.0 - d * d, 0.0))
		image.fill_rect(Rect2i(x, top, 1, SIZE.y - top), HILL)
	return base - int(height)


## A keep with a pitched roof between two crenellated towers and a curtain wall.
static func _castle(image: Image, foot: Vector2i) -> void:
	image.fill_rect(Rect2i(foot.x - 26, foot.y - 12, 52, 13), SILHOUETTE)  # curtain wall
	_crenels(image, foot.x - 26, foot.y - 14, 52)
	for side: int in [-1, 1]:
		var tx: int = foot.x + side * 24 - 5
		image.fill_rect(Rect2i(tx, foot.y - 30, 10, 31), SILHOUETTE)
		_crenels(image, tx - 1, foot.y - 32, 12)
		image.set_pixel(tx + 5, foot.y - 22, WINDOW)
	image.fill_rect(Rect2i(foot.x - 9, foot.y - 40, 18, 41), SILHOUETTE)  # keep
	for row: int in 12:
		image.fill_rect(Rect2i(foot.x - 10 + row, foot.y - 41 - row, 20 - row * 2, 1), SILHOUETTE)
	image.fill_rect(Rect2i(foot.x, foot.y - 60, 1, 8), SILHOUETTE)  # banner pole
	image.fill_rect(Rect2i(foot.x + 1, foot.y - 60, 5, 3), Color("a8302a"))
	for window: Vector2i in [Vector2i(-4, -30), Vector2i(3, -30), Vector2i(0, -18)]:
		image.fill_rect(Rect2i(foot + window, Vector2i(1, 2)), WINDOW)
	image.fill_rect(Rect2i(foot.x - 3, foot.y - 7, 6, 7), Color("0c0c12"))  # gate


static func _crenels(image: Image, x: int, y: int, width: int) -> void:
	for step: int in range(0, width, 4):
		image.fill_rect(Rect2i(x + step, y, 2, 2), SILHOUETTE)


## Five tiers, each a body and a roof whose eaves curl up at the ends.
static func _pagoda(image: Image, foot: Vector2i) -> void:
	var y: int = foot.y
	for tier: int in 5:
		var half: int = 11 - tier
		var body: int = 9 if tier == 0 else 6
		image.fill_rect(Rect2i(foot.x - half + 2, y - body, (half - 2) * 2, body), SILHOUETTE)
		if tier < 3:
			image.set_pixel(foot.x, y - body + 2, WINDOW)
		y -= body
		var eave: int = half + 5
		image.fill_rect(Rect2i(foot.x - eave, y - 2, eave * 2, 2), SILHOUETTE)
		image.fill_rect(Rect2i(foot.x - eave + 2, y - 3, eave * 2 - 4, 1), SILHOUETTE)
		image.set_pixel(foot.x - eave - 1, y - 3, SILHOUETTE)
		image.set_pixel(foot.x + eave, y - 3, SILHOUETTE)
		y -= 3
	image.fill_rect(Rect2i(foot.x, y - 9, 1, 9), SILHOUETTE)  # spire
	for ring: int in 3:
		image.fill_rect(Rect2i(foot.x - 1, y - 3 - ring * 2, 3, 1), SILHOUETTE)


## Strips of field in perspective with furrows, some ripe and golden.
static func _fields(image: Image, top: int) -> void:
	for y: int in range(top, SIZE.y):
		var depth: float = float(y - top) / float(SIZE.y - top)
		var spacing: int = 3 + int(depth * 6.0)
		for x: int in SIZE.x:
			var strip: int = floori((x - 240.0) / (0.25 + depth) / 60.0)  # converge on the horizon
			var colour: Color = FIELD_GOLD if _hash(strip, 0, 9) % 3 == 0 else FIELD
			if (y - top) % spacing == 0:
				colour = FIELD_LINE if colour == FIELD else colour.lightened(0.1)
			image.set_pixel(x, y, colour)


## Round broadleaf trees to the west, pines to the east, along the field edge.
static func _trees(image: Image) -> void:
	for index: int in 26:
		var h: int = _hash(index, 1, 23)
		var x: int = (index * 19 + h % 11) % SIZE.x
		var y: int = 194 + h % 6
		image.fill_rect(Rect2i(x, y - 4, 1, 5), SILHOUETTE)
		if x < SIZE.x / 2:
			_disc(image, Vector2i(x, y - 8), 4 + h % 2, Color("1c2a20"))
		else:
			for row: int in 10:
				image.fill_rect(Rect2i(x - row / 2, y - 14 + row, row + 1, 1), Color("1a2620"))


static func _disc(image: Image, centre: Vector2i, radius: int, colour: Color) -> void:
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var at: Vector2i = centre + Vector2i(dx, dy)
			if dx * dx + dy * dy <= radius * radius and Rect2i(Vector2i.ZERO, SIZE).has_point(at):
				image.set_pixelv(at, colour)


## Ordered-dither the lowest band towards GROUND so menu text keeps contrast.
static func _shade_bottom(image: Image, top: int) -> void:
	for y: int in range(top, SIZE.y):
		var amount: float = float(y - top) / float(SIZE.y - top)
		for x: int in SIZE.x:
			if amount > (BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16.0:
				image.set_pixel(x, y, GROUND)


## White mask of `text` set in the font, each font pixel `scale`×`scale`.
static func _text_mask(glyphs: Dictionary[int, UIFontArt.Glyph], text: String, scale: int) -> Image:
	var width: int = 0
	for index: int in text.length():
		var glyph: UIFontArt.Glyph = glyphs.get(text.unicode_at(index), null)
		width += (glyph.width + UIFontArt.SPACING) if glyph != null else 0
	var mask: Image = Image.create(maxi(width * scale, 1), UIFontArt.CELL_HEIGHT * scale, false, Image.FORMAT_RGBA8)
	var pen: int = 0
	for index: int in text.length():
		var glyph: UIFontArt.Glyph = glyphs.get(text.unicode_at(index), null)
		if glyph == null:
			continue
		for y: int in glyph.rows.size():
			for x: int in glyph.width:
				if glyph.ink(x, y):
					var top: int = UIFontArt.ASCENT - glyph.top + y
					mask.fill_rect(Rect2i((pen + x) * scale, top * scale, scale, scale), Color.WHITE)
		pen += glyph.width + UIFontArt.SPACING
	return mask


## 0..1 position inside the line a row belongs to, for the gold gradient.
static func _band(y: int, sub_y: int, title_height: int, subtitle_height: int) -> float:
	if y >= sub_y:
		return float(y - sub_y) / float(subtitle_height * 0.8)
	return float(y - 2 - UIFontArt.DESCENT) / float((title_height - UIFontArt.DESCENT * LOGO_TITLE_SCALE) * 0.9)


static func _ink(mask: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < mask.get_width() and y < mask.get_height() and mask.get_pixel(x, y).a > 0.5


static func _near_ink(mask: Image, x: int, y: int, radius: int) -> bool:
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if _ink(mask, x + dx, y + dy):
				return true
	return false


static func _hash(x: int, y: int, seed_value: int) -> int:
	var h: int = (x * 374761393 + y * 668265263 + seed_value * 2246822519) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)
