class_name UIReleaseArt
extends RefCounted
## F11 release art, generated like the rest of the UI art (ADR-056,
## tools/generate_ui_art.sh): the game icon (a 32×32 pixel-art watchtower
## with a banner, light from the top left, gold frame), its Windows .ico
## (PNG entries, nearest-neighbour sizes) and the boot splash (the logo at an
## integer scale). Original art, no third-party source.

const ICON_PATH: String = "res://assets/icon.png"
const ICO_PATH: String = "res://assets/icon.ico"
const SPLASH_PATH: String = "res://assets/ui/splash.png"
const ICON_BASE: int = 32
const ICON_SIZES: Array[int] = [16, 24, 32, 48, 64, 128, 256]
const SPLASH_SCALE: int = 4
## Boot splash background (project.godot application/boot_splash/bg_color).
const SPLASH_BG: Color = Color("14141a")

const BG_DARK: Color = Color("1a1620")
const BG_LIGHT: Color = Color("2a2433")
const FRAME_LIGHT: Color = Color("f2c84b")
const FRAME_DARK: Color = Color("a8661e")
const STONE_LIGHT: Color = Color("e0cda0")
const STONE: Color = Color("b9a27a")
const STONE_SHADE: Color = Color("8a7558")
const STONE_LINE: Color = Color("6e5c44")
const DOOR: Color = Color("3a2a1e")
const WINDOW_GLOW: Color = Color("ffc860")
const POLE: Color = Color("5a4630")
const BANNER: Color = Color("b8283a")
const BANNER_SHADE: Color = Color("7e1626")
const EMBLEM: Color = Color("f2c84b")
const GRASS: Color = Color("4f8a34")
const GRASS_SHADE: Color = Color("2f5a22")


## The 32×32 icon drawn cell by cell.
static func build_icon_base() -> Image:
	var image: Image = Image.create(ICON_BASE, ICON_BASE, false, Image.FORMAT_RGBA8)
	_fill(image, Rect2i(1, 1, 30, 30), BG_DARK)
	for y: int in range(2, 16):
		_fill(image, Rect2i(2, y, 28, 1), BG_DARK.lerp(BG_LIGHT, 1.0 - (y - 2) / 14.0))
	_frame(image)
	_fill(image, Rect2i(3, 25, 26, 4), GRASS)
	_fill(image, Rect2i(3, 28, 26, 1), GRASS_SHADE)
	_tower(image)
	_banner(image)
	return image


## Every icon size, scaled without filtering from the 32×32 base.
static func build_icons() -> Array[Image]:
	var base: Image = build_icon_base()
	var images: Array[Image] = []
	for size: int in ICON_SIZES:
		var copy: Image = base.duplicate() as Image
		copy.resize(size, size, Image.INTERPOLATE_NEAREST)
		images.append(copy)
	return images


## A Windows .ico holding one PNG entry per image (Vista+ format).
static func build_ico(images: Array[Image]) -> PackedByteArray:
	var header: StreamPeerBuffer = StreamPeerBuffer.new()
	header.put_u16(0)
	header.put_u16(1)
	header.put_u16(images.size())
	var payloads: Array[PackedByteArray] = []
	var offset: int = 6 + 16 * images.size()
	for image: Image in images:
		var png: PackedByteArray = image.save_png_to_buffer()
		payloads.append(png)
		header.put_u8(image.get_width() % 256)
		header.put_u8(image.get_height() % 256)
		header.put_u8(0)
		header.put_u8(0)
		header.put_u16(1)
		header.put_u16(32)
		header.put_u32(png.size())
		header.put_u32(offset)
		offset += png.size()
	var bytes: PackedByteArray = header.data_array
	for png: PackedByteArray in payloads:
		bytes.append_array(png)
	return bytes


## The boot splash: the logo at SPLASH_SCALE on a transparent canvas.
static func build_splash(logo: Image) -> Image:
	var splash: Image = logo.duplicate() as Image
	splash.resize(logo.get_width() * SPLASH_SCALE, logo.get_height() * SPLASH_SCALE, Image.INTERPOLATE_NEAREST)
	return splash


static func _frame(image: Image) -> void:
	for i: int in range(1, 31):
		image.set_pixel(i, 1, FRAME_LIGHT)
		image.set_pixel(1, i, FRAME_LIGHT)
		image.set_pixel(i, 30, FRAME_DARK)
		image.set_pixel(30, i, FRAME_DARK)
	for corner: Vector2i in [Vector2i(1, 1), Vector2i(30, 1), Vector2i(1, 30), Vector2i(30, 30)]:
		image.set_pixelv(corner, Color.TRANSPARENT)


static func _tower(image: Image) -> void:
	_fill(image, Rect2i(10, 12, 12, 14), STONE)
	_fill(image, Rect2i(10, 12, 2, 14), STONE_LIGHT)
	_fill(image, Rect2i(19, 12, 3, 14), STONE_SHADE)
	_fill(image, Rect2i(9, 10, 14, 2), STONE_LIGHT)
	_fill(image, Rect2i(20, 10, 3, 2), STONE)
	for x: int in [9, 13, 17, 21]:
		_fill(image, Rect2i(x, 8, 2, 2), STONE_LIGHT if x < 20 else STONE)
	for y: int in [15, 19, 23]:
		_fill(image, Rect2i(12, y, 7, 1), STONE_LINE)
	_fill(image, Rect2i(14, 21, 4, 5), DOOR)
	_fill(image, Rect2i(15, 20, 2, 1), DOOR)
	_fill(image, Rect2i(13, 13, 2, 2), WINDOW_GLOW)
	_fill(image, Rect2i(17, 13, 2, 2), WINDOW_GLOW)


static func _banner(image: Image) -> void:
	_fill(image, Rect2i(15, 2, 1, 6), POLE)
	_fill(image, Rect2i(16, 2, 7, 4), BANNER)
	_fill(image, Rect2i(16, 5, 7, 1), BANNER_SHADE)
	_fill(image, Rect2i(18, 3, 2, 2), EMBLEM)


static func _fill(image: Image, rect: Rect2i, colour: Color) -> void:
	image.fill_rect(rect, colour)
