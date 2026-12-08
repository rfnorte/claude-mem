class_name UIFontArt
extends RefCounted
## "Old World Pixel": the game's own bitmap font (ART_GUIDELINES §7, ADR-056),
## drawn by hand in tools/ui_art/font_glyphs.txt and built here into a PNG atlas
## plus a BMFont text descriptor that Godot imports as a FontFile. Accented
## letters are composed from a base letter and an accent mark, so the source
## only holds the base design. Deterministic: same source, same bytes.

const SOURCE_PATH: String = "res://tools/ui_art/font_glyphs.txt"
const FACE: String = "Old World Pixel"
## Rows above the baseline (capital accents included) and below it.
const ASCENT: int = 11
const DESCENT: int = 3
const CELL_HEIGHT: int = ASCENT + DESCENT
const LINE_HEIGHT: int = CELL_HEIGHT + 1
const ATLAS_WIDTH: int = 256
## Empty pixels between two glyphs on a line (added to every advance).
const SPACING: int = 1
## Composed glyph -> [base, mark]. Lower-case accents sit one row above the
## x-height, capital ones one row above the cap height.
const COMPOSED: Dictionary[String, Array] = {
	"À": ["A", "grave"], "Á": ["A", "acute"], "Â": ["A", "circumflex"], "Ã": ["A", "tilde"], "Ä": ["A", "diaeresis"],
	"Ç": ["C", "cedilla"], "È": ["E", "grave"], "É": ["E", "acute"], "Ê": ["E", "circumflex"],
	"Í": ["I", "acute"], "Ì": ["I", "grave"], "Ñ": ["N", "tilde"], "Ò": ["O", "grave"], "Ó": ["O", "acute"],
	"Ô": ["O", "circumflex"], "Õ": ["O", "tilde"], "Ö": ["O", "diaeresis"], "Ù": ["U", "grave"], "Ú": ["U", "acute"],
	"Ü": ["U", "diaeresis"],
	"à": ["a", "grave"], "á": ["a", "acute"], "â": ["a", "circumflex"], "ã": ["a", "tilde"], "ä": ["a", "diaeresis"],
	"ç": ["c", "cedilla"], "è": ["e", "grave"], "é": ["e", "acute"], "ê": ["e", "circumflex"],
	"í": ["ı", "acute"], "ì": ["ı", "grave"], "ñ": ["n", "tilde"], "ò": ["o", "grave"], "ó": ["o", "acute"],
	"ô": ["o", "circumflex"], "õ": ["o", "tilde"], "ö": ["o", "diaeresis"], "ù": ["u", "grave"], "ú": ["u", "acute"],
	"ü": ["u", "diaeresis"],
}


## One designed or composed glyph: rows top to bottom, `top` of them above the baseline.
class Glyph:
	var rows: PackedStringArray = []
	var top: int = 0
	var width: int = 0

	func ink(x: int, y: int) -> bool:
		return y >= 0 and y < rows.size() and x >= 0 and x < rows[y].length() and rows[y][x] == "#"


## Glyphs by code point (composed ones included); marks by name in `marks`.
static func parse(source: String, marks: Dictionary[String, Glyph]) -> Dictionary[int, Glyph]:
	var glyphs: Dictionary[int, Glyph] = {}
	for block: String in source.split("\n\n", false):
		var lines: PackedStringArray = []
		for line: String in block.split("\n", false):
			if not line.begins_with("#") or line.count("#") + line.count(".") == line.length():
				lines.append(line)
		if lines.is_empty():
			continue
		var header: PackedStringArray = lines[0].split(" ", false)
		var glyph: Glyph = Glyph.new()
		glyph.rows = lines.slice(1)
		glyph.width = glyph.rows[0].length() if not glyph.rows.is_empty() else 0
		if header[0] == "mark":
			marks[header[1]] = glyph
			continue
		glyph.top = header[1].to_int()
		if header.size() > 2 and header[2].begins_with("w"):
			glyph.width = header[2].substr(1).to_int()
		glyphs[_code_point(header[0])] = glyph
	for composed: String in COMPOSED:
		var parts: Array = COMPOSED[composed]
		var base_char: String = parts[0]
		var mark_name: String = parts[1]
		var base: Glyph = glyphs.get(base_char.unicode_at(0), null)
		var mark: Glyph = marks.get(mark_name, null)
		if base != null and mark != null:
			var capital: bool = base_char == base_char.to_upper()
			glyphs[composed.unicode_at(0)] = compose(base, mark, capital, mark_name == "cedilla")
	return glyphs


