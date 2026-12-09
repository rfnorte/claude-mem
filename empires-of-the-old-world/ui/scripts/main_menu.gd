class_name MainMenu
extends Control
## Main menu (F8, GDD §13): the illustrated backdrop and the logo, the main
## choices (campaign, free battle, continue, options, quit), the battle set-up
## page (BattleSetup: civilizations, opponent, map) and the campaigns page
## (CampaignScreen, F9) and the credits page (CreditsScreen, F11). Emits intent signals only; the application shell
## decides what happens.

signal new_game_requested
signal civilizations_changed(player_civ: StringName, enemy_civ: StringName)
signal ai_changed(level: StringName)
signal map_changed(template: int, size: int, map_seed: int)
signal continue_requested
signal load_requested
signal options_requested
signal quit_requested
signal campaigns_requested
signal mission_requested(mission_id: StringName, difficulty: int)
## The credits page opened (the shell fills its notices if needed).
signal credits_shown

const BUTTON_SIZE: Vector2 = Vector2(200, 26)
const LOGO_SCALE: int = 2

var campaign_button: Button = Button.new()
var battle_button: Button = Button.new()
var continue_button: Button = Button.new()
var load_button: Button = Button.new()
var options_button: Button = Button.new()
var credits_button: Button = Button.new()
var quit_button: Button = Button.new()
var setup: BattleSetup = BattleSetup.new()
## Starts the battle (on the set-up page).
var new_game_button: Button = setup.start_button
var campaigns: CampaignScreen = CampaignScreen.new()
var credits: CreditsScreen = CreditsScreen.new()

var _home: VBoxContainer = VBoxContainer.new()
var _setup_page: CenterContainer = CenterContainer.new()
var _campaign_page: CenterContainer = CenterContainer.new()
var _credits_page: CenterContainer = CenterContainer.new()
var _version_label: Label = Label.new()


func _ready() -> void:
	var backdrop: PixelPicture = PixelPicture.new()
	backdrop.cover = true
	backdrop.texture = load(UISkin.BACKDROP_PATH) as Texture2D
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_build_home()
	_build_setup()
	_build_campaigns()
	_build_credits()
	_version_label.theme_type_variation = UIThemeBuilder.DIM_LABEL
	_version_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version_label.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_version_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
	_version_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_version_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_version_label)
	set_continue_available(false)
	show_home()


func _build_home() -> void:
	_home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home.alignment = BoxContainer.ALIGNMENT_CENTER
	_home.add_theme_constant_override(&"separation", 14)
	add_child(_home)
	var logo: PixelPicture = PixelPicture.new()
	logo.texture = load(UISkin.LOGO_PATH) as Texture2D
	logo.factor = LOGO_SCALE
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_home.add_child(logo)
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var buttons: VBoxContainer = VBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 6)
	panel.add_child(buttons)
	var entries: Array[Array] = [
		[campaign_button, "MENU_CAMPAIGN", &"banner", campaigns_requested.emit],
		[battle_button, "MENU_NEW_GAME", &"sword", show_setup], [continue_button, "MENU_CONTINUE", &"time", continue_requested.emit],
		[load_button, "MENU_LOAD", &"book", load_requested.emit],
		[options_button, "MENU_OPTIONS", &"menu", options_requested.emit],
		[credits_button, "MENU_CREDITS", &"star", show_credits], [quit_button, "MENU_QUIT", &"cancel", quit_requested.emit],
	]
	for entry: Array in entries:
		var button: Button = entry[0]
		var key: String = entry[1]
		var icon_id: StringName = entry[2]
		var action: Callable = entry[3]
		button.text = key
		button.icon = UIAtlas.icon(icon_id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = BUTTON_SIZE
		button.pressed.connect(action)
		buttons.add_child(button)
	_home.add_child(panel)


func _build_setup() -> void:
	_setup_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_setup_page)
	setup.custom_minimum_size = Vector2(880, 470)
	_setup_page.add_child(setup)
	setup.start_requested.connect(new_game_requested.emit)
	setup.back_requested.connect(show_home)
	setup.civilizations_changed.connect(civilizations_changed.emit)
	setup.ai_changed.connect(ai_changed.emit)
	setup.map_changed.connect(map_changed.emit)


func _build_campaigns() -> void:
	_campaign_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_campaign_page)
	campaigns.custom_minimum_size = Vector2(920, 470)
	_campaign_page.add_child(campaigns)
	campaigns.back_requested.connect(show_home)
	campaigns.mission_requested.connect(mission_requested.emit)


func _build_credits() -> void:
	_credits_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_credits_page)
	credits.custom_minimum_size = Vector2(880, 470)
	_credits_page.add_child(credits)
	credits.back_requested.connect(show_home)


func show_home() -> void:
	_show_page(_home)
	UIAnim.fade_in(_home)
	focus_default_button()


func show_setup() -> void:
	_show_page(_setup_page)
	UIAnim.fade_in(_setup_page)
	setup.focus_default()


## The campaigns page (the shell fills it first with set_campaigns).
func show_campaigns() -> void:
	_show_page(_campaign_page)
	UIAnim.fade_in(_campaign_page)
	campaigns.focus_default()


## The credits page (game credits and the engine's third-party notices).
func show_credits() -> void:
	_show_page(_credits_page)
	UIAnim.fade_in(_credits_page)
	credits_shown.emit()
	credits.open()


func is_credits_visible() -> bool:
	return _credits_page.visible


func _show_page(page: Control) -> void:
	for candidate: Control in [_home, _setup_page, _campaign_page, _credits_page]:
		candidate.visible = candidate == page


func is_campaigns_visible() -> bool:
	return _campaign_page.visible


func set_campaigns(list: Array[CampaignDef], statuses: Dictionary[StringName, int], codex: Array[CodexEntryDef],
		codex_total: int) -> void:
	campaigns.set_campaigns(list, statuses, codex, codex_total)


func is_setup_visible() -> bool:
	return _setup_page.visible


func set_civilizations(player_civ: StringName, enemy_civ: StringName) -> void:
	setup.set_civilizations(player_civ, enemy_civ)


func set_ai(level: StringName) -> void:
	setup.set_ai(level)


func set_map(template: int, map_size: int, map_seed: int) -> void:
	setup.set_map(template, map_size, map_seed)


func set_continue_available(available: bool) -> void:
	continue_button.disabled = not available
	continue_button.tooltip_text = "" if available else "MENU_CONTINUE_UNAVAILABLE"


func focus_default_button() -> void:
	if is_setup_visible():
		setup.focus_default()
	elif is_campaigns_visible():
		campaigns.focus_default()
	elif is_credits_visible():
		credits.back_button.grab_focus()
	elif not continue_button.disabled:
		continue_button.grab_focus()
	else:
		battle_button.grab_focus()
