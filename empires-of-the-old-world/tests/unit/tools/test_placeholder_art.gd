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


func test_villager_atlas_matches_committed_png() -> void:
	var committed: Image = _load_png(UnitVisuals.ATLAS_PATH)
	var generated: Image = UnitPlaceholderArt.build_atlas()
	assert_eq(generated.get_size(), UnitVisuals.ATLAS_SIZE)
	assert_true(generated.get_data() == committed.get_data(), "villager.png is up to date (run tools/generate_placeholders.sh)")


func test_deer_and_building_atlases_match_committed_pngs() -> void:
	var deer: Image = UnitPlaceholderArt.build_deer_atlas()
	assert_eq(deer.get_size(), UnitVisuals.ATLAS_SIZE)
	assert_true(deer.get_data() == _load_png(UnitVisuals.atlas_path(&"deer")).get_data(), "deer.png is up to date")
	var buildings: Image = BuildingPlaceholderArt.build_atlas()
	assert_eq(buildings.get_size(), BuildingVisuals.ATLAS_SIZE)
	assert_true(buildings.get_data() == _load_png(BuildingVisuals.ATLAS_PATH).get_data(), "buildings.png is up to date")


func test_every_building_def_has_four_stage_frames_inside_the_atlas() -> void:
	var defs: DefCatalog = DefCatalog.load_directory(WorldMap.BUILDING_DIR)
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, BuildingVisuals.ATLAS_SIZE)
	var atlas: Image = BuildingPlaceholderArt.build_atlas()
	for building_id: StringName in defs.ids():
		assert_true(BuildingVisuals.has_visual(building_id), "%s has a visual" % building_id)
		if not BuildingVisuals.has_visual(building_id):
			continue
		var def: BuildingDef = defs.get_by_id(building_id) as BuildingDef
		assert_eq(BuildingVisuals.footprint(building_id), def.footprint, "%s footprint" % building_id)
		assert_eq(BuildingVisuals.is_flat(building_id), not def.blocks_movement, "%s flat iff walkable" % building_id)
		var previous: Rect2i = Rect2i()
		for stage: int in BuildingVisuals.STAGES:
			var rect: Rect2i = BuildingVisuals.frame(building_id, stage)
			assert_true(bounds.encloses(rect), "%s/%d inside" % [building_id, stage])
			assert_false(rect.intersects(previous), "%s/%d does not overlap" % [building_id, stage])
			assert_true(atlas.get_region(rect).get_used_rect().has_area(), "%s/%d drawn" % [building_id, stage])
			previous = rect


func test_unknown_visual_ids_fall_back_to_the_villager() -> void:
	assert_eq(UnitVisuals.atlas_path(&"villager"), UnitVisuals.ATLAS_PATH)
	assert_eq(UnitVisuals.atlas_path(&"dragon"), UnitVisuals.ATLAS_PATH)


func test_villager_frames_stand_on_the_feet_and_fit_the_figure_height() -> void:
	var atlas: Image = UnitPlaceholderArt.build_atlas()
	for row: int in UnitVisuals.Row.size():
		for animation: UnitVisuals.Anim in [UnitVisuals.Anim.IDLE, UnitVisuals.Anim.WALK]:
			for frame: int in UnitVisuals.frame_count(animation):
				var rect: Rect2i = UnitVisuals.frame_rect(row as UnitVisuals.Row, animation, frame)
				var used: Rect2i = atlas.get_region(rect).get_used_rect()
				assert_between(used.size.y, 22, 30, "figure height row %d frame %d" % [row, frame])
				assert_lte(used.end.y, UnitVisuals.FEET.y + 2, "feet on the anchor")


func test_military_atlases_match_committed_pngs_and_stand_on_the_feet() -> void:
	for kind: StringName in MilitaryPlaceholderArt.KINDS:
		var atlas: Image = MilitaryPlaceholderArt.build_atlas(kind)
		assert_eq(atlas.get_size(), UnitVisuals.ATLAS_SIZE)
		assert_true(atlas.get_data() == _load_png(UnitVisuals.atlas_path(kind)).get_data(), "%s.png is up to date" % kind)
		for row: int in UnitVisuals.Row.size():
			var rect: Rect2i = UnitVisuals.frame_rect(row as UnitVisuals.Row, UnitVisuals.Anim.IDLE, 0)
			var used: Rect2i = atlas.get_region(rect).get_used_rect()
			assert_true(used.has_area(), "%s row %d drawn" % [kind, row])
			assert_lte(used.end.y, UnitVisuals.FEET.y + 3, "%s feet on the anchor" % kind)
			assert_gte(used.end.y, UnitVisuals.FEET.y - 2, "%s not floating" % kind)


func test_every_military_unit_def_has_its_own_atlas() -> void:
	var catalog: DefCatalog = DefCatalog.load_directory("res://data/units")
	for id: StringName in catalog.ids():
		var def: UnitDef = catalog.get_by_id(id) as UnitDef
		if def.tags.has(&"military"):
			assert_true(UnitVisuals.ATLASES.has(def.visual_id), "%s has an atlas" % id)
			assert_ne(UnitVisuals.atlas_path(def.visual_id), UnitVisuals.ATLAS_PATH, "%s is not drawn as a villager" % id)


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
	for object_id: StringName in ObjectVisuals.LAYOUT:
		for variant: int in ObjectVisuals.variant_count(object_id):
			assert_true(bounds.encloses(ObjectVisuals.frame(object_id, variant)), "%s/%d" % [object_id, variant])


func _load_png(path: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image


## F6: one building atlas per civilization architecture, committed and up to
## date; shared buildings change with the architecture, a civilization's own
## building looks the same in every atlas (always in its own style).
func test_architecture_atlases_match_committed_pngs() -> void:
	var civs: DefCatalog = World.load_civ_defs()
	var generic: Image = _load_png(BuildingVisuals.ATLAS_PATH)
	var house: Rect2i = BuildingVisuals.frame(&"building.house", 3)
	var hippodrome: Rect2i = BuildingVisuals.frame(&"building.hippodrome", 3)
	var architectures: Array[StringName] = []
	for civ_id: StringName in civs.ids():
		var architecture: StringName = (civs.get_by_id(civ_id) as CivilizationDef).architecture
		assert_false(architectures.has(architecture), "%s has its own architecture" % civ_id)
		architectures.append(architecture)
		var committed: Image = _load_png(BuildingVisuals.atlas_path(architecture))
		assert_eq(committed.get_size(), BuildingVisuals.ATLAS_SIZE)
		assert_true(BuildingPlaceholderArt.build_atlas(architecture).get_data() == committed.get_data(),
			"%s is up to date" % BuildingVisuals.atlas_path(architecture))
		assert_false(committed.get_region(house).get_data() == generic.get_region(house).get_data(), "%s houses differ" % civ_id)
		assert_true(committed.get_region(hippodrome).get_data() == generic.get_region(hippodrome).get_data(),
			"the hippodrome is always Byzantine")
	assert_eq(BuildingVisuals.atlas_path(&""), BuildingVisuals.ATLAS_PATH)
