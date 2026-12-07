extends SceneTree
## Generates the placeholder art and the terrain TileSet.
## Stage "images" writes the PNGs; stage "tileset" (after an import) builds the
## TileSet resource. Use tools/generate_placeholders.sh, which runs both.

const TERRAIN_PNG: String = "res://assets/placeholders/terrain.png"
const OBJECTS_PNG: String = "res://assets/placeholders/objects.png"
const VILLAGER_PNG: String = UnitVisuals.ATLAS_PATH
const BUILDINGS_PNG: String = BuildingVisuals.ATLAS_PATH


func _initialize() -> void:
	var stage: String = "images"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = arg.get_slice("=", 1)
	var ok: bool = _write_images() if stage == "images" else _write_tileset()
	quit(0 if ok else 1)


func _write_images() -> bool:
	var errors: int = 0
	errors += int(PlaceholderArt.build_terrain_atlas().save_png(TERRAIN_PNG) != OK)
	errors += int(PlaceholderArt.build_objects_atlas().save_png(OBJECTS_PNG) != OK)
	errors += int(UnitPlaceholderArt.build_atlas().save_png(VILLAGER_PNG) != OK)
	errors += int(UnitPlaceholderArt.build_deer_atlas().save_png(UnitVisuals.atlas_path(&"deer")) != OK)
	errors += int(BuildingPlaceholderArt.build_atlas().save_png(BUILDINGS_PNG) != OK)
	var civs: DefCatalog = World.load_civ_defs()
	for civ_id: StringName in civs.ids():
		var architecture: StringName = (civs.get_by_id(civ_id) as CivilizationDef).architecture
		errors += int(BuildingPlaceholderArt.build_atlas(architecture).save_png(BuildingVisuals.atlas_path(architecture)) != OK)
	for kind: StringName in MilitaryPlaceholderArt.KINDS:
		errors += int(MilitaryPlaceholderArt.build_atlas(kind).save_png(UnitVisuals.atlas_path(kind)) != OK)
	print("[placeholders] images written (%d errors)" % errors)
	return errors == 0


func _write_tileset() -> bool:
	var texture: Texture2D = load(TerrainVisuals.ATLAS_PATH) as Texture2D
	if texture == null:
		printerr("[placeholders] terrain atlas not imported yet")
		return false
	var tile_set: TileSet = TileSet.new()
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tile_set.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tile_set.tile_size = IsoMath.TILE_SIZE
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = IsoMath.TILE_SIZE
	for row: int in TerrainVisuals.ROWS.size():
		for variant: int in TerrainVisuals.VARIANTS:
			source.create_tile(Vector2i(variant, row))
	tile_set.add_source(source, TerrainVisuals.SOURCE_ID)
	var err: Error = ResourceSaver.save(tile_set, TerrainVisuals.TILESET_PATH)
	print("[placeholders] tileset written: %s" % error_string(err))
	return err == OK
