extends GutTest
## The committed placeholder PNGs are exactly what PlaceholderArt generates
## (deterministic art pipeline) and terrain tiles follow the diamond mask.


func test_terrain_atlas_matches_committed_png() -> void:
	var committed: Image = _load_png(TerrainVisuals.ATLAS_PATH)
	var generated: Image = PlaceholderArt.build_terrain_atlas()
	assert_eq(generated.get_size(), committed.get_size())
	assert_true(generated.get_data() == committed.get_data(), "terrain.png is up to date (run tools/generate_placeholders.sh)")


func test_objects_atlas_matches_committed_png() -> void:
	var committed: Image = _load_png(ObjectVisuals.ATLAS_PATH)
	var generated: Image = PlaceholderArt.build_objects_atlas()
	assert_eq(generated.get_size(), ObjectVisuals.ATLAS_SIZE)
	assert_true(generated.get_data() == committed.get_data(), "objects.png is up to date (run tools/generate_placeholders.sh)")


func test_terrain_tiles_follow_diamond_mask() -> void:
	var atlas: Image = PlaceholderArt.build_terrain_atlas()
	var errors: int = 0
	for row: int in TerrainVisuals.ROWS.size():
		for variant: int in TerrainVisuals.VARIANTS:
			var offset: Vector2i = Vector2i(variant, row) * IsoMath.TILE_SIZE
			for y: int in IsoMath.TILE_SIZE.y:
				var span: Vector2i = IsoMath.diamond_row_span(y)
				for x: int in IsoMath.TILE_SIZE.x:
					var inside: bool = x >= span.x and x < span.y
					var alpha: float = atlas.get_pixel(offset.x + x, offset.y + y).a
					if inside != (alpha > 0.99) or (not inside and alpha > 0.0):
						errors += 1
	assert_eq(errors, 0, "opaque inside the diamond, transparent outside")


func test_object_frames_fit_the_atlas() -> void:
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, ObjectVisuals.ATLAS_SIZE)
	for object_id: StringName in [&"obstacle.tree", &"obstacle.rock", &"obstacle.boulder", &"obstacle.outcrop", &"decor.peak"]:
		for variant: int in ObjectVisuals.variant_count(object_id):
			assert_true(bounds.encloses(ObjectVisuals.frame(object_id, variant)), "%s/%d" % [object_id, variant])


func _load_png(path: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image
