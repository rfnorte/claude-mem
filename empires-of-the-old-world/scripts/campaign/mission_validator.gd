class_name MissionValidator
extends RefCounted
## Data checks of campaigns and missions (CAMPAIGN.md §6): every reference
## resolves (areas, tags, objectives, dialogues, characters, notes, timers,
## variables, triggers, defs, civilizations, Codex), the map reads with its
## legend, every primary objective can be decided, kinds belong to the
## catalogues and, when `has_text` is given, every text key is translated.
## Returns human-readable issues (empty = valid).

const AI_LEVELS: Array[StringName] = [&"none", &"follow", &"easy", &"normal", &"hard"]

var terrains: DefCatalog
var objects: DefCatalog
var units: DefCatalog
var techs: DefCatalog
var civs: DefCatalog
var codex: DefCatalog
## func(key: String) -> bool; empty Callable = text keys are not checked.
var has_text: Callable

var _issues: PackedStringArray = []
var _mission: MissionDef
var _tags: Array[StringName] = []
var _timers: Array[StringName] = []
var _variables: Array[StringName] = []


func _init(codex_catalog: DefCatalog, text_check: Callable = Callable()) -> void:
	terrains = DefCatalog.load_directory(WorldMap.TERRAIN_DIR)
	objects = WorldMap.load_object_defs()
	units = World.load_unit_defs()
	techs = World.load_tech_defs()
	civs = World.load_civ_defs()
	codex = codex_catalog
	has_text = text_check


func validate_campaign(campaign: CampaignDef) -> PackedStringArray:
	_issues = []
	var where: String = String(campaign.id)
	_require(not campaign.id.is_empty(), "campaign without id")
	_require(civs.has_id(campaign.civ), "%s: unknown civilization %s" % [where, campaign.civ])
	_require(campaign.map_labels.size() == campaign.map_label_positions.size(), "%s: map labels and positions differ" % where)
	_require(not campaign.chapters.is_empty(), "%s: no chapters" % where)
	_texts(where, [campaign.title_key, campaign.protagonist_key, campaign.date_key, campaign.intro_key])
	_texts(where, Array(campaign.map_labels))
	for chapter: ChapterDef in campaign.chapters:
		_texts("%s/%s" % [where, chapter.id], [chapter.title_key, chapter.date_key, chapter.summary_key])
	var issues: PackedStringArray = _issues
	for mission: MissionDef in campaign.get_missions():
		issues.append_array(validate(mission))
	return issues


func validate(mission: MissionDef) -> PackedStringArray:
	_issues = []
	_mission = mission
	_collect_names()
	var where: String = String(mission.id)
	_require(not mission.id.is_empty(), "mission without id")
	_texts(where, [mission.title_key, mission.place_key, mission.date_key, mission.briefing_key, mission.epilogue_key])
	_check_map()
	_check_players()
	_check_placements()
	_require(mission.get_area(mission.start_area) != null, "%s: unknown start area %s" % [where, mission.start_area])
	_check_unique(mission.areas.map(func(area: MissionAreaDef) -> StringName: return area.id), "area")
	for area: MissionAreaDef in mission.areas:
		_require(Rect2i(Vector2i.ZERO, _map_size()).encloses(area.rect), "%s: area %s outside the map" % [where, area.id])
	_check_people()
	_check_objectives()
	_check_triggers()
	for entry_id: StringName in mission.codex_unlocks:
		_require(codex.has_id(entry_id), "%s: unknown codex entry %s" % [where, entry_id])
	_require(mission.spawn_scale.size() == 3, "%s: spawn_scale needs easy, normal and hard" % where)
	return _issues


# --- Parts ------------------------------------------------------------------------------

func _collect_names() -> void:
	_tags = []
	_timers = []
	_variables = []
	for placement: MissionPlacementDef in _mission.placements:
		_add_name(_tags, placement.tag)
	for trigger: TriggerDef in _mission.triggers:
		for action: ActionDef in trigger.actions:
			if action.kind == &"spawn_units":
				_add_name(_tags, action.tag)
			elif action.kind == &"start_timer":
				_add_name(_timers, action.target)
			elif action.kind == &"set_variable" or action.kind == &"add_variable":
				_add_name(_variables, action.target)


