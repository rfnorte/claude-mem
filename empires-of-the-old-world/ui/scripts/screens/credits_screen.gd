class_name CreditsScreen
extends PanelContainer
## Credits page of the main menu (F11): who made the game, the original assets,
## and the notices of the Godot Engine and its bundled components. The shell
## hands the notices over with set_notices() (LicenseNotices, on first show).

signal back_requested

const SECTIONS: Array[Array] = [
	["CREDITS_GAME_HEADING", "CREDITS_GAME_BODY"],
	["CREDITS_ART_HEADING", "CREDITS_ART_BODY"],
	["CREDITS_HISTORY_HEADING", "CREDITS_HISTORY_BODY"],
]

var back_button: Button = Button.new()
var scroll: ScrollContainer = ScrollContainer.new()

var _engine_license: Label = Label.new()
var _components: Label = Label.new()
var _license_texts: Label = Label.new()
var _filled: bool = false


func _init() -> void:
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 8)
	add_child(page)
	var title: Label = Label.new()
	title.theme_type_variation = UIThemeBuilder.TITLE_LABEL
	title.text = "CREDITS_TITLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(title)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	scroll.add_child(_body())
	back_button.text = "SETUP_BACK"
	back_button.custom_minimum_size = Vector2(120, 26)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(back_requested.emit)
	page.add_child(back_button)


## The engine's licence, one line per bundled component and the licence texts.
func set_notices(engine_license: String, components: PackedStringArray, license_texts: String) -> void:
	_engine_license.text = engine_license
	_components.text = "\n".join(components)
	_license_texts.text = license_texts
	_filled = true


## Scrolls back to the top and focuses the back button.
func open() -> void:
	scroll.scroll_vertical = 0
	back_button.grab_focus()


func is_filled() -> bool:
	return _filled


func component_text() -> String:
	return _components.text


func _body() -> VBoxContainer:
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 4)
	for section: Array in SECTIONS:
		var heading_key: String = section[0]
		var body_key: String = section[1]
		body.add_child(_heading(heading_key))
		body.add_child(_paragraph(Label.new(), body_key, true))
	body.add_child(_heading("CREDITS_ENGINE_HEADING"))
	body.add_child(_paragraph(_engine_license, "", false))
	body.add_child(_heading("CREDITS_COMPONENTS_HEADING"))
	body.add_child(_paragraph(_components, "", false))
	body.add_child(_heading("CREDITS_LICENSES_HEADING"))
	body.add_child(_paragraph(_license_texts, "", false))
	return body


func _heading(key: String) -> Label:
	var label: Label = Label.new()
	label.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	label.text = key
	return label


## Translated body text, or verbatim engine text (never translated).
func _paragraph(label: Label, key: String, translated: bool) -> Label:
	label.text = key
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not translated:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.theme_type_variation = UIThemeBuilder.DIM_LABEL
	return label
