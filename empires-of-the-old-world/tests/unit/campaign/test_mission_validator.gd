extends GutTest
## F9 MissionValidator (CAMPAIGN.md §6): a sound mission passes; each kind of
## broken reference is reported; the hand-drawn map is checked with its legend.

const F = preload("res://tests/fixtures/mission_fixture.gd")

var _validator: MissionValidator


func before_all() -> void:
	_validator = MissionValidator.new(DefCatalog.from_defs([]))


func _sound() -> MissionDef:
	var def: MissionDef = F.mission()
	var guard: MissionPlacementDef = MissionPlacementDef.new()
	guard.def_id = &"unit.knight"
	guard.cell = Vector2i(4, 4)
	guard.tag = &"hero"
	def.placements = [guard]
	var hero: CharacterDef = CharacterDef.new()
	hero.id = &"hero"
	hero.name_key = "N"
	hero.role_key = "R"
	hero.bio_key = "B"
	hero.unit_tag = &"hero"
	def.characters = [hero]
	var line: DialogueLineDef = DialogueLineDef.new()
	line.speaker = &"hero"
	line.text_key = "L"
	var talk: DialogueDef = DialogueDef.new()
	talk.id = &"talk"
	talk.lines = [line]
	def.dialogues = [talk]
	var note: HistoryNoteDef = HistoryNoteDef.new()
	note.id = &"note"
	note.title_key = "T"
	note.date_key = "D"
	note.text_key = "X"
	note.source_key = "S"
	def.history = [note]
	def.objectives = [F.objective(&"reach", true, [F.cond(&"tag_in_area", &"hero", 0.0, 1, &"gate")], [F.cond(&"tag_destroyed", &"hero")]),
		F.objective(&"later", false, [F.cond(&"timer_expired", &"clock")], [], false)]
	def.triggers = [F.trigger(&"intro", [], [F.act(&"show_dialogue", &"talk"), F.act(&"history_event", &"note"),
		F.act(&"start_timer", &"clock", 60.0, 1, &"", &"", "TIMER"), F.act(&"reveal_objective", &"later"),
		F.act(&"spawn_units", &"unit.militia", 3.0, 2, &"gate", &"raiders")]),
		F.trigger(&"raid", [F.cond(&"tag_alive", &"raiders", 1.0)], [F.act(&"attack", &"", 0.0, 1, &"", &"raiders")])]
	return def


func test_a_sound_mission_has_no_issues() -> void:
	assert_eq(_validator.validate(_sound()), PackedStringArray())


func test_broken_references_are_reported() -> void:
	var def: MissionDef = _sound()
	def.start_area = &"nowhere"
	def.triggers[0].actions.append(F.act(&"show_dialogue", &"missing"))
	def.triggers[0].actions.append(F.act(&"spawn_units", &"unit.dragon", 1.0, 2, &"gate"))
	def.triggers[0].actions.append(F.act(&"give_resources", &"spice", 10.0))
	def.triggers[1].conditions.append(F.cond(&"tag_alive", &"ghosts"))
	def.triggers[1].conditions.append(F.cond(&"no_such_condition"))
	def.triggers[1].actions.append(F.act(&"teleport"))
	def.objectives[0].complete.append(F.cond(&"units_in_area", &"", 1.0, 1, &"swamp"))
	def.dialogues[0].lines[0].speaker = &"stranger"
	def.history[0].source_key = ""
	def.codex_unlocks = [&"codex.none"]
	var issues: String = "\n".join(_validator.validate(def))
	for expected: String in ["unknown start area", "unresolved dialogue", "unresolved unit", "unresolved resource",
			"unresolved tag (ghosts", "unknown condition no_such_condition", "unknown action teleport", "unresolved area",
			"unknown speaker stranger", "a fact needs a source", "unknown codex entry"]:
		assert_string_contains(issues, expected)


func test_objectives_must_be_decidable_and_revealed() -> void:
	var def: MissionDef = _sound()
	def.objectives[1].complete = []
	def.triggers[0].actions = def.triggers[0].actions.filter(func(action: ActionDef) -> bool: return action.kind != &"reveal_objective")
	var issues: String = "\n".join(_validator.validate(def))
	assert_string_contains(issues, "later: can never be completed")
	assert_string_contains(issues, "later: hidden and never revealed")
	def.objectives = [def.objectives[1]]
	assert_string_contains("\n".join(_validator.validate(def)), "no primary objective")


func test_the_map_is_read_with_its_legend() -> void:
	var def: MissionDef = _sound()
	def.map.rows[3] = def.map.rows[3].substr(0, 10) + "?" + def.map.rows[3].substr(11)
	assert_string_contains("\n".join(_validator.validate(def)), "unknown symbol '?'")
	def = _sound()
	def.map.rows[5] = def.map.rows[5].substr(1)
	assert_string_contains("\n".join(_validator.validate(def)), "row 5 has 31 cells")
	def = _sound()
	def.map.legend.objects[3] = &"obstacle.unobtainium"
	assert_string_contains("\n".join(_validator.validate(def)), "unknown object obstacle.unobtainium")


func test_untranslated_keys_are_reported_when_asked() -> void:
	var strict: MissionValidator = MissionValidator.new(DefCatalog.from_defs([]), func(key: String) -> bool: return key != "L")
	assert_string_contains("\n".join(strict.validate(_sound())), "untranslated key L")


func test_the_map_builder_places_terrain_and_objects() -> void:
	var builder: MissionMapBuilder = MissionMapBuilder.new()
	var world_map: WorldMap = builder.build(F.map_def(), DefCatalog.load_directory(WorldMap.TERRAIN_DIR), WorldMap.load_object_defs())
	assert_not_null(world_map)
	assert_eq(builder.problems, PackedStringArray())
	assert_eq(world_map.get_size(), F.SIZE)
	assert_eq(world_map.get_obstacle_at(Vector2i(0, 1)).def.id, &"obstacle.tree")
	assert_eq(world_map.get_obstacle_at(Vector2i(29, 29)).def.id, &"obstacle.gold_mine")
