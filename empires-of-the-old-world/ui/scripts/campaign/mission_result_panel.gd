class_name MissionResultPanel
extends VBoxContainer
## Result of a campaign mission on the end screen (F9, CAMPAIGN.md §4–5): the
## mission and why it ended, difficulty and time, every revealed objective with
## its state, secondary objectives done, the Codex entries unlocked and the
## epilogue after a victory. Fed with MissionResult.to_dict() and the mission def.

var _title: Label = Label.new()
var _facts: Label = Label.new()
var _objectives: VBoxContainer = VBoxContainer.new()
var _epilogue: Label = Label.new()
var _codex: Label = Label.new()


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	add_child(HSeparator.new())
	_title.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_title)
	_facts.theme_type_variation = UIThemeBuilder.DIM_LABEL
	_facts.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_facts)
	add_child(_objectives)
	for label: Label in [_codex, _epilogue]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(520, 0)
		add_child(label)
	_codex.add_theme_color_override(&"font_color", UISkin.INK_GOLD)


func show_result(result: Dictionary, mission: MissionDef) -> void:
	var victory: bool = result.get("victory", false)
	var difficulty: int = result.get("difficulty", 1)
	var seconds: int = result.get("seconds", 0)
	_title.text = "%s — %s" % [tr(mission.title_key), tr(str(result.get("reason", "")))]
	var rows: Array = result.get("objectives", [])
	var secondary_total: int = 0
	var secondary_done: int = 0
	for child: Node in _objectives.get_children():
		child.queue_free()
	for raw: Variant in rows:
		var row: Dictionary = raw
		var primary: bool = row["primary"]
		var state: int = row["state"]
		if not primary:
			secondary_total += 1
			secondary_done += 1 if state == ObjectivesPanel.COMPLETED else 0
		if state != ObjectivesPanel.HIDDEN:
			_objectives.add_child(_objective(row, state, primary))
	_facts.text = "%s · %s · %s" % [tr(BriefingPanel.DIFFICULTY_KEYS[clampi(difficulty, 0, 2)]),
		tr("STATS_DURATION") % UIFormat.clock(seconds), tr("MISSION_SECONDARY_DONE") % [secondary_done, secondary_total]]
	var entries: Array = result.get("codex", [])
	_codex.text = tr("MISSION_CODEX_NEW") % entries.size() if not entries.is_empty() else ""
	_codex.visible = not entries.is_empty()
	_epilogue.text = tr(mission.epilogue_key) if victory else ""
	_epilogue.visible = victory and not mission.epilogue_key.is_empty()


func get_title_text() -> String:
	return _title.text


## The epilogue key shown (only after a victory), or "".
func get_epilogue_text() -> String:
	return _epilogue.text if _epilogue.visible else ""


func _objective(row: Dictionary, state: int, primary: bool) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	var icon: PixelPicture = PixelPicture.new()
	icon.texture = UIAtlas.icon(ObjectivesPanel.STATE_ICONS[state])
	line.add_child(icon)
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var text: String = tr(str(row["text_key"]))
	label.text = text if primary else "%s %s" % [tr("MISSION_SECONDARY"), text]
	label.add_theme_color_override(&"font_color", ObjectivesPanel.STATE_COLOURS[state])
	line.add_child(label)
	return line
