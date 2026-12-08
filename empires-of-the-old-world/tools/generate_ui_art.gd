extends SceneTree
## Generates the UI art (F8, ART_GUIDELINES §7, ADR-056) under assets/ui/:
##   --stage=images  the "Old World Pixel" font, the 9-slice frames, the icons,
##                   the portraits, the menu backdrop and the logo;
##   --stage=theme   (after an import) ui/themes/old_world_theme.tres.
## Deterministic (test_ui_art.gd rebuilds and compares). Use tools/generate_ui_art.sh.

const UI_DIR: String = "res://assets/ui/"
const FONT_DIR: String = "res://assets/ui/fonts/"
const FONT_NAME: String = "old_world_pixel"
## The project theme (project.godot gui/theme/custom).
const THEME_PATH: String = "res://ui/themes/old_world_theme.tres"


func _initialize() -> void:
	var stage: String = "images"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="):
			stage = argument.substr(8)
	var ok: bool = _write_theme() if stage == "theme" else _write_images()
	quit(0 if ok else 1)


func _write_images() -> bool:
	var errors: int = 0
	var font_source: String = FileAccess.get_file_as_string(UIFontArt.SOURCE_PATH)
	var font: Dictionary = UIFontArt.build(font_source, FONT_NAME + ".png")
	errors += _save_png(font["image"], FONT_DIR + FONT_NAME + ".png")
	errors += _save_text(font["fnt"], FONT_DIR + FONT_NAME + ".fnt")
	var icons: Dictionary = UIIconArt.build(FileAccess.get_file_as_string(UIIconArt.SOURCE_PATH))
	errors += _save_png(icons["image"], UISkin.ICONS_PATH)
	errors += _save_text(JSON.stringify(icons["index"], "\t", true) + "\n", UISkin.ICON_INDEX_PATH)
	var portraits: Dictionary = UIPortraitArt.build()
	errors += _save_png(portraits["image"], UISkin.PORTRAITS_PATH)
	errors += _save_text(JSON.stringify(portraits["index"], "\t", true) + "\n", UISkin.PORTRAIT_INDEX_PATH)
	errors += _save_png(UIFrameArt.build_atlas(), UISkin.FRAMES_PATH)
	errors += _save_png(UIBackdropArt.build_backdrop(), UISkin.BACKDROP_PATH)
	errors += _save_png(UIBackdropArt.build_logo(font_source), UISkin.LOGO_PATH)
	print("[ui_art] images written (%d errors)" % errors)
	return errors == 0


func _write_theme() -> bool:
	var frames: Texture2D = load(UISkin.FRAMES_PATH) as Texture2D
	var font: Font = load(UISkin.FONT_PATH) as Font
	if frames == null or font == null:
		printerr("[ui_art] frames or font not imported yet")
		return false
	var err: Error = ResourceSaver.save(UIThemeBuilder.build(frames, font), THEME_PATH)
	print("[ui_art] theme written: %s" % error_string(err))
	return err == OK


## `value` is an Image (Variant: it usually comes out of a build dictionary).
func _save_png(value: Variant, path: String) -> int:
	var image: Image = value
	return int(image.save_png(path) != OK)


func _save_text(value: Variant, path: String) -> int:
	var text: String = value
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return 1
	file.store_string(text)
	return 0