func _check_map() -> void:
	var map_def: MissionMapDef = _mission.map
	if map_def == null or map_def.legend == null:
		_issues.append("%s: no map or legend" % _mission.id)
		return
	var legend: MapLegendDef = map_def.legend
	_require(legend.symbols.size() == legend.terrains.size() and legend.symbols.size() == legend.objects.size(),
		"%s: legend arrays differ in size" % legend.id)
	for index: int in mini(legend.terrains.size(), legend.objects.size()):
		_require(terrains.has_id(legend.terrains[index]), "%s: unknown terrain %s" % [legend.id, legend.terrains[index]])
		_require(legend.objects[index].is_empty() or objects.has_id(legend.objects[index]),
			"%s: unknown object %s" % [legend.id, legend.objects[index]])
	if legend.symbols.size() != legend.terrains.size() or legend.symbols.size() != legend.objects.size():
		return
	var builder: MissionMapBuilder = MissionMapBuilder.new()
	builder.build(map_def, terrains, objects)
	_issues.append_array(builder.problems)


func _check_players() -> void:
	_require(_mission.get_player(1) != null, "%s: no player 1" % _mission.id)
	_check_unique(_mission.players.map(func(player: MissionPlayerDef) -> int: return player.id), "player")
	for player: MissionPlayerDef in _mission.players:
		var where: String = "%s/player %d" % [_mission.id, player.id]
		_require(player.id >= 1, "%s: ids start at 1" % where)
		_require(civs.has_id(player.civ), "%s: unknown civilization %s" % [where, player.civ])
		_require(AI_LEVELS.has(player.ai), "%s: unknown AI %s" % [where, player.ai])
		_require(player.id != 1 or player.ai == MissionPlayerDef.AI_NONE, "%s: the human player has no AI" % where)
		_require(player.age >= PlayerState.FIRST_AGE and player.age <= PlayerState.LAST_AGE, "%s: invalid age" % where)
		_texts(where, [player.name_key])


func _check_placements() -> void:
	for placement: MissionPlacementDef in _mission.placements:
		var where: String = "%s/placement %s" % [_mission.id, placement.def_id]
		_require(units.has_id(placement.def_id) or objects.get_by_id(placement.def_id) is BuildingDef,
			"%s: not a unit or building" % where)
		_require(Rect2i(Vector2i.ZERO, _map_size()).has_point(placement.cell), "%s: cell outside the map" % where)
		_require(placement.owner == 0 or _mission.get_player(placement.owner) != null, "%s: unknown owner" % where)
		_require(placement.count >= 1, "%s: count below 1" % where)


func _check_people() -> void:
	_check_unique(_mission.characters.map(func(character: CharacterDef) -> StringName: return character.id), "character")
	for character: CharacterDef in _mission.characters:
		var where: String = "%s/%s" % [_mission.id, character.id]
		_texts(where, [character.name_key, character.role_key, character.bio_key])
		_require(character.unit_tag.is_empty() or _tags.has(character.unit_tag), "%s: unknown tag %s" % [where, character.unit_tag])
	_check_unique(_mission.dialogues.map(func(dialogue: DialogueDef) -> StringName: return dialogue.id), "dialogue")
	for dialogue: DialogueDef in _mission.dialogues:
		_require(not dialogue.lines.is_empty(), "%s/%s: no lines" % [_mission.id, dialogue.id])
		for line: DialogueLineDef in dialogue.lines:
			_require(line.speaker.is_empty() or _mission.get_character(line.speaker) != null,
				"%s/%s: unknown speaker %s" % [_mission.id, dialogue.id, line.speaker])
			_texts("%s/%s" % [_mission.id, dialogue.id], [line.text_key])
	_check_unique(_mission.history.map(func(note: HistoryNoteDef) -> StringName: return note.id), "history note")
	for note: HistoryNoteDef in _mission.history:
		var where: String = "%s/%s" % [_mission.id, note.id]
		_texts(where, [note.title_key, note.date_key, note.text_key])
		_require(note.status == HistoryNoteDef.Status.CREATIVE or not note.source_key.is_empty(), "%s: a fact needs a source" % where)
		if not note.source_key.is_empty():
			_texts(where, [note.source_key])


func _check_objectives() -> void:
	_check_unique(_mission.objectives.map(func(objective: ObjectiveDef) -> StringName: return objective.id), "objective")
	var decided_by_action: Array[StringName] = []
	var revealed: Array[StringName] = []
	for trigger: TriggerDef in _mission.triggers:
		for action: ActionDef in trigger.actions:
			if action.kind == &"complete_objective":
				decided_by_action.append(action.target)
			elif action.kind == &"reveal_objective":
				revealed.append(action.target)
	_require(_mission.objectives.any(func(objective: ObjectiveDef) -> bool: return objective.primary),
		"%s: no primary objective" % _mission.id)
	for objective: ObjectiveDef in _mission.objectives:
		var where: String = "%s/%s" % [_mission.id, objective.id]
		_texts(where, [objective.text_key])
		_require(not objective.complete.is_empty() or decided_by_action.has(objective.id), "%s: can never be completed" % where)
		_require(objective.visible or revealed.has(objective.id), "%s: hidden and never revealed" % where)
		for condition: ConditionDef in objective.complete:
			_check_condition(where, condition)
		for condition: ConditionDef in objective.fail:
			_check_condition(where, condition)


