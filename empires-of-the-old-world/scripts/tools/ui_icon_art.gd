class_name UIIconArt
extends RefCounted
## The UI icons (ART_GUIDELINES §7): original 16×16 pixel art drawn by hand in
## tools/ui_art/icons.txt with a letter palette, packed into one atlas of
## 16×16 cells (assets/ui/icons.png) plus an index (icons.json: id -> cell).
## The HUD draws them at 1× (inline, resources) or 2× (buttons, 32×32).
## Deterministic: same source, same bytes.

const SOURCE_PATH: String = "res://tools/ui_art/icons.txt"
const CELL: int = UISkin.ICON_CELL
const COLUMNS: int = UISkin.ICON_COLUMNS
## Palette letters (the master palette's UI ramps, ART_GUIDELINES §4).
const PALETTE: Dictionary[String, Color] = {
	"k": Color("1b120c"), "K": Color("3b2a1e"), "w": Color("f4ecd8"), "c": Color("e3cf9e"), "C": Color("b89a62"),
	"g": Color("f2c84b"), "G": Color("b8862a"), "y": Color("fff2a0"), "b": Color("a8743e"), "B": Color("6e4523"),
	"r": Color("d0463a"), "R": Color("8a2620"), "o": Color("e08a3a"), "f": Color("ffd8a0"), "s": Color("d8dde4"),
	"S": Color("8f98a6"), "T": Color("545c68"), "e": Color("6fb04a"), "E": Color("3d7a2e"), "n": Color("5a8ad8"),
	"N": Color("2f4f8f"), "m": Color("a9a39a"), "M": Color("6f6a63"), "h": Color("e8b48a"), "H": Color("b07850"),
	"p": Color("9a5ac8"),
}


## Icon id -> rows (top to bottom; cells past a row's end are transparent).
static func parse(source: String) -> Dictionary[StringName, PackedStringArray]:
	var icons: Dictionary[StringName, PackedStringArray] = {}
	for block: String in source.split("\n\n", false):
		var rows: PackedStringArray = []
		var id: StringName = &""
		for line: String in block.split("\n", false):
			if line.begins_with("# "):
				continue
			if line.begins_with("icon "):
				id = StringName(line.substr(5).strip_edges())
			elif id != &"":
				rows.append(line)
		if id != &"":
			icons[id] = rows
	return icons


## Atlas image and the index {id: cell index}, in source order.
static func build(source: String) -> Dictionary:
	var icons: Dictionary[StringName, PackedStringArray] = parse(source)
	var rows_needed: int = ceili(icons.size() / float(COLUMNS))
	var image: Image = Image.create(COLUMNS * CELL, maxi(rows_needed, 1) * CELL, false, Image.FORMAT_RGBA8)
	var index: Dictionary = {}
	var cell: int = 0
	for id: StringName in icons:
		var origin: Vector2i = Vector2i(cell % COLUMNS, cell / COLUMNS) * CELL
		var rows: PackedStringArray = icons[id]
		for y: int in mini(rows.size(), CELL):
			for x: int in mini(rows[y].length(), CELL):
				var letter: String = rows[y][x]
				if PALETTE.has(letter):
					image.set_pixel(origin.x + x, origin.y + y, PALETTE[letter])
		index[String(id)] = cell
		cell += 1
	return {"image": image, "index": index}


## Letters of the source that are not in the palette (nor transparent '.').
static func unknown_letters(source: String) -> String:
	var unknown: String = ""
	for rows: PackedStringArray in parse(source).values():
		for row: String in rows:
			for letter: String in row:
				if letter != "." and not PALETTE.has(letter) and not unknown.contains(letter):
					unknown += letter
	return unknown
