class_name MissionOverlay
extends Control
## What a campaign mission adds to the match HUD (F9, CAMPAIGN.md §4): the
## objectives with the mission timer (top right), the dialogue box (above the
## bottom panels) and the historical event card (top centre). Fed by the session
## (MissionEvents) with plain values and the mission's defs; hidden in free battles.

signal dialogue_closed(dialogue_id: StringName, pause: bool)

var objectives: ObjectivesPanel = ObjectivesPanel.new()
var dialogue: DialogueBox = DialogueBox.new()
var history: HistoryCard = HistoryCard.new()

var _mission: MissionDef = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	objectives.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	objectives.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	objectives.offset_top = 34
	objectives.offset_right = -6
	add_child(objectives)
	dialogue.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialogue.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dialogue.offset_bottom = -150
	dialogue.closed.connect(dialogue_closed.emit)
	add_child(dialogue)
	# Top centre, under the resource bar: the intro dialogue and the first
	# historical card often arrive together and must not cover each other.
	history.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	history.grow_horizontal = Control.GROW_DIRECTION_BOTH
	history.grow_vertical = Control.GROW_DIRECTION_END
	history.offset_top = 44
	history.hide()
	add_child(history)
	hide()


func set_mission(mission: MissionDef) -> void:
	_mission = mission
	dialogue.set_mission(mission)
	history.hide()
	visible = mission != null


func get_mission() -> MissionDef:
	return _mission


func set_objectives(rows: Array[Dictionary]) -> void:
	objectives.set_objectives(rows)


func set_timer(label_key: String, seconds: int) -> void:
	objectives.set_timer(label_key, seconds)


func play_dialogue(dialogue_id: StringName, pause: bool) -> void:
	dialogue.play(dialogue_id, pause)


## Shows the card of the history note `note_id` (ignored when unknown).
func show_history(note_id: StringName) -> void:
	var note: HistoryNoteDef = _mission.get_note(note_id) if _mission != null else null
	if note == null:
		return
	history.show_note(note)
	history.show()
	UIAnim.pop(history)