func _check_triggers() -> void:
	_check_unique(_mission.triggers.map(func(trigger: TriggerDef) -> StringName: return trigger.id), "trigger")
	for trigger: TriggerDef in _mission.triggers:
		var where: String = "%s/%s" % [_mission.id, trigger.id]
		_require(not trigger.actions.is_empty(), "%s: no actions" % where)
		_require(trigger.delay >= 0.0 and trigger.cooldown >= 0.0, "%s: negative delay" % where)
		for condition: ConditionDef in trigger.conditions:
			_check_condition(where, condition)
		for action: ActionDef in trigger.actions:
			_check_action(where, action)


func _check_condition(where: String, condition: ConditionDef) -> void:
	if not ConditionCatalog.is_known(condition.kind):
		_issues.append("%s: unknown condition %s" % [where, condition.kind])
		return
	_require(ConditionCatalog.COMPARISONS.has(condition.compare), "%s: unknown comparison %s" % [where, condition.compare])
	var fields: Array = ConditionCatalog.FIELDS[condition.kind]  # read as Array: empty entries crash a typed loop
	for field: String in fields:
		_check_reference("%s/%s" % [where, condition.kind], field, condition.target, condition.area, condition.player, "")


func _check_action(where: String, action: ActionDef) -> void:
	if not ActionCatalog.is_known(action.kind):
		_issues.append("%s: unknown action %s" % [where, action.kind])
		return
	var at: String = "%s/%s" % [where, action.kind]
	var fields: Array = ActionCatalog.FIELDS[action.kind]
	for field: String in fields:
		var referenced: StringName = action.tag if field == "tag" else action.target
		_check_reference(at, field, referenced, action.area, action.player, action.text_key)
	if action.kind == &"spawn_units":
		_require(action.value >= 1.0, "%s: spawns nothing" % at)


## Whether a reference of the kind `field` resolves.
func _check_reference(at: String, field: String, target: StringName, area: StringName, player: int, text_key: String) -> void:
	var ok: bool = true
	match field:
		"area": ok = _mission.get_area(area) != null
		"tag": ok = _tags.has(target)
		"timer": ok = _timers.has(target)
		"variable": ok = _variables.has(target)
		"objective": ok = _mission.get_objective(target) != null
		"dialogue": ok = _mission.get_dialogue(target) != null
		"note": ok = _mission.get_note(target) != null
		"trigger": ok = _mission.triggers.any(func(trigger: TriggerDef) -> bool: return trigger.id == target)
		"codex": ok = codex.has_id(target)
		"resource": ok = ResourceStock.is_type(target)
		"tech": ok = techs.has_id(target)
		"unit": ok = units.has_id(target)
		"def": ok = units.has_id(target) or objects.has_id(target) or _is_line(target)
		"player": ok = _mission.get_player(player) != null
		"text":
			ok = not text_key.is_empty()
			_texts(at, [text_key])
	_require(ok, "%s: unresolved %s (%s%s)" % [at, field, target, area])


func _is_line(line_id: StringName) -> bool:
	for index: int in units.size():
		var def: UnitDef = units.get_at(index) as UnitDef
		if def.line_id() == line_id:
			return true
	return false


# --- Helpers ----------------------------------------------------------------------------

func _map_size() -> Vector2i:
	return _mission.map.get_size() if _mission.map != null else Vector2i.ZERO


func _texts(where: String, keys: Array) -> void:
	for raw: Variant in keys:
		var key: String = str(raw)
		if key.is_empty():
			_issues.append("%s: missing text key" % where)
		elif has_text.is_valid() and not has_text.call(key):
			_issues.append("%s: untranslated key %s" % [where, key])


func _check_unique(ids: Array, what: String) -> void:
	var seen: Array = []
	for id: Variant in ids:
		_require(not seen.has(id) and str(id) != "", "%s: duplicate or empty %s id %s" % [_mission.id, what, id])
		seen.append(id)


func _require(condition: bool, issue: String) -> void:
	if not condition:
		_issues.append(issue)


static func _add_name(names: Array[StringName], value: StringName) -> void:
	if not value.is_empty() and not names.has(value):
		names.append(value)
