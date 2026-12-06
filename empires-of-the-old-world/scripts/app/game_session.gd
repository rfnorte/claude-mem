class_name GameSession
extends Node2D
## Root node of a running match.
##
## F0.1: placeholder with no gameplay — it only counts game time (which stops
## while the tree is paused) and offers test buttons to end the match.
## From F0.3 onwards it will own the World and the simulation clock.

signal outcome_requested(outcome: MatchOutcome.Value)

var elapsed_seconds: float = 0.0

@onready var _hud: PlaceholderMatchHud = %PlaceholderMatchHud


func _ready() -> void:
	_hud.victory_requested.connect(outcome_requested.emit.bind(MatchOutcome.Value.VICTORY))
	_hud.defeat_requested.connect(outcome_requested.emit.bind(MatchOutcome.Value.DEFEAT))


func _process(delta: float) -> void:
	elapsed_seconds += delta
	_hud.set_elapsed_seconds(elapsed_seconds)


func get_hud() -> PlaceholderMatchHud:
	return _hud
