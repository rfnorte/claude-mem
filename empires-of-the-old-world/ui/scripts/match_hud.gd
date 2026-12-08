class_name MatchHud
extends Control
## In-match HUD (GDD §13, F8). Top bar: resources and population, the
## civilization's emblem with its age and the technology tree button, the match
## clock and the menu button. Bottom: minimap with the idle-villager button
## (left), the selection panel (centre), the command grid with its production
## queue (right). Notifications slide in above the minimap; refusals appear as a
## short message under the top bar that shakes; a new age is announced by a
## banner. A campaign mission adds its MissionOverlay (F9). The world debug tools (map generation,
## overlays, cell inspection, test armies and the forced victory/defeat) are
## hidden until F10 (action toggle_debug_tools).

signal victory_requested
signal defeat_requested
signal pause_requested
signal idle_villager_requested

const MESSAGE_SECONDS: float = 2.5
const MARGIN: float = 6.0
const MINIMAP_SIZE: Vector2 = Vector2(176, 96)
const WORLD_DEBUG_SCENE: PackedScene = preload("res://ui/scenes/world_debug_panel.tscn")
const CELL_INFO_SCENE: PackedScene = preload("res://ui/scenes/cell_info_panel.tscn")

var resource_bar: ResourceBar = ResourceBar.new()
var selection_panel: SelectionPanel = SelectionPanel.new()
var command_panel: CommandPanel = CommandPanel.new()
var tech_tree_panel: TechTreePanel = TechTreePanel.new()
var minimap: Minimap = Minimap.new()
var notifications: NotificationFeed = NotificationFeed.new()
var banner: HudBanner = HudBanner.new()
## Objectives, dialogues and history cards of a campaign mission (F9; hidden in free battles).
var mission_overlay: MissionOverlay = MissionOverlay.new()
var idle_button: SlotButton = SlotButton.new()
var menu_button: Button = Button.new()
var world_debug_panel: WorldDebugPanel = WORLD_DEBUG_SCENE.instantiate()
var cell_info_panel: CellInfoPanel = CELL_INFO_SCENE.instantiate()
var victory_button: Button = Button.new()
var defeat_button: Button = Button.new()

var _clock_label: Label = Label.new()
var _message_label: Label = Label.new()
var _message_tween: Tween = null
var _last_message: String = ""
var _debug_layer: Control = Control.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_bottom()
	_build_overlays()
	_build_debug_layer()
	set_elapsed_seconds(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_debug_tools"):
		set_debug_visible(not _debug_layer.visible)
		get_viewport().set_input_as_handled()


func set_debug_visible(shown: bool) -> void:
	_debug_layer.visible = shown


func is_debug_visible() -> bool:
	return _debug_layer.visible


## Shows `text` under the top bar for MESSAGE_SECONDS with a shake, then fades
## it out (refusals).
func show_message(text: String) -> void:
	_last_message = text
	_message_label.text = text
	_message_label.modulate.a = 1.0
	UIAnim.shake(_message_label)
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.5)
	_message_tween.tween_callback(func() -> void: _last_message = "")


## Adds a line to the notifications (events); it is also the latest message.
func notify(text: String, icon_id: StringName = &"", colour: Color = UISkin.INK_LIGHT) -> void:
	_last_message = text
	notifications.post(text, icon_id, colour)


func get_message_label() -> Label:
	return _message_label


## The latest message or notification still shown ("" when none).
func get_message() -> String:
	return _last_message


func set_elapsed_seconds(seconds: float) -> void:
	_clock_label.text = UIFormat.clock(int(seconds))


func get_clock_text() -> String:
	return _clock_label.text


## Idle villagers of the player (the button hides at 0).
func set_idle_villagers(count: int) -> void:
	idle_button.visible = count > 0
	idle_button.count = count
	idle_button.describe(tr("HUD_IDLE_VILLAGERS") % count, {}, tr("HUD_IDLE_HINT"))


