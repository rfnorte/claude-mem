class_name CharacterPortraitArt
extends RefCounted
## Portraits of the campaign's people (F9, ART_GUIDELINES §9), drawn at run
## time from the fields of a CharacterDef: a 32×32 bust (skin, hair, beard,
## headgear, garment and trim colours, age) on a dark ground, outlined like the
## rest of the pixel art. Original drawing, no photo or painting is traced; the
## same def always gives the same picture (cached by id).

const SIZE: int = 32
const CENTRE: Vector2 = Vector2(15.5, 14.0)
const HEAD_RADII: Vector2 = Vector2(5.6, 7.0)
const OUTLINE: Color = Color("1a100a")
const GROUND_TOP: Color = Color("3a2c22")
const GROUND_BOTTOM: Color = Color("1c140e")
const STEEL: Color = Color("9aa2a8")
const GREY: Color = Color("b8b4ac")
const EYE: Color = Color("1e1612")

static var _cache: Dictionary[StringName, ImageTexture] = {}


static func texture(def: CharacterDef) -> ImageTexture:
	if def == null:
		return null
	if not _cache.has(def.id):
		_cache[def.id] = ImageTexture.create_from_image(build(def))
	return _cache[def.id]


static func build(def: CharacterDef) -> Image:
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var hair: Color = def.hair.lerp(GREY, 0.6) if def.aged else def.hair
	_ground(image)
	_garment(image, def)
	_head(image, def)
	if def.headgear != CharacterDef.Headgear.HOOD:
		_hair(image, hair, def.headgear)
	_beard(image, hair, def.beard)
	_headgear(image, def, hair)
	_outline(image)
	return image


static func _ground(image: Image) -> void:
	for y: int in SIZE:
		var row: Color = GROUND_TOP.lerp(GROUND_BOTTOM, y / float(SIZE - 1))
		for x: int in SIZE:
			image.set_pixel(x, y, row)


static func _garment(image: Image, def: CharacterDef) -> void:
	for y: int in range(23, SIZE):
		var half: int = 6 + (y - 23) * 2
		for x: int in range(16 - half, 16 + half):
			if x < 0 or x >= SIZE:
				continue
			var shade: float = 0.75 if x >= 16 + half - 3 else 1.0
			image.set_pixel(x, y, def.garment * Color(shade, shade, shade))
	for x: int in range(11, 21):  # collar
		image.set_pixel(x, 23, def.trim)
	for y: int in range(24, SIZE):  # front band
		image.set_pixel(16, y, def.trim)
	for y: int in range(19, 23):  # neck
		for x: int in range(14, 18):
			image.set_pixel(x, y, def.skin.darkened(0.15))


static func _head(image: Image, def: CharacterDef) -> void:
	for y: int in SIZE:
		for x: int in SIZE:
			var offset: Vector2 = (Vector2(x, y) - CENTRE) / HEAD_RADII
			if offset.length_squared() <= 1.0:
				image.set_pixel(x, y, def.skin.darkened(0.18) if offset.x > 0.45 else def.skin)
	var shade: Color = def.skin.darkened(0.3)
	image.set_pixel(13, 14, EYE)
	image.set_pixel(18, 14, EYE)
	image.set_pixel(16, 16, shade)
	image.set_pixel(16, 17, shade)
	for x: int in range(14, 19):
		image.set_pixel(x, 19, shade)
	if def.aged:
		for x: int in range(13, 19):
			image.set_pixel(x, 10, def.skin.darkened(0.12))
		image.set_pixel(12, 16, shade)
		image.set_pixel(19, 16, shade)


static func _hair(image: Image, hair: Color, headgear: CharacterDef.Headgear) -> void:
	for x: int in range(12, 15):
		image.set_pixel(x, 12, hair)
	for x: int in range(17, 20):
		image.set_pixel(x, 12, hair)
	if headgear != CharacterDef.Headgear.NONE:
		return
	for y: int in range(6, 11):
		for x: int in range(10, 22):
			var offset: Vector2 = (Vector2(x, y) - CENTRE) / (HEAD_RADII + Vector2(0.8, 0.8))
			if offset.length_squared() <= 1.0:
				image.set_pixel(x, y, hair)
	for y: int in range(10, 17):
		image.set_pixel(10, y, hair)
		image.set_pixel(21, y, hair)


