class_name UIPortraitArt
extends RefCounted
## Portraits for the selection panel, the command grid and the production queue
## (ART_GUIDELINES §7.4), cut from the world art so they always match it: each
## unit's idle frame facing south, each building's complete frame in every
## architecture. Sprites that do not fit a CELL are reduced by area average
## (whole pixels stay crisp when they already fit), then outlined. The baked
## team blue is kept so TeamColours' material repaints portraits like sprites.
## Index keys: "unit.<visual_id>" and "<building_id>@<architecture>" ("" = generic).

const CELL: int = UISkin.PORTRAIT_CELL
const COLUMNS: int = UISkin.PORTRAIT_COLUMNS
const PADDING: int = 1
const OUTLINE: Color = Color("140d08")
## Upright units are shown as a bust: this window from the top of the sprite, ×2.
const BUST: int = 14
const ARCHITECTURES: Array[StringName] = [&"", &"byzantine", &"viking", &"mongol", &"chinese"]


static func unit_key(visual_id: StringName) -> String:
	return UISkin.unit_portrait_key(visual_id)


static func building_key(building_id: StringName, architecture: StringName) -> String:
	return UISkin.building_portrait_key(building_id, architecture)


## Atlas image and {key: cell}. Sources are read from the project's PNGs.
static func build() -> Dictionary:
	var sources: Array[Array] = []  # [key, image]
	for visual_id: StringName in UnitVisuals.ATLASES:
		var atlas: Image = _load(UnitVisuals.ATLASES[visual_id])
		var frame: Rect2i = UnitVisuals.frame_rect(UnitVisuals.Row.S, UnitVisuals.Anim.IDLE, 0)
		var sprite: Image = atlas.get_region(frame)
		var machine: bool = UnitVisuals.MACHINE_PORTRAITS.has(visual_id)
		sources.append([unit_key(visual_id), base_of(sprite) if machine else bust_of(sprite)])
	for architecture: StringName in ARCHITECTURES:
		var atlas: Image = _load(BuildingVisuals.atlas_path(architecture))
		for building_id: StringName in BuildingVisuals.LAYOUT:
			var frame: Rect2i = BuildingVisuals.frame(building_id, BuildingVisuals.STAGES - 1)
			sources.append([building_key(building_id, architecture), atlas.get_region(frame)])
	var rows: int = ceili(sources.size() / float(COLUMNS))
	var image: Image = Image.create(COLUMNS * CELL, rows * CELL, false, Image.FORMAT_RGBA8)
	var index: Dictionary = {}
	for cell: int in sources.size():
		var sprite: Image = sources[cell][1]
		var portrait: Image = portrait_of(sprite)
		var origin: Vector2i = Vector2i(cell % COLUMNS, cell / COLUMNS) * CELL
		image.blit_rect(portrait, Rect2i(Vector2i.ZERO, portrait.get_size()), origin)
		var key: String = sources[cell][0]
		index[key] = cell
	return {"image": image, "index": index}


## A CELL×CELL portrait of `sprite`: cropped to its ink, fitted, centred, outlined.
static func portrait_of(sprite: Image) -> Image:
	var used: Rect2i = sprite.get_used_rect()
	var cell: Image = Image.create(CELL, CELL, false, Image.FORMAT_RGBA8)
	if used.size == Vector2i.ZERO:
		return cell
	var cropped: Image = sprite.get_region(used)
	var room: int = CELL - PADDING * 2 - 2
	var factor: int = ceili(maxf(used.size.x, used.size.y) / float(room))
	if factor > 1:
		cropped = _reduce(cropped, factor)
	var offset: Vector2i = Vector2i((CELL - cropped.get_width()) / 2, CELL - PADDING - 1 - cropped.get_height())
	if cropped.get_height() < room:
		offset.y = (CELL - cropped.get_height()) / 2
	cell.blit_rect(cropped, Rect2i(Vector2i.ZERO, cropped.get_size()), offset)
	return _outlined(cell)


## Upright sprites -> a BUST window doubled, centred on the sprite's mass and
## starting at its first solid row (so raised spears and banners do not take
## the frame); wide ones (siege engines) are kept whole.
static func bust_of(sprite: Image) -> Image:
	var used: Rect2i = sprite.get_used_rect()
	if used.size.y <= used.size.x:
		return sprite
	var sum: int = 0
	var count: int = 0
	for y: int in range(used.position.y, used.end.y):
		for x: int in range(used.position.x, used.end.x):
			if sprite.get_pixel(x, y).a > 0.5:
				sum += x
				count += 1
	var centre: int = sum / maxi(count, 1)
	var top: int = used.position.y
	while top < used.end.y - BUST and _solid(sprite, centre, top) < 3:
		top += 1
	var window: Rect2i = Rect2i(centre - BUST / 2, maxi(top - 1, 0), BUST, BUST).intersection(Rect2i(Vector2i.ZERO, sprite.get_size()))
	var bust: Image = sprite.get_region(window)
	bust.resize(window.size.x * 2, window.size.y * 2, Image.INTERPOLATE_NEAREST)
	return bust


## The lowest CELL-2 rows of the sprite at 1× (a machine, without its pole tip).
static func base_of(sprite: Image) -> Image:
	var used: Rect2i = sprite.get_used_rect()
	var rows: int = mini(used.size.y, CELL - PADDING * 2 - 2)
	return sprite.get_region(Rect2i(used.position.x, used.end.y - rows, used.size.x, rows))


static func _solid(sprite: Image, centre: int, y: int) -> int:
	var count: int = 0
	for x: int in range(maxi(centre - 4, 0), mini(centre + 5, sprite.get_width())):
		count += int(sprite.get_pixel(x, y).a > 0.5)
	return count


## Each `factor`×`factor` block -> the average of its opaque pixels (empty when
## less than a third of the block is opaque, so silhouettes stay clean).
static func _reduce(sprite: Image, factor: int) -> Image:
	var size: Vector2i = Vector2i(ceili(sprite.get_width() / float(factor)), ceili(sprite.get_height() / float(factor)))
	var out: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			var total: Color = Color(0, 0, 0, 0)
			var count: int = 0
			for dy: int in factor:
				for dx: int in factor:
					var px: Vector2i = Vector2i(x * factor + dx, y * factor + dy)
					if px.x < sprite.get_width() and px.y < sprite.get_height():
						var colour: Color = sprite.get_pixelv(px)
						if colour.a > 0.5:
							total += colour
							count += 1
			if count * 3 >= factor * factor:
				out.set_pixel(x, y, Color(total.r / count, total.g / count, total.b / count, 1.0))
	return out


static func _outlined(cell: Image) -> Image:
	var out: Image = cell.duplicate()
	for y: int in CELL:
		for x: int in CELL:
			if cell.get_pixel(x, y).a > 0.5:
				continue
			for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var near: Vector2i = Vector2i(x, y) + offset
				if near.x >= 0 and near.y >= 0 and near.x < CELL and near.y < CELL and cell.get_pixelv(near).a > 0.5:
					out.set_pixel(x, y, OUTLINE)
					break
	return out


## The source PNG (the file, not the imported texture: works before import).
static func _load(path: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image
