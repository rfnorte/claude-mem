class_name CampaignMapArt
extends RefCounted
## The campaign map (F9, ART_GUIDELINES §9): an old chart on parchment drawn
## at run time from the campaign's seed and share of land: sea with ripples,
## land with a darker coast and relief hatching, a frame. Not a survey of the
## real coastline (the chapter markers and names carry the geography); the same
## campaign always gives the same picture.

const SIZE: Vector2i = Vector2i(320, 180)
const PARCHMENT: Color = Color("d9c49a")
const PARCHMENT_DARK: Color = Color("b89e70")
const SEA: Color = Color("9eae9c")
const SEA_LINE: Color = Color("7f927f")
const COAST: Color = Color("5a4630")
const HILLS: Color = Color("8c7048")
const FRAME: Color = Color("4a3622")
const FRAME_WIDTH: int = 4

static var _cache: Dictionary[StringName, ImageTexture] = {}


static func texture(campaign: CampaignDef) -> ImageTexture:
	if campaign == null:
		return null
	if not _cache.has(campaign.id):
		_cache[campaign.id] = ImageTexture.create_from_image(build(campaign.map_seed, campaign.map_land))
	return _cache[campaign.id]


static func build(map_seed: int, land_share: float) -> Image:
	var shape: FastNoiseLite = _noise(map_seed, 0.012, 4)
	var grain: FastNoiseLite = _noise(map_seed + 1, 0.08, 2)
	var threshold: float = lerpf(0.35, -0.35, clampf(land_share, 0.0, 1.0))
	var land: PackedByteArray = PackedByteArray()
	land.resize(SIZE.x * SIZE.y)
	for y: int in SIZE.y:
		for x: int in SIZE.x:
			land[y * SIZE.x + x] = 1 if shape.get_noise_2d(x, y) > threshold else 0
	var image: Image = Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for y: int in SIZE.y:
		for x: int in SIZE.x:
			image.set_pixel(x, y, _colour(land, x, y, shape.get_noise_2d(x, y) - threshold, grain.get_noise_2d(x, y)))
	_frame(image)
	return image


static func _noise(noise_seed: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


static func _colour(land: PackedByteArray, x: int, y: int, height: float, grain: float) -> Color:
	var is_land: bool = land[y * SIZE.x + x] == 1
	if is_land and _touches_sea(land, x, y):
		return COAST
	var base: Color = PARCHMENT.lerp(PARCHMENT_DARK, clampf(grain * 0.5 + 0.3, 0.0, 1.0) * 0.5)
	if not is_land:
		var near_coast: bool = height > -0.08
		if (near_coast and (x + y) % 3 == 0) or (y % 7 == 0 and (x / 4 + y / 7) % 3 == 0):
			return SEA_LINE
		return SEA.lerp(base, 0.35)
	if height > 0.3 and (x - y) % 4 == 0:  # relief hatching
		return HILLS
	return base


static func _touches_sea(land: PackedByteArray, x: int, y: int) -> bool:
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var other: Vector2i = Vector2i(x, y) + step
		if other.x >= 0 and other.y >= 0 and other.x < SIZE.x and other.y < SIZE.y and land[other.y * SIZE.x + other.x] == 0:
			return true
	return false


static func _frame(image: Image) -> void:
	for band: int in FRAME_WIDTH:
		var colour: Color = FRAME if band != 2 else PARCHMENT_DARK
		image.fill_rect(Rect2i(band, band, SIZE.x - 2 * band, 1), colour)
		image.fill_rect(Rect2i(band, SIZE.y - 1 - band, SIZE.x - 2 * band, 1), colour)
		image.fill_rect(Rect2i(band, band, 1, SIZE.y - 2 * band), colour)
		image.fill_rect(Rect2i(SIZE.x - 1 - band, band, 1, SIZE.y - 2 * band), colour)
