class_name GameOverScreen
extends Control
## End-of-match screen (victory, defeat or surrender).

signal restart_requested
signal main_menu_requested

@onready var restart_button: Button = %RestartButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var _title_label: Label = %TitleLabel

var _outcome: MatchOutcome.Value = MatchOutcome.Value.NONE


func _ready() -> void:
	restart_button.pressed.connect(restart_requested.emit)
	main_menu_button.pressed.connect(main_menu_requested.emit)


func show_outcome(outcome: MatchOutcome.Value) -> void:
	_outcome = outcome
	_title_label.text = MatchOutcome.to_translation_key(outcome)
	var colour: Color = Color(0.85, 0.72, 0.35) if MatchOutcome.is_win(outcome) else Color(0.78, 0.3, 0.27)
	_title_label.add_theme_color_override(&"font_color", colour)


func get_outcome() -> MatchOutcome.Value:
	return _outcome


func focus_default_button() -> void:
	main_menu_button.grab_focus()
