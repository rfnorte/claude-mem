class_name SlotButton
extends Button
## One square slot of the command grid or the production queue: a pixel-art
## picture (icon ×2 or portrait ×1), its hotkey in the corner, an optional
## progress bar along the bottom and a count. Its tooltip is a parchment card
## (name, cost with icons, description, why it is disabled, hotkey); the same
## lines, as plain text, are in tooltip_text (tests, screen readers).
## F8 feedback: a press flashes the slot; clicking a disabled slot that has a
## reason shakes it and emits `denied` with the reason (shown by the HUD).

signal denied(why: String)

const SIZE: Vector2 = Vector2(36, 36)
const PROGRESS_HEIGHT: float = 3.0
const HOTKEY_COLOUR: Color = UISkin.INK_LIGHT
const FLASH_SECONDS: float = 0.18
const FLASH_ALPHA: float = 0.4

## Name shown in the tooltip (translated text).
var title: String = ""
## Cost shown in the tooltip (resource id -> amount); empty: none.
var cost: Dictionary[StringName, int] = {}
var description: String = ""
## Why the slot is disabled (empty when it is not).
var reason: String = ""
var hotkey: Key = KEY_NONE
## 0..1 draws a bar along the bottom; < 0 none.
var progress: float = -1.0:
	set(fraction):
		if fraction == progress:
			return
		progress = fraction
		_overlay.queue_redraw()
var progress_colour: Color = UISkin.INK_GOLD
## Small icon in the bottom-right corner (what a building is for).
var badge: Texture2D = null:
	set(texture):
		if texture == badge:
			return
		badge = texture
		_overlay.queue_redraw()
## Drawn in the bottom-right corner when > 1 (e.g. queued units of one kind).
var count: int = 0:
	set(amount):
		if amount == count:
			return
		count = amount
		_overlay.queue_redraw()

var _picture: PixelPicture = PixelPicture.new()
## Drawn above the picture: hotkey, count and progress.
var _overlay: Control = Control.new()
## Brightness of the press flash (0..FLASH_ALPHA, tweened down).
var _flash: float = 0.0:
	set(amount):
		_flash = amount
		_overlay.queue_redraw()


func _init() -> void:
	theme_type_variation = UIThemeBuilder.SLOT_BUTTON
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


## Shows `texture` at `factor` (16-pixel icons at 2, 32-pixel portraits at 1).
func set_picture(texture: Texture2D, factor: int = 1, picture_material: Material = null) -> void:
	if texture == _picture.texture and factor == _picture.factor and picture_material == _picture.material:
		return  # panels refresh 4 times a second: nothing to relayout
	_picture.texture = texture
	_picture.factor = factor
	_picture.material = picture_material
	_picture.custom_minimum_size = Vector2.ZERO
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func get_picture() -> Texture2D:
	return _picture.texture


## Sets every tooltip part at once and rebuilds the plain tooltip text.
func describe(name_text: String, price: Dictionary[StringName, int] = {}, details: String = "", why_not: String = "") -> void:
	title = name_text
	cost = price
	description = details
	reason = why_not
	var lines: PackedStringArray = [title]
	if not cost.is_empty():
		lines.append(CommandPanel.cost_text(cost))
	if not description.is_empty():
		lines.append(description)
	if not reason.is_empty():
		lines.append(reason)
	tooltip_text = "\n".join(lines)


func hotkey_text() -> String:
	return OS.get_keycode_string(hotkey) if hotkey != KEY_NONE else ""


## Shakes the slot and reports why it cannot be used (only when it says why).
func deny() -> void:
	if reason.is_empty():
		return
	UIAnim.shake(self, 2.0)
	denied.emit(reason)


func get_flash() -> float:
	return _flash


func _pressed() -> void:
	_flash = FLASH_ALPHA
	create_tween().tween_property(self, "_flash", 0.0, FLASH_SECONDS)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if disabled and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		deny()
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED or what == NOTIFICATION_ENABLED:
		_picture.modulate = Color(1, 1, 1, 0.45) if disabled else Color.WHITE
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	var canvas: Control = _overlay
	var font: Font = get_theme_default_font()
	var font_size: int = UISkin.FONT_BODY
	var key: String = hotkey_text()
	if not key.is_empty():
		var at: Vector2 = Vector2(3, 2 + font.get_ascent(font_size))
		canvas.draw_string(font, at + Vector2.ONE, key, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UISkin.SHADOW)
		canvas.draw_string(font, at, key, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HOTKEY_COLOUR if not disabled else UISkin.INK_DIM)
	if badge != null:
		var corner: Vector2 = size - badge.get_size() - Vector2(2, 2)
		canvas.draw_texture(badge, corner)
	if count > 1:
		var amount: String = str(count)
		var width: float = font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var corner: Vector2 = Vector2(size.x - width - 3, size.y - 3 - font.get_descent(font_size))
		canvas.draw_string(font, corner + Vector2.ONE, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UISkin.SHADOW)
		canvas.draw_string(font, corner, amount, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UISkin.INK_LIGHT)
	if _flash > 0.0:
		canvas.draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(1, 1, 1, _flash))
	if progress >= 0.0:
		var bar: Rect2 = Rect2(3, size.y - PROGRESS_HEIGHT - 3, size.x - 6, PROGRESS_HEIGHT)
		canvas.draw_rect(bar, UISkin.SHADOW)
		canvas.draw_rect(Rect2(bar.position, Vector2(floorf(bar.size.x * clampf(progress, 0.0, 1.0)), bar.size.y)), progress_colour)


func _make_custom_tooltip(_for_text: String) -> Object:
	var card: VBoxContainer = VBoxContainer.new()
	card.add_theme_constant_override(&"separation", 2)
	card.add_child(_tooltip_label(title + ("  [%s]" % hotkey_text() if hotkey != KEY_NONE else ""), UISkin.INK_DARK))
	if not cost.is_empty():
		card.add_child(CostRow.build(cost, true))
	if not description.is_empty():
		card.add_child(_tooltip_label(description, Color(UISkin.INK_DARK, 0.8)))
	if not reason.is_empty():
		card.add_child(_tooltip_label(reason, Color("9a2a1a")))
	return card


func _tooltip_label(line: String, colour: Color) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = line
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 200
	label.add_theme_color_override(&"font_color", colour)
	label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
	return label
