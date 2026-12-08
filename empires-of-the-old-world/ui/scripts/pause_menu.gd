class_name PauseMenu
extends Control
## Pause overlay shown while the match is paused (F10: save and load the match).

signal resume_requested
signal save_requested
signal load_requested
signal options_requested
signal main_menu_requested
signal surrender_requested

@onready var resume_button: Button = %ResumeButton
@onready var save_button: Button = %SaveButton
@onready var load_button: Button = %LoadButton
@onready var options_button: Button = %OptionsButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var surrender_button: Button = %SurrenderButton


func _ready() -> void:
	resume_button.pressed.connect(resume_requested.emit)
	save_button.pressed.connect(save_requested.emit)
	load_button.pressed.connect(load_requested.emit)
	options_button.pressed.connect(options_requested.emit)
	main_menu_button.pressed.connect(main_menu_requested.emit)
	surrender_button.pressed.connect(surrender_requested.emit)


func focus_default_button() -> void:
	resume_button.grab_focus()
