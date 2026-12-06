class_name MainMenu
extends Control
## Temporary main menu (F0.1): New game, Continue, Options, Quit.
## Emits intent signals only; the application shell decides what happens.

signal new_game_requested
signal continue_requested
signal options_requested
signal quit_requested

@onready var new_game_button: Button = %NewGameButton
@onready var continue_button: Button = %ContinueButton
@onready var options_button: Button = %OptionsButton
@onready var quit_button: Button = %QuitButton
@onready var _version_label: Label = %VersionLabel


func _ready() -> void:
	new_game_button.pressed.connect(new_game_requested.emit)
	continue_button.pressed.connect(continue_requested.emit)
	options_button.pressed.connect(options_requested.emit)
	quit_button.pressed.connect(quit_requested.emit)
	_version_label.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	set_continue_available(false)


func set_continue_available(available: bool) -> void:
	continue_button.disabled = not available
	continue_button.tooltip_text = "" if available else "MENU_CONTINUE_UNAVAILABLE"


func focus_default_button() -> void:
	if not continue_button.disabled:
		continue_button.grab_focus()
	else:
		new_game_button.grab_focus()
