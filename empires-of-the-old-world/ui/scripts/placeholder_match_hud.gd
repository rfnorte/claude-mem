class_name PlaceholderMatchHud
extends Control
## Temporary in-match HUD (F0.1, extended in F1). Shows game time, the
## player's resources and population (F4), test buttons to force the end of the
## match until real victory conditions exist (F9), the world debug panels (map
## generation, overlays, cell inspection, test villagers), the selection panel
## (F1★b), the command panel and short messages (refused orders, F4), and the
## technology tree panel opened from the resource bar (F6).

signal victory_requested
signal defeat_requested

const MESSAGE_SECONDS: float = 2.5

@onready var victory_button: Button = %VictoryButton
@onready var defeat_button: Button = %DefeatButton
@onready var world_debug_panel: WorldDebugPanel = %WorldDebugPanel
@onready var cell_info_panel: CellInfoPanel = %CellInfoPanel
@onready var selection_panel: SelectionPanel = %SelectionPanel
@onready var resource_bar: ResourceBar = %ResourceBar
@onready var command_panel: CommandPanel = %CommandPanel
@onready var tech_tree_panel: TechTreePanel = %TechTreePanel
@onready var age_row: HBoxContainer = %AgeRow
@onready var _elapsed_label: Label = %ElapsedLabel
@onready var _message_label: Label = %MessageLabel

var _message_tween: Tween = null


func _ready() -> void:
	victory_button.pressed.connect(victory_requested.emit)
	defeat_button.pressed.connect(defeat_requested.emit)
	resource_bar.move_age_row_to(age_row)
	resource_bar.tech_tree_requested.connect(tech_tree_panel.toggle)
	set_elapsed_seconds(0.0)


## Shows `text` for MESSAGE_SECONDS, then fades it out.
func show_message(text: String) -> void:
	_message_label.text = text
	_message_label.modulate.a = 1.0
	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.5)


func get_message() -> String:
	return _message_label.text if _message_label.modulate.a > 0.0 else ""


func set_elapsed_seconds(seconds: float) -> void:
	var total: int = int(seconds)
	_elapsed_label.text = tr("MATCH_ELAPSED") % ("%02d:%02d" % [total / 60, total % 60])
