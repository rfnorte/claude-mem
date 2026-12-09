extends GutTest
## F8 UI art pipeline (ART_GUIDELINES §7, ADR-056): the committed font, icons,
## frames, portraits, backdrop, logo and theme are exactly what the generators
## produce; the font draws every translated text; the skin's pieces fit the atlas.

const TRANSLATIONS: String = "res://localization/ui.csv"
const THEME_PATH: String = "res://ui/themes/old_world_theme.tres"
const SCRATCH_THEME: String = "user://test_ui_theme.tres"


func test_font_draws_every_translated_text() -> void:
	var source: String = FileAccess.get_file_as_string(UIFontArt.SOURCE_PATH)
	var file: FileAccess = FileAccess.open(TRANSLATIONS, FileAccess.READ)
	var text: String = ""
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		for column: int in range(1, row.size()):
			text += row[column]
	assert_gt(text.length(), 1000, "translations read")
	assert_eq(UIFontArt.missing_characters(source, text), "", "characters without a glyph")


func test_composed_accents_sit_above_their_base() -> void:
	var marks: Dictionary[String, UIFontArt.Glyph] = {}
	var glyphs: Dictionary[int, UIFontArt.Glyph] = UIFontArt.parse(FileAccess.get_file_as_string(UIFontArt.SOURCE_PATH), marks)
	for composed: String in UIFontArt.COMPOSED:
		var glyph: UIFontArt.Glyph = glyphs.get(composed.unicode_at(0), null)
		assert_not_null(glyph, "%s composed" % composed)
		if glyph == null:
			continue
		var base_char: String = UIFontArt.COMPOSED[composed][0]
		var base: UIFontArt.Glyph = glyphs[base_char.unicode_at(0)]
		var cedilla: bool = composed in ["ç", "Ç"]
		assert_true(glyph.top > base.top or cedilla, "%s has a mark above" % composed)
		assert_true(glyph.top <= UIFontArt.ASCENT + 3, "%s fits the line" % composed)


func test_committed_font_matches_the_generator() -> void:
	var built: Dictionary = UIFontArt.build(FileAccess.get_file_as_string(UIFontArt.SOURCE_PATH), "old_world_pixel.png")
	var image: Image = built["image"]
	assert_true(image.get_data() == _load_png("res://assets/ui/fonts/old_world_pixel.png").get_data(), "font png up to date (tools/generate_ui_art.sh)")
	var fnt: String = built["fnt"]
	assert_eq(fnt, FileAccess.get_file_as_string("res://assets/ui/fonts/old_world_pixel.fnt"), "font descriptor up to date")


func test_icons_use_only_palette_letters_and_match_the_atlas() -> void:
	var source: String = FileAccess.get_file_as_string(UIIconArt.SOURCE_PATH)
	assert_eq(UIIconArt.unknown_letters(source), "")
	var built: Dictionary = UIIconArt.build(source)
	var image: Image = built["image"]
	assert_true(image.get_data() == _load_png(UISkin.ICONS_PATH).get_data(), "icons.png up to date")
	assert_eq(JSON.stringify(built["index"], "\t", true) + "\n", FileAccess.get_file_as_string(UISkin.ICON_INDEX_PATH))
	for rows: PackedStringArray in UIIconArt.parse(source).values():
		assert_lte(rows.size(), UIIconArt.CELL)


func test_frames_backdrop_and_logo_match_the_generator() -> void:
	assert_true(UIFrameArt.build_atlas().get_data() == _load_png(UISkin.FRAMES_PATH).get_data(), "frames.png up to date")
	assert_true(UIBackdropArt.build_backdrop().get_data() == _load_png(UISkin.BACKDROP_PATH).get_data(), "backdrop.png up to date")
	var font_source: String = FileAccess.get_file_as_string(UIFontArt.SOURCE_PATH)
	assert_true(UIBackdropArt.build_logo(font_source).get_data() == _load_png(UISkin.LOGO_PATH).get_data(), "logo.png up to date")


## F11: the game icon, its .ico and the boot splash are generated and wired.
func test_icon_ico_and_splash_match_the_generator_and_the_project() -> void:
	var icons: Array[Image] = UIReleaseArt.build_icons()
	assert_eq(icons.size(), UIReleaseArt.ICON_SIZES.size())
	assert_true(icons[icons.size() - 1].get_data() == _load_png(UIReleaseArt.ICON_PATH).get_data(), "icon.png up to date")
	var ico: PackedByteArray = FileAccess.get_file_as_bytes(UIReleaseArt.ICO_PATH)
	assert_true(ico == UIReleaseArt.build_ico(icons), "icon.ico up to date")
	assert_eq(ico.decode_u16(2), 1, "an icon resource")
	assert_eq(ico.decode_u16(4), UIReleaseArt.ICON_SIZES.size(), "one entry per size")
	var font_source: String = FileAccess.get_file_as_string(UIFontArt.SOURCE_PATH)
	var splash: Image = UIReleaseArt.build_splash(UIBackdropArt.build_logo(font_source))
	assert_true(splash.get_data() == _load_png(UIReleaseArt.SPLASH_PATH).get_data(), "splash.png up to date")
	assert_eq(str(ProjectSettings.get_setting("application/config/icon")), UIReleaseArt.ICON_PATH)
	assert_eq(str(ProjectSettings.get_setting("application/config/windows_native_icon")), UIReleaseArt.ICO_PATH)
	assert_eq(str(ProjectSettings.get_setting("application/boot_splash/image")), UIReleaseArt.SPLASH_PATH)
	var filtered: bool = ProjectSettings.get_setting("application/boot_splash/use_filter")
	assert_false(filtered, "pixel art stays sharp")


func test_portraits_cover_every_unit_and_building_in_every_architecture() -> void:
	var built: Dictionary = UIPortraitArt.build()
	var image: Image = built["image"]
	assert_true(image.get_data() == _load_png(UISkin.PORTRAITS_PATH).get_data(), "portraits.png up to date")
	var index: Dictionary = built["index"]
	for visual_id: StringName in UnitVisuals.ATLASES:
		assert_true(index.has(UIPortraitArt.unit_key(visual_id)), "portrait of %s" % visual_id)
	for architecture: StringName in UIPortraitArt.ARCHITECTURES:
		for building_id: StringName in BuildingVisuals.LAYOUT:
			assert_true(index.has(UIPortraitArt.building_key(building_id, architecture)), "%s@%s" % [building_id, architecture])
	for key: String in index:
		var cell: int = index[key]
		var rect: Rect2i = Rect2i(Vector2i(cell % UIPortraitArt.COLUMNS, cell / UIPortraitArt.COLUMNS) * UIPortraitArt.CELL, Vector2i.ONE * UIPortraitArt.CELL)
		assert_true(image.get_region(rect).get_used_rect().has_area(), "%s drawn" % key)


func test_skin_pieces_fit_the_atlas_without_overlapping() -> void:
	var bounds: Rect2i = Rect2i(Vector2i.ZERO, UISkin.FRAMES_SIZE)
	var atlas: Image = UIFrameArt.build_atlas()
	var placed: Array[Rect2i] = []
	for piece: StringName in UISkin.PIECES:
		var rect: Rect2i = UISkin.region(piece)
		assert_true(bounds.encloses(rect), "%s inside" % piece)
		assert_true(UISkin.margin(piece) * 2 < maxi(rect.size.x, rect.size.y) or UISkin.margin(piece) == 0, "%s margin" % piece)
		for other: Rect2i in placed:
			assert_false(rect.intersects(other), "%s overlaps another piece" % piece)
		assert_true(atlas.get_region(rect).get_used_rect().has_area(), "%s drawn" % piece)
		placed.append(rect)
	assert_eq(UISkin.panel_for(&"viking"), &"panel_viking")
	assert_eq(UISkin.panel_for(&"atlantean"), &"panel")


func test_committed_theme_matches_a_fresh_build() -> void:
	var frames: Texture2D = load(UISkin.FRAMES_PATH) as Texture2D
	var font: Font = load(UISkin.FONT_PATH) as Font
	assert_eq(ResourceSaver.save(UIThemeBuilder.build(frames, font), SCRATCH_THEME), OK)
	var fresh: String = FileAccess.get_file_as_string(SCRATCH_THEME)
	var committed: String = FileAccess.get_file_as_string(THEME_PATH)
	assert_eq(_without_ext_ids(fresh), _without_ext_ids(committed), "theme up to date (tools/generate_ui_art.sh)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_THEME))


func test_theme_is_the_project_theme_and_styles_the_screens() -> void:
	var project_theme: String = ProjectSettings.get_setting("gui/theme/custom")
	assert_eq(project_theme, THEME_PATH)
	var theme: Theme = load(THEME_PATH) as Theme
	assert_eq(theme.default_font_size, UISkin.FONT_BODY)
	for type: StringName in [&"Button", &"OptionButton", &"PanelContainer", &"TooltipPanel", &"ProgressBar", &"HSlider"]:
		assert_gt(theme.get_stylebox_list(type).size(), 0, "%s styled" % type)
	for variation: StringName in [UIThemeBuilder.SLOT_BUTTON, UIThemeBuilder.TITLE_LABEL, UIThemeBuilder.PARCHMENT_PANEL]:
		assert_true(theme.is_type_variation(variation, theme.get_type_variation_base(variation)), "%s defined" % variation)
	assert_eq(UIThemeBuilder.panel_variation(&"mongol"), &"PanelMongol")
	assert_true(theme.has_stylebox(&"panel", &"PanelMongol"))
	assert_eq(UIThemeBuilder.panel_variation(&""), &"PanelContainer")


## External-resource ids depend on where a resource is saved; drop their suffix.
func _without_ext_ids(text: String) -> String:
	var ids: RegEx = RegEx.create_from_string("(\\d+)_[a-z0-9]+")
	return ids.sub(text, "$1", true)


func _load_png(path: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGBA8)
	return image
