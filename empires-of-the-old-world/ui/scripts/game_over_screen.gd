class_name GameOverScreen
extends Control
## End of the match (GDD §13): the outcome under a ribbon, the duration and the
## sides, a table of statistics per player (MatchStats: resources gathered,
## units and buildings, technologies, ages reached) with the population chart,
## then New match / Main menu. show_outcome() alone is enough (no report).
## F9: after a campaign mission, its result (MissionResultPanel) and Retry /
## Next mission instead of New match.

signal restart_requested
signal main_menu_requested
signal next_mission_requested

## Statistics rows: [translation key, icon, MatchStats counter ("" = special)].
const ROWS: Array[Array] = [
	["STATS_GATHERED", &"eco", ""], ["STATS_UNITS_TRAINED", &"population", "units_trained"],
	["STATS_UNITS_KILLED", &"sword", "units_killed"], ["STATS_UNITS_LOST", &"skull", "units_lost"],
	["STATS_BUILDINGS_BUILT", &"build", "buildings_built"], ["STATS_BUILDINGS_RAZED", &"flame", "buildings_razed"],
	["STATS_BUILDINGS_LOST", &"ram", "buildings_lost"], ["STATS_TECHS", &"book", "techs_researched"],
]
const WIN_COLOUR: Color = UISkin.INK_GOLD
const LOSS_COLOUR: Color = UISkin.INK_RED

var restart_button: Button = Button.new()
var main_menu_button: Button = Button.new()
var next_mission_button: Button = Button.new()
var mission_result: MissionResultPanel = MissionResultPanel.new()

var _outcome: MatchOutcome.Value = MatchOutcome.Value.NONE
var _title_label: Label = Label.new()
var _subtitle: Label = Label.new()
var _table: GridContainer = GridContainer.new()
var _chart: TimelineChart = TimelineChart.new()
var _report: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	centre.add_child(panel)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 8)
	panel.add_child(page)
	_title_label.theme_type_variation = UIThemeBuilder.HERO_LABEL
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_title_label)
	_subtitle.theme_type_variation = UIThemeBuilder.DIM_LABEL
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	page.add_child(_subtitle)
	_build_report()
	page.add_child(mission_result)
	page.add_child(_report)
	page.add_child(_buttons())


func _build_report() -> void:
	_report.add_theme_constant_override(&"separation", 6)
	_report.add_child(HSeparator.new())
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 12)
	_table.add_theme_constant_override(&"h_separation", 14)
	_table.add_theme_constant_override(&"v_separation", 2)
	_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_table)
	var chart_box: VBoxContainer = VBoxContainer.new()
	var chart_title: Label = Label.new()
	chart_title.theme_type_variation = UIThemeBuilder.GOLD_LABEL
	chart_title.text = "STATS_POPULATION_CHART"
	chart_box.add_child(chart_title)
	var frame: PanelContainer = PanelContainer.new()
	frame.theme_type_variation = UIThemeBuilder.INSET_PANEL
	_chart.custom_minimum_size = Vector2(180, 110)
	frame.add_child(_chart)
	chart_box.add_child(frame)
	body.add_child(chart_box)
	_report.add_child(body)


func _buttons() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	for pair: Array in [[restart_button, "GAMEOVER_RESTART", restart_requested],
			[next_mission_button, "GAMEOVER_NEXT_MISSION", next_mission_requested],
			[main_menu_button, "GAMEOVER_MAIN_MENU", main_menu_requested]]:
		var button: Button = pair[0]
		var key: String = pair[1]
		var requested: Signal = pair[2]
		button.text = key
		button.custom_minimum_size = Vector2(170, 26)
		button.pressed.connect(requested.emit)
		row.add_child(button)
	return row


func show_outcome(outcome: MatchOutcome.Value) -> void:
	_outcome = outcome
	_title_label.text = MatchOutcome.to_translation_key(outcome)
	_title_label.add_theme_color_override(&"font_color", WIN_COLOUR if MatchOutcome.is_win(outcome) else LOSS_COLOUR)
	_report.visible = false
	mission_result.visible = false
	next_mission_button.visible = false
	restart_button.text = "GAMEOVER_RESTART"
	_subtitle.text = ""
	UIAnim.pop(_title_label, 0.3)


## The statistics of `world` from `player`'s side (its opponents follow in id order).
func show_report(world: World, player: int) -> void:
	var sides: Array[int] = [player]
	for player_id: int in world.players:
		if player_id != player:
			sides.append(player_id)
	var seconds: int = UIFormat.ticks_to_seconds(world.tick_count)
	var names: PackedStringArray = []
	for side: int in sides:
		names.append(TechTexts.civ_name(world, world.get_player(side).civ))
	_subtitle.text = "%s · %s" % [tr("STATS_DURATION") % UIFormat.clock(seconds), tr("STATS_VERSUS").join(names)]
	_fill_table(world, sides)
	_chart.clear()
	for side: int in sides:
		var values: PackedFloat32Array = []
		for sample: Variant in world.match_stats.timeline.get(side, []):
			var pair: Array = sample
			var population: float = pair[0]
			values.append(population)
		_chart.set_series(side, values, TeamColours.colour_of(side))
	_report.visible = true


## The result of a campaign mission (MissionResult.to_dict()); `next_open`: a next mission can be played.
## The sides are named as the mission names them (a stand-in civilization must not show).
func show_mission_result(result: Dictionary, mission: MissionDef, next_open: bool) -> void:
	var names: PackedStringArray = []
	for side: MissionPlayerDef in mission.players:
		names.append(tr(side.name_key))
	_subtitle.text = tr("STATS_VERSUS").join(names)
	mission_result.show_result(result, mission)
	mission_result.visible = true
	restart_button.text = "GAMEOVER_RETRY"
	next_mission_button.visible = next_open


func _fill_table(world: World, sides: Array[int]) -> void:
	for child: Node in _table.get_children():
		_table.remove_child(child)
		child.queue_free()
	_table.columns = sides.size() + 1
	_table.add_child(Control.new())
	for side: int in sides:
		var header: Label = _cell(tr("STATS_YOU") if side == sides[0] else tr("STATS_OPPONENT"), TeamColours.colour_of(side))
		_table.add_child(header)
	var stats: MatchStats = world.match_stats
	for row: Array in ROWS:
		var key: String = row[0]
		var icon_id: StringName = row[1]
		var counter: String = row[2]
		_table.add_child(_row_label(key, icon_id))
		for side: int in sides:
			_table.add_child(_cell(str(stats.gathered(side) if counter.is_empty() else stats.value(side, counter))))
	for age: int in range(PlayerState.FIRST_AGE + 1, PlayerState.LAST_AGE + 1):
		_table.add_child(_row_label(TechTexts.AGE_KEYS[age - 1], &"age"))
		for side: int in sides:
			var tick: int = stats.age_tick(side, age)
			_table.add_child(_cell("—" if tick < 0 else UIFormat.clock(UIFormat.ticks_to_seconds(tick))))


func _row_label(key: String, icon_id: StringName) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var picture: PixelPicture = PixelPicture.new()
	picture.texture = UIAtlas.icon(icon_id)
	row.add_child(picture)
	var label: Label = Label.new()
	label.text = key
	row.add_child(label)
	return row


func _cell(text: String, colour: Color = UISkin.INK_LIGHT) -> Label:
	var label: Label = Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override(&"font_color", colour)
	return label


## Text of the statistics table at (row, column); row 0 is the header and
## column 0 the row names (tests, captures). "" outside the table.
func cell_text(row: int, column: int) -> String:
	var index: int = row * _table.columns + column
	if column >= _table.columns or index >= _table.get_child_count():
		return ""
	var cell: Node = _table.get_child(index)
	if cell is HBoxContainer:
		cell = cell.get_child(cell.get_child_count() - 1)
	return (cell as Label).text if cell is Label else ""


func is_report_visible() -> bool:
	return _report.visible


func get_subtitle_text() -> String:
	return _subtitle.text


func get_outcome() -> MatchOutcome.Value:
	return _outcome


func focus_default_button() -> void:
	if next_mission_button.visible:
		next_mission_button.grab_focus()
	else:
		main_menu_button.grab_focus()