static func _beard(image: Image, hair: Color, beard: CharacterDef.Beard) -> void:
	var bottom: int = [0, 21, 23, 27, 0][beard]
	if beard != CharacterDef.Beard.NONE:
		for x: int in range(13, 20):
			image.set_pixel(x, 18, hair)
	if bottom == 0:
		if beard == CharacterDef.Beard.MOUSTACHE:
			image.set_pixel(12, 19, hair)
			image.set_pixel(20, 19, hair)
		return
	for y: int in range(17, bottom + 1):
		var half: int = 6 if y < 20 else maxi(6 - (y - 20), 2)
		for x: int in range(16 - half, 16 + half):
			var inside: bool = y >= 19 or x <= 11 or x >= 20
			if inside and not (y == 19 and x >= 14 and x <= 18):
				image.set_pixel(x, y, hair.darkened(0.1) if x >= 18 else hair)


static func _headgear(image: Image, def: CharacterDef, hair: Color) -> void:
	match def.headgear:
		CharacterDef.Headgear.CROWN:
			_fill(image, Rect2i(10, 6, 12, 3), def.trim)
			for x: int in range(10, 22, 3):
				_fill(image, Rect2i(x, 4, 1, 2), def.trim)
			image.set_pixel(15, 7, def.garment.lightened(0.3))
			_hair_sides(image, hair)
		CharacterDef.Headgear.HELMET:
			_dome(image, 3, 10, STEEL)
			_fill(image, Rect2i(9, 10, 14, 1), STEEL.darkened(0.3))
			_fill(image, Rect2i(15, 10, 2, 6), STEEL.darkened(0.15))
		CharacterDef.Headgear.FUR_HAT:
			_dome(image, 2, 7, def.garment)
			_fill(image, Rect2i(8, 7, 16, 4), hair.lerp(Color("8a6a48"), 0.6))
			for x: int in range(8, 24, 2):
				image.set_pixel(x, 10, Color("5a4430"))
		CharacterDef.Headgear.SCHOLAR_CAP:
			_dome(image, 4, 9, Color("201a18"))
			_fill(image, Rect2i(3, 8, 26, 1), Color("201a18"))
			_hair_sides(image, hair)
		CharacterDef.Headgear.HOOD:
			for y: int in range(4, 24):
				for x: int in range(7, 25):
					var face: Vector2 = (Vector2(x, y) - CENTRE - Vector2(0, 1)) / (HEAD_RADII - Vector2(0.6, 0.0))
					var outer: Vector2 = (Vector2(x, y) - CENTRE - Vector2(0, 3)) / Vector2(8.5, 11.0)
					if outer.length_squared() <= 1.0 and face.length_squared() > 1.0:
						image.set_pixel(x, y, def.garment.darkened(0.12))
		CharacterDef.Headgear.WAR_CAP:
			_dome(image, 3, 9, def.garment.darkened(0.25))
			_fill(image, Rect2i(9, 9, 14, 1), def.trim)
			_fill(image, Rect2i(15, 1, 2, 3), def.trim)
			_hair_sides(image, hair)


static func _dome(image: Image, top: int, bottom: int, colour: Color) -> void:
	for y: int in range(top, bottom + 1):
		for x: int in range(8, 24):
			var offset: Vector2 = (Vector2(x, y) - Vector2(15.5, bottom)) / Vector2(7.5, bottom - top + 0.5)
			if offset.length_squared() <= 1.0:
				image.set_pixel(x, y, colour.darkened(0.15) if x >= 19 else colour)


static func _hair_sides(image: Image, hair: Color) -> void:
	for y: int in range(9, 15):
		image.set_pixel(10, y, hair)
		image.set_pixel(21, y, hair)


static func _fill(image: Image, rect: Rect2i, colour: Color) -> void:
	image.fill_rect(rect.intersection(Rect2i(0, 0, SIZE, SIZE)), colour)


## A dark line around the figure (pixels that differ from the ground next to ground).
static func _outline(image: Image) -> void:
	var source: Image = image.duplicate() as Image
	for y: int in SIZE:
		var ground: Color = GROUND_TOP.lerp(GROUND_BOTTOM, y / float(SIZE - 1))
		for x: int in SIZE:
			if not source.get_pixel(x, y).is_equal_approx(ground):
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other: Vector2i = Vector2i(x, y) + step
				if Rect2i(0, 0, SIZE, SIZE).has_point(other) and not _is_ground(source, other):
					image.set_pixel(x, y, OUTLINE)
					break


static func _is_ground(image: Image, at: Vector2i) -> bool:
	return image.get_pixel(at.x, at.y).is_equal_approx(GROUND_TOP.lerp(GROUND_BOTTOM, at.y / float(SIZE - 1)))
