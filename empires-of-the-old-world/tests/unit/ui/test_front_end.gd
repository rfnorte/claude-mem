extends GutTest
## F8 front-end screens: the battle set-up (civilization cards, details sheet,
## map fields and their signals) and the end-of-match report (MatchStats table).


func _setup() -> BattleSetup:
	var setup: BattleSetup = BattleSetup.new()
	add_child_autofree(setup)
	setup.set_map(MapRequest.Template.CONTINENTAL, 128, 42)
	setup.set_civilizations(&"civ.byzantine", &"civ.viking")
	setup.set_ai(&"normal")
	return setup


func test_setup_shows_the_request() -> void:
	var setup: BattleSetup = _setup()
	assert_eq(setup.get_player_civ(), &"civ.byzantine")
	assert_true(setup.card_for(&"civ.byzantine").button_pressed)
	assert_eq(setup.seed_edit.text, "42")
	var size: int = setup.size_option.get_selected_metadata()
	assert_eq(size, 128)
	setup.set_map(MapRequest.Template.CONTINENTAL, 128, -1)
	assert_eq(setup.seed_edit.text, "", "a negative seed means random")
	setup.set_civilizations(&"civ.unknown", &"")
	assert_eq(setup.get_player_civ(), &"civ.byzantine", "unknown civilization: the first card")


func test_setup_offers_the_map_types_with_their_note() -> void:
	var setup: BattleSetup = _setup()
	assert_eq(setup.template_option.item_count, BattleSetup.MENU_TEMPLATES.size(), "5 GDD map types + 2 technical")
	assert_eq(setup.template_option.get_item_text(0), "MAP_DANUBE_PLAINS", "GDD map types first")
	watch_signals(setup)
	setup.template_option.select(1)
	setup.template_option.item_selected.emit(1)
	assert_signal_emitted_with_parameters(setup, "map_changed", [MapRequest.Template.FJORDS, 128, 42])
	assert_string_contains(setup.map_note.text, tr("MAP_FJORDS_DESC"))
	assert_string_contains(setup.map_note.text, tr("CIV_VIKING"), "the favoured civilization is named")


func test_setup_cards_emit_the_civilizations() -> void:
	var setup: BattleSetup = _setup()
	watch_signals(setup)
	setup.card_for(&"civ.mongol").pressed.emit()
	assert_signal_emitted_with_parameters(setup, "civilizations_changed", [&"civ.mongol", &"civ.viking"])
	assert_eq(setup.get_player_civ(), &"civ.mongol")


func test_setup_map_fields_emit_the_map() -> void:
	var setup: BattleSetup = _setup()
	watch_signals(setup)
	setup.seed_edit.text = "12a3"
	setup.seed_edit.text_changed.emit("12a3")
	assert_eq(setup.seed_edit.text, "123", "digits only")
	assert_signal_emitted_with_parameters(setup, "map_changed", [MapRequest.Template.CONTINENTAL, 128, 123])
	setup.size_option.select(2)
	setup.size_option.item_selected.emit(2)
	assert_signal_emitted_with_parameters(setup, "map_changed", [MapRequest.Template.CONTINENTAL, 160, 123])
	setup.seed_edit.text = ""
	setup.seed_edit.text_changed.emit("")
	assert_signal_emitted_with_parameters(setup, "map_changed", [MapRequest.Template.CONTINENTAL, 160, -1])


func test_details_list_bonuses_unique_and_gaps() -> void:
	var details: CivDetails = CivDetails.new()
	add_child_autofree(details)
	var civ: CivilizationDef = World.load_civ_defs().get_by_id(&"civ.byzantine") as CivilizationDef
	details.show_civ(civ)
	var expected: int = civ.bonus_keys.size() + civ.unique_units.size() + civ.unique_buildings.size()
	expected += civ.unique_techs.size() + civ.disabled_units.size() + civ.disabled_buildings.size() + civ.disabled_techs.size()
	assert_eq(details.item_count(), expected)


func test_game_over_report_reads_match_stats() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var stats: MatchStats = sim.world.match_stats
	stats.add(CombatFixture.PLAYER, "gathered_wood", 120)
	stats.add(CombatFixture.PLAYER, "gathered_gold", 30)
	stats.add(CombatFixture.ENEMY, "units_killed", 4)
	stats.record({"type": &"age_reached", "player": CombatFixture.ENEMY, "age": 2, "tick": SimClock.TICK_RATE * 75})
	var screen: GameOverScreen = GameOverScreen.new()
	add_child_autofree(screen)
	screen.show_outcome(MatchOutcome.Value.VICTORY)
	assert_false(screen.is_report_visible(), "the outcome alone has no report")
	screen.show_report(sim.world, CombatFixture.PLAYER)
	assert_true(screen.is_report_visible())
	assert_eq(screen.cell_text(1, 1), "150", "player's gathered resources")
	assert_eq(screen.cell_text(1, 2), "0")
	var killed_row: int = 1 + GameOverScreen.ROWS.find(["STATS_UNITS_KILLED", &"sword", "units_killed"])
	assert_eq(screen.cell_text(killed_row, 2), "4", "opponent's kills")
	var age_row: int = 1 + GameOverScreen.ROWS.size()
	assert_eq(screen.cell_text(age_row, 1), "—", "the player never advanced")
	assert_eq(screen.cell_text(age_row, 2), "01:15")