func _build_top_bar() -> void:
	var bar: PanelContainer = PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	bar.add_child(row)
	row.add_child(resource_bar)
	row.add_child(_spacer())
	var centre: HBoxContainer = HBoxContainer.new()
	row.add_child(centre)
	resource_bar.move_age_row_to.call_deferred(centre)
	resource_bar.tech_tree_requested.connect(tech_tree_panel.toggle)
	row.add_child(_spacer())
	var clock: HBoxContainer = HBoxContainer.new()
	clock.add_theme_constant_override(&"separation", 3)
	clock.tooltip_text = "HUD_CLOCK"
	clock.mouse_filter = Control.MOUSE_FILTER_PASS
	var clock_icon: PixelPicture = PixelPicture.new()
	clock_icon.texture = UIAtlas.icon(&"time")
	clock.add_child(clock_icon)
	_clock_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clock.add_child(_clock_label)
	row.add_child(clock)
	menu_button.icon = UIAtlas.icon(&"menu")
	menu_button.tooltip_text = "HUD_MENU"
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.pressed.connect(pause_requested.emit)
	row.add_child(menu_button)


## Minimap (with the idle-villager button above it), selection and commands
## along the bottom, in containers so each panel takes only the room it needs.
func _build_bottom() -> void:
	var frame: MarginContainer = MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right", &"margin_bottom"]:
		frame.add_theme_constant_override(side, int(MARGIN))
	add_child(frame)
	var column: VBoxContainer = _box(VBoxContainer.new())
	frame.add_child(column)
	var filler: Control = _spacer()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(filler)
	var bottom: HBoxContainer = _box(HBoxContainer.new())
	bottom.add_theme_constant_override(&"separation", int(MARGIN))
	column.add_child(bottom)
	var left: VBoxContainer = _box(VBoxContainer.new())
	left.size_flags_vertical = Control.SIZE_SHRINK_END
	idle_button.set_picture(UIAtlas.icon(&"idle"), 2)
	idle_button.pressed.connect(idle_villager_requested.emit)
	idle_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	idle_button.hide()
	left.add_child(idle_button)
	var map_frame: PanelContainer = PanelContainer.new()
	minimap.custom_minimum_size = MINIMAP_SIZE
	map_frame.add_child(minimap)
	left.add_child(map_frame)
	bottom.add_child(left)
	bottom.add_child(_spacer())
	selection_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	selection_panel.hide()
	bottom.add_child(selection_panel)
	bottom.add_child(_spacer())
	command_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	command_panel.hide()
	command_panel.order_denied.connect(show_message)
	bottom.add_child(command_panel)


func _build_overlays() -> void:
	notifications.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	notifications.grow_vertical = Control.GROW_DIRECTION_BEGIN
	notifications.offset_left = MARGIN
	notifications.offset_bottom = -MINIMAP_SIZE.y - SlotButton.SIZE.y - 3 * MARGIN - 12
	notifications.offset_top = notifications.offset_bottom
	add_child(notifications)
	# Full width with centred text: its rest position never depends on the text, so a shake always ends there.
	_message_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_message_label.offset_top = 52
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_label.add_theme_color_override(&"font_color", UISkin.INK_RED)
	_message_label.add_theme_color_override(&"font_shadow_color", UISkin.SHADOW)
	_message_label.add_theme_constant_override(&"shadow_offset_x", 1)
	_message_label.add_theme_constant_override(&"shadow_offset_y", 1)
	_message_label.modulate.a = 0.0
	add_child(_message_label)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.offset_top = 72
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(banner)
	add_child(mission_overlay)
	tech_tree_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	tech_tree_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tech_tree_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(tech_tree_panel)


func _build_debug_layer() -> void:
	_debug_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_debug_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_debug_layer)
	world_debug_panel.position = Vector2(MARGIN, 34)
	_debug_layer.add_child(world_debug_panel)
	var side: VBoxContainer = VBoxContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.offset_top = 34
	side.offset_right = -MARGIN
	_debug_layer.add_child(side)
	var actions: HBoxContainer = HBoxContainer.new()
	for pair: Array in [[victory_button, "DEBUG_FORCE_VICTORY", victory_requested], [defeat_button, "DEBUG_FORCE_DEFEAT", defeat_requested]]:
		var button: Button = pair[0]
		var key: String = pair[1]
		var request: Signal = pair[2]
		button.text = key
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(request.emit)
		actions.add_child(button)
	side.add_child(actions)
	side.add_child(cell_info_panel)
	_debug_layer.hide()


func _box(container: BoxContainer) -> BoxContainer:
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return container


func _spacer() -> Control:
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer
