extends GutTest
## F9 campaign widgets: the enum mirrors of the UI, the campaign screen (list,
## map, locked missions, Codex), the dialogue box queue, the objectives panel,
## the history card badge, the mission result and the generated portraits and
## campaign maps.

var _catalog: CampaignCatalog


func before_all() -> void:
	_catalog = CampaignCatalog.load_all()


func test_ui_state_constants_mirror_the_campaign_enums() -> void:
	assert_eq(ObjectivesPanel.HIDDEN, MissionState.Objective.HIDDEN)
	assert_eq(ObjectivesPanel.ACTIVE, MissionState.Objective.ACTIVE)
	assert_eq(ObjectivesPanel.COMPLETED, MissionState.Objective.COMPLETED)
	assert_eq(ObjectivesPanel.FAILED, MissionState.Objective.FAILED)
	assert_eq(CampaignMapView.LOCKED, CampaignProgress.Status.LOCKED)
	assert_eq(CampaignMapView.AVAILABLE, CampaignProgress.Status.AVAILABLE)
	assert_eq(CampaignMapView.COMPLETED, CampaignProgress.Status.COMPLETED)
	assert_eq(BriefingPanel.DIFFICULTY_KEYS.size(), MissionRunner.DIFFICULTIES.size())


func test_campaign_screen_locks_missions_and_marks_unplayable_chapters() -> void:
	var screen: CampaignScreen = _screen({})
	screen.open_campaign(&"campaign.viking")
	assert_eq(screen.get_page(), CampaignScreen.Page.CAMPAIGN)
	assert_eq(screen.mission_buttons.size(), 1)
	assert_true(screen.mission_buttons[0].disabled, "not in the statuses: locked")
	screen.map_view.select(1)
	assert_eq(screen.mission_buttons.size(), 1, "chapter II is playable")
	assert_true(screen.mission_buttons[0].disabled, "until chapter I is won")
	screen.map_view.select(2)
	assert_eq(screen.mission_buttons.size(), 0, "chapter III is in preparation")
	assert_eq(CampaignMapView.chapter_status(_catalog.get_campaign(&"campaign.viking").chapters[2], {}), -1)
	screen.set_campaigns(_catalog.campaigns, {&"mission.viking.1": CampaignMapView.AVAILABLE}, [], 8)
	screen.map_view.select(0)
	assert_false(screen.mission_buttons[0].disabled)


func test_campaign_screen_codex_lists_the_unlocked_entries() -> void:
	var entries: Array[CodexEntryDef] = [_catalog.codex.get_by_id(&"codex.mongol.subutai") as CodexEntryDef]
	var screen: CampaignScreen = _screen({}, entries)
	screen.codex_button.pressed.emit()
	assert_eq(screen.get_page(), CampaignScreen.Page.CODEX)
	watch_signals(screen)
	screen.back_button.pressed.emit()
	assert_signal_emitted(screen, "back_requested")


func test_dialogue_box_plays_lines_in_order_and_queues_dialogues() -> void:
	var box: DialogueBox = DialogueBox.new()
	add_child_autofree(box)
	box.set_mission(_catalog.get_mission(&"mission.byzantine.1"))
	watch_signals(box)
	box.play(&"intro", true)
	box.play(&"wave1", false)
	assert_true(box.is_open())
	assert_eq(box.get_speaker_text(), "DIALOGUE_NARRATOR")
	assert_eq(box.get_line_text(), "M_BYZ1_D_INTRO_1")
	box.advance()
	assert_eq(box.get_speaker_text(), "CHAR_BASIL_NAME")
	box.skip()
	assert_signal_emitted_with_parameters(box, "closed", [&"intro", true])
	assert_eq(box.get_line_text(), "M_BYZ1_D_WAVE1", "the queued dialogue follows")
	box.advance()
	assert_false(box.is_open())
	assert_signal_emit_count(box, "closed", 2)
	box.play(&"unknown", true)
	assert_signal_emitted_with_parameters(box, "closed", [&"unknown", true])
	assert_false(box.is_open())


