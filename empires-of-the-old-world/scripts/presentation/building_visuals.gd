class_name BuildingVisuals
extends RefCounted
## Sprite layout of the building placeholder atlas (assets/placeholders/buildings.png),
## shared by the views and the art generator. One row per building, one column
## per construction stage (Building.Stage: foundation, frame, walls, complete).
##
## A footprint of WxH cells spans (W+H)*32 px; the frame adds `height` px above
## the footprint's top vertex for walls and roof. The anchor is the pixel on
## that top vertex (as in ObjectVisuals). Flat buildings (fields) are drawn
## under the units instead of in the y-sorted entity layer.

const ATLAS_PATH: String = "res://assets/placeholders/buildings.png"
## F6: the atlas of an architecture (CivilizationDef.architecture), same layout.
const ARCHITECTURE_PATH: String = "res://assets/placeholders/buildings_%s.png"
const ATLAS_SIZE: Vector2i = Vector2i(1024, 2464)
const STAGES: int = 4

## id -> {"footprint": Vector2i, "height": int (px above the top vertex), "row_y": int, "flat": bool}
const LAYOUT: Dictionary[StringName, Dictionary] = {
	&"building.town_center": {"footprint": Vector2i(4, 4), "height": 96, "row_y": 0, "flat": false},
	&"building.house": {"footprint": Vector2i(2, 2), "height": 64, "row_y": 224, "flat": false},
	&"building.mill": {"footprint": Vector2i(2, 2), "height": 64, "row_y": 352, "flat": false},
	&"building.lumber_camp": {"footprint": Vector2i(2, 2), "height": 64, "row_y": 480, "flat": false},
	&"building.mining_camp": {"footprint": Vector2i(2, 2), "height": 64, "row_y": 608, "flat": false},
	&"building.farm": {"footprint": Vector2i(3, 3), "height": 8, "row_y": 736, "flat": true},
	&"building.barracks": {"footprint": Vector2i(3, 3), "height": 80, "row_y": 840, "flat": false},
	&"building.archery_range": {"footprint": Vector2i(3, 3), "height": 72, "row_y": 1016, "flat": false},
	&"building.stable": {"footprint": Vector2i(3, 3), "height": 72, "row_y": 1184, "flat": false},
	&"building.siege_workshop": {"footprint": Vector2i(4, 4), "height": 80, "row_y": 1352, "flat": false},
	&"building.blacksmith": {"footprint": Vector2i(3, 3), "height": 72, "row_y": 1584, "flat": false},
	&"building.hippodrome": {"footprint": Vector2i(3, 3), "height": 80, "row_y": 1752, "flat": false},
	&"building.longhall": {"footprint": Vector2i(3, 3), "height": 72, "row_y": 1928, "flat": false},
	&"building.ordu": {"footprint": Vector2i(3, 3), "height": 72, "row_y": 2096, "flat": false},
	&"building.imperial_academy": {"footprint": Vector2i(3, 3), "height": 88, "row_y": 2264, "flat": false},
}


static var _textures: Dictionary[StringName, Texture2D] = {}


## Architecture of `owner`'s civilization (empty: none, or no such player).
static func architecture_of(world: World, owner: int) -> StringName:
	var player: PlayerState = world.get_player(owner) if world != null else null
	if player == null or player.stats == null or player.stats.civ == null:
		return &""
	return player.stats.civ.architecture


## The building atlas of `architecture`, loaded once (the generic one if missing).
static func texture_for(architecture: StringName) -> Texture2D:
	if not _textures.has(architecture):
		var path: String = atlas_path(architecture)
		_textures[architecture] = load(path if ResourceLoader.exists(path) else ATLAS_PATH) as Texture2D
	return _textures[architecture]


## Atlas of `architecture` (the generic one when empty).
static func atlas_path(architecture: StringName) -> String:
	return ATLAS_PATH if architecture.is_empty() else ARCHITECTURE_PATH % architecture


static func has_visual(building_id: StringName) -> bool:
	return LAYOUT.has(building_id)


static func footprint(building_id: StringName) -> Vector2i:
	var value: Vector2i = LAYOUT[building_id]["footprint"]
	return value


static func height(building_id: StringName) -> int:
	var value: int = LAYOUT[building_id]["height"]
	return value


static func is_flat(building_id: StringName) -> bool:
	var value: bool = LAYOUT[building_id]["flat"]
	return value


static func frame_size(building_id: StringName) -> Vector2i:
	var size: Vector2i = footprint(building_id)
	return Vector2i((size.x + size.y) * 32, (size.x + size.y) * 16 + height(building_id))


static func frame(building_id: StringName, stage: int) -> Rect2i:
	var row_y: int = LAYOUT[building_id]["row_y"]
	var size: Vector2i = frame_size(building_id)
	return Rect2i(Vector2i(clampi(stage, 0, STAGES - 1) * size.x, row_y), size)


## Pixel of the frame on the footprint's top vertex.
static func anchor(building_id: StringName) -> Vector2i:
	return Vector2i(footprint(building_id).y * 32, height(building_id))
