class_name HudBanner
extends PanelContainer
## Large announcement under the top bar for the moments that change the match
## (F8): a new age reached. Pops in, stays HOLD_SECONDS, fades out; a new
## banner replaces the one showing. Ignores the mouse so play goes on under it.

const HOLD_SECONDS: float = 3.0
const FADE_SECONDS: float = 0.6

var _icon: PixelPicture = PixelPicture.new()
var _title: Label = Label.new()
var _subtitle: Label = Label.new()
var _tween: Tween = null


func _ready() -> void:
	theme_type_variation = UIThemeBuilder.RIBBON_PANEL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(row)
	_icon.factor = 2
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 0)
	row.add_child(texts)
	_title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	_subtitle.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	for label: Label in [_title, _subtitle]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texts.add_child(label)


## Shows `heading` over `detail` with `icon` (null for none).
func announce(heading: String, detail: String, icon: Texture2D = null) -> void:
	_title.text = heading
	_subtitle.text = detail
	_subtitle.visible = not detail.is_empty()
	_icon.texture = icon
	_icon.visible = icon != null
	visible = true
	modulate.a = 1.0
	reset_size()
	if _tween != null:
		_tween.kill()
	UIAnim.pop(self, 0.25)
	_tween = create_tween()
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(hide)


## "Title · detail" while shown, "" otherwise.
func get_text() -> String:
	if not visible:
		return ""
	return _title.text if _subtitle.text.is_empty() else "%s · %s" % [_title.text, _subtitle.text]
