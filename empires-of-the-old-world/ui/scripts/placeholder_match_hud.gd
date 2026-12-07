class_name PlaceholderMatchHud
extends Control
## Temporary in-match HUD (F0.1, extended in F1). Shows game time, test buttons
## to force the end of the match until real victory conditions exist (F9), and
## the world debug panels (map generation, overlays, cell inspection, test
## villagers) and the unit selection panel (F1★b).

signal victory_requested
signal defeat_requested

@onready var victory_button: Button = %VictoryButton
@onready var defeat_button: Button = %DefeatButton
@onready var world_debug_panel: WorldDebugPanel = %WorldDebugPanel
@onready var cell_info_panel: CellInfoPanel = %CellInfoPanel
@onready var selection_panel: SelectionPanel = %SelectionPanel
@onready var _elapsed_label: Label = %ElapsedLabel


func _ready() -> void:
	victory_button.pressed.connect(victory_requested.emit)
	defeat_button.pressed.connect(defeat_requested.emit)
	set_elapsed_seconds(0.0)


func set_elapsed_seconds(seconds: float) -> void:
	var total: int = int(seconds)
	_elapsed_label.text = tr("MATCH_ELAPSED") % ("%02d:%02d" % [total / 60, total % 60])
