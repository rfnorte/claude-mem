class_name UIAtlas
extends RefCounted
## Icons and portraits of the interface (ART_GUIDELINES §7) as AtlasTextures,
## built once per id from assets/ui/{icons,portraits}.png and their JSON
## indexes (written by tools/generate_ui_art.gd, exported with the game).
## Unknown ids return null (callers then show no picture, never a wrong one).

static var _icons: Texture2D = null
static var _portraits: Texture2D = null
static var _icon_index: Dictionary = {}
static var _portrait_index: Dictionary = {}
static var _cache: Dictionary[String, AtlasTexture] = {}


static func icon(id: StringName) -> AtlasTexture:
	if _icons == null:
		_icons = load(UISkin.ICONS_PATH) as Texture2D
		_icon_index = _read_index(UISkin.ICON_INDEX_PATH)
	return _cut("icon:" + String(id), _icons, _icon_index.get(String(id), -1), UISkin.ICON_CELL, UISkin.ICON_COLUMNS)


static func has_icon(id: StringName) -> bool:
	return icon(id) != null


## Portrait of a unit (by its visual id) or of a building in an architecture.
static func unit_portrait(visual_id: StringName) -> AtlasTexture:
	return _portrait(UISkin.unit_portrait_key(visual_id))


static func building_portrait(building_id: StringName, architecture: StringName) -> AtlasTexture:
	var picture: AtlasTexture = _portrait(UISkin.building_portrait_key(building_id, architecture))
	return picture if picture != null else _portrait(UISkin.building_portrait_key(building_id, &""))


static func _portrait(key: String) -> AtlasTexture:
	if _portraits == null:
		_portraits = load(UISkin.PORTRAITS_PATH) as Texture2D
		_portrait_index = _read_index(UISkin.PORTRAIT_INDEX_PATH)
	return _cut("portrait:" + key, _portraits, _portrait_index.get(key, -1), UISkin.PORTRAIT_CELL, UISkin.PORTRAIT_COLUMNS)


static func _cut(key: String, atlas: Texture2D, cell: Variant, size: int, columns: int) -> AtlasTexture:
	if _cache.has(key):
		return _cache[key]
	var index: int = cell if cell is int or cell is float else -1
	if atlas == null or index < 0:
		return null
	var picture: AtlasTexture = AtlasTexture.new()
	picture.atlas = atlas
	picture.region = Rect2(Vector2(index % columns, index / columns) * size, Vector2(size, size))
	_cache[key] = picture
	return picture


static func _read_index(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