## `base` with `mark` centred above it (or below the baseline: `below`).
static func compose(base: Glyph, mark: Glyph, capital: bool, below: bool = false) -> Glyph:
	var cells: Dictionary[Vector2i, bool] = {}
	var base_shift: int = maxi((mark.width - base.width) / 2, 0)
	for y: int in base.rows.size():
		for x: int in base.width:
			if base.ink(x, y):
				cells[Vector2i(x + base_shift, base.top - y)] = true  # y: height above the baseline
	var mark_top: int = 0 if below else (ASCENT if capital else base.top + 3)
	if mark.rows.size() == 1 and not below:
		mark_top -= 1  # a one-row mark sits on the lower of the two accent rows
	var mark_shift: int = maxi((base.width - mark.width + 1) / 2, 0)
	for y: int in mark.rows.size():
		for x: int in mark.width:
			if mark.ink(x, y):
				cells[Vector2i(x + mark_shift, mark_top - y)] = true
	var glyph: Glyph = Glyph.new()
	glyph.width = maxi(base.width, mark.width)
	var high: int = base.top
	var low: int = base.top - base.rows.size() + 1
	for cell: Vector2i in cells:
		high = maxi(high, cell.y)
		low = mini(low, cell.y)
	glyph.top = high
	for height: int in range(high, low - 1, -1):
		var row: String = ""
		for x: int in glyph.width:
			row += "#" if cells.has(Vector2i(x, height)) else "."
		glyph.rows.append(row)
	return glyph


## Atlas image (white ink) and the BMFont descriptor naming `png_name`.
static func build(source: String, png_name: String) -> Dictionary:
	var marks: Dictionary[String, Glyph] = {}
	var glyphs: Dictionary[int, Glyph] = parse(source, marks)
	var codes: Array[int] = glyphs.keys()
	codes.sort()
	var places: Dictionary[int, Vector2i] = {}
	var cursor: Vector2i = Vector2i(1, 1)
	for code: int in codes:
		var width: int = maxi(glyphs[code].width, 1)
		if cursor.x + width + 1 > ATLAS_WIDTH:
			cursor = Vector2i(1, cursor.y + CELL_HEIGHT + 1)
		places[code] = cursor
		cursor.x += width + 1
	var height: int = int(pow(2.0, ceilf(log(float(cursor.y + CELL_HEIGHT + 1)) / log(2.0))))
	var image: Image = Image.create(ATLAS_WIDTH, height, false, Image.FORMAT_RGBA8)
	var lines: PackedStringArray = [
		'info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=0 padding=0,0,0,0 spacing=1,1' % [FACE, LINE_HEIGHT],
		"common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0" % [LINE_HEIGHT, ASCENT, ATLAS_WIDTH, height],
		'page id=0 file="%s"' % png_name,
		"chars count=%d" % codes.size(),
	]
	for code: int in codes:
		var glyph: Glyph = glyphs[code]
		var place: Vector2i = places[code]
		for y: int in glyph.rows.size():
			for x: int in glyph.width:
				if glyph.ink(x, y):
					image.set_pixel(place.x + x, place.y + ASCENT - glyph.top + y, Color.WHITE)
		lines.append("char id=%d x=%d y=%d width=%d height=%d xoffset=0 yoffset=0 xadvance=%d page=0 chnl=15" % [
			code, place.x, place.y, maxi(glyph.width, 1), CELL_HEIGHT, glyph.width + SPACING])
	return {"image": image, "fnt": "\n".join(lines) + "\n", "codes": codes}


## Characters of `text` the font cannot draw (control characters ignored).
static func missing_characters(source: String, text: String) -> String:
	var marks: Dictionary[String, Glyph] = {}
	var glyphs: Dictionary[int, Glyph] = parse(source, marks)
	var missing: String = ""
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code >= 32 and not glyphs.has(code) and not missing.contains(char(code)):
			missing += char(code)
	return missing


static func _code_point(token: String) -> int:
	return token.substr(2).hex_to_int() if token.begins_with("U+") and token.length() > 2 else token.unicode_at(0)