func test_objectives_panel_lists_primary_first_and_hides_hidden() -> void:
	var panel: ObjectivesPanel = ObjectivesPanel.new()
	add_child_autofree(panel)
	var rows: Array[Dictionary] = [
		{"text_key": "M_BYZ1_OBJ_ARCHERY", "primary": false, "state": ObjectivesPanel.COMPLETED},
		{"text_key": "M_BYZ1_OBJ_HOLD", "primary": true, "state": ObjectivesPanel.ACTIVE},
		{"text_key": "M_BYZ1_OBJ_BREAK", "primary": true, "state": ObjectivesPanel.HIDDEN},
	]
	panel.set_objectives(rows)
	assert_eq(panel.get_texts(), PackedStringArray([tr("M_BYZ1_OBJ_HOLD"), "%s %s" % [tr("MISSION_SECONDARY"), tr("M_BYZ1_OBJ_ARCHERY")]]))
	panel.set_timer("M_BYZ1_TIMER", 125)
	assert_eq(panel.get_timer_text(), "%s %s" % [tr("M_BYZ1_TIMER"), UIFormat.clock(125)])
	panel.set_timer("", 0)
	assert_eq(panel.get_timer_text(), "")
	panel.toggle_folded()
	assert_eq(panel.fold_button.text, "+")


func test_history_card_badge_names_the_status() -> void:
	var card: HistoryCard = HistoryCard.new()
	add_child_autofree(card)
	for status: HistoryNoteDef.Status in [HistoryNoteDef.Status.FACT, HistoryNoteDef.Status.LEGEND, HistoryNoteDef.Status.CREATIVE]:
		card.show_entry(status, "NOTE_VIK1_POEM_TITLE", "", "NOTE_VIK1_POEM_TEXT", "NOTE_VIK1_POEM_SOURCE")
		assert_eq(card.get_badge_text(), HistoryNoteDef.status_key(status))
	watch_signals(card)
	card.close_button.pressed.emit()
	assert_signal_emitted(card, "closed")
	assert_false(card.visible)


func test_mission_result_shows_reason_objectives_and_epilogue_only_on_victory() -> void:
	var panel: MissionResultPanel = MissionResultPanel.new()
	add_child_autofree(panel)
	var mission: MissionDef = _catalog.get_mission(&"mission.mongol.1")
	var result: Dictionary = {"victory": true, "difficulty": 2, "seconds": 300, "reason": "MISSION_REASON_OBJECTIVES",
		"codex": ["codex.mongol.subutai"], "objectives": [
			{"text_key": "M_MON1_OBJ_CAMPS", "primary": true, "state": ObjectivesPanel.COMPLETED},
			{"text_key": "M_MON1_OBJ_SWIFT", "primary": false, "state": ObjectivesPanel.FAILED}]}
	panel.show_result(result, mission)
	assert_eq(panel.get_title_text(), "%s — %s" % [tr("M_MON1_TITLE"), tr("MISSION_REASON_OBJECTIVES")])
	assert_eq(panel.get_epilogue_text(), tr("M_MON1_EPILOGUE"))
	result["victory"] = false
	panel.show_result(result, mission)
	assert_eq(panel.get_epilogue_text(), "", "no epilogue after a defeat")


func test_portraits_and_campaign_maps_are_deterministic_and_distinct() -> void:
	var mission: MissionDef = _catalog.get_mission(&"mission.chinese.1")
	var yue_fei: Image = CharacterPortraitArt.build(mission.get_character(&"yuefei"))
	assert_eq(yue_fei.get_size(), Vector2i(CharacterPortraitArt.SIZE, CharacterPortraitArt.SIZE))
	assert_eq(yue_fei.get_data(), CharacterPortraitArt.build(mission.get_character(&"yuefei")).get_data())
	assert_ne(yue_fei.get_data(), CharacterPortraitArt.build(mission.get_character(&"zongze")).get_data())
	var campaign: CampaignDef = _catalog.get_campaign(&"campaign.chinese")
	var map: Image = CampaignMapArt.build(campaign.map_seed, campaign.map_land)
	assert_eq(map.get_size(), CampaignMapArt.SIZE)
	assert_eq(map.get_data(), CampaignMapArt.build(campaign.map_seed, campaign.map_land).get_data())


func _screen(statuses: Dictionary[StringName, int], codex: Array[CodexEntryDef] = []) -> CampaignScreen:
	var screen: CampaignScreen = CampaignScreen.new()
	add_child_autofree(screen)
	screen.set_campaigns(_catalog.campaigns, statuses, codex, _catalog.codex.size())
	return screen
