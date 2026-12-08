class_name FloatingTexts
extends Node2D
## Short texts that rise and fade above a point of the world (F8 feedback,
## ART_GUIDELINES §7.6): resources delivered ("+10" with the resource icon), a
## unit trained, a building finished. Drawn in one _draw with the pixel font,
## with a 1-pixel shadow, magnified to the interface's size (text_scale); at
## most MAX_TEXTS at once (the oldest gives way), so a busy economy never floods
## the screen. The session decides what to show.

const MAX_TEXTS: int = 24
const SECONDS: float = 1.4
const RISE: float = 18.0
## Height above the anchor (feet or building origin) where a text starts.
const LIFT: float = 26.0
## Last fraction of the life spent fading out.
const FADE_FROM: float = 0.6
const SHADOW: Color = Color(0.05, 0.03, 0.02, 0.85)
const FONT: Font = preload("res://assets/ui/fonts/old_world_pixel.fnt")
const ICON_GAP: float = 2.0
## Texts started this close (world pixels) and this recently stack up a line
## instead of covering each other (villagers delivering side by side).
const STACK_DISTANCE: float = 24.0
const STACK_SECONDS: float = 0.5
const LINE_HEIGHT: float = 12.0


## One floating text: anchor in world pixels, text, colour, optional icon.
class Item:
	var at: Vector2
	var text: String
	var colour: Color
	var icon: Texture2D
	var age: float = 0.0


var _items: Array[Item] = []


func _ready() -> void:
	set_process(false)


## Starts a text over `world_position` (world pixels, e.g. a unit's feet).
func spawn(world_position: Vector2, text: String, colour: Color, icon: Texture2D = null) -> void:
	if _items.size() >= MAX_TEXTS:
		_items.pop_front()
	var item: Item = Item.new()
	item.at = world_position - Vector2(0.0, LINE_HEIGHT * text_scale() * _neighbours(world_position))
	item.text = text
	item.colour = colour
	item.icon = icon
	_items.append(item)
	set_process(true)
	queue_redraw()


func count() -> int:
	return _items.size()


## Where text `index` starts (world pixels, after stacking).
func get_anchor(index: int) -> Vector2:
	return _items[index].at


func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for item: Item in _items:
		texts.append(item.text)
	return texts


func clear() -> void:
	_items.clear()
	queue_redraw()


## Ages every text by `delta` seconds and drops the finished ones.
func advance(delta: float) -> void:
	for item: Item in _items:
		item.age += delta
	_items = _items.filter(func(item: Item) -> bool: return item.age < SECONDS)
	if _items.is_empty():
		set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


func _draw() -> void:
	var magnify: float = text_scale()
	for item: Item in _items:
		var life: float = item.age / SECONDS
		var alpha: float = 1.0 if life < FADE_FROM else 1.0 - (life - FADE_FROM) / (1.0 - FADE_FROM)
		var text_size: Vector2 = FONT.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UISkin.FONT_BODY)
		var icon_width: float = item.icon.get_width() + ICON_GAP if item.icon != null else 0.0
		draw_set_transform((item.at + Vector2(0.0, -LIFT)).round(), 0.0, Vector2(magnify, magnify))
		var left: Vector2 = Vector2(-(text_size.x + icon_width) * 0.5, -RISE * life).round()
		if item.icon != null:
			draw_texture(item.icon, left + Vector2(0.0, -item.icon.get_height() + 2.0), Color(1, 1, 1, alpha))
		var baseline: Vector2 = left + Vector2(icon_width, 0.0)
		draw_string(FONT, baseline + Vector2.ONE, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UISkin.FONT_BODY,
			Color(SHADOW, SHADOW.a * alpha))
		draw_string(FONT, baseline, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UISkin.FONT_BODY,
			Color(item.colour, alpha))
	draw_set_transform(Vector2.ZERO)


## Whole-number magnification that shows the texts at the interface's size
## whatever the world zoom (UI scale for this height ÷ zoom, at least 1).
func text_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var zoom: float = get_viewport().get_canvas_transform().get_scale().x
	var ui_scale: float = DisplayMath.auto_ui_scale(int(get_viewport().get_visible_rect().size.y))
	return maxf(1.0, roundf(ui_scale / maxf(zoom, 1.0)))


## Young texts started near `world_position` (each pushes a new one up a line).
func _neighbours(world_position: Vector2) -> int:
	var close: int = 0
	for item: Item in _items:
		if item.age < STACK_SECONDS and absf(item.at.x - world_position.x) < STACK_DISTANCE \
				and item.at.y <= world_position.y + STACK_DISTANCE:
			close += 1
	return close
