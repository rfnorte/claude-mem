extends GutTest
## F8 match HUD widgets: the command grid (slots, hotkeys, queue progress, age
## numbers), slot tooltips, the minimap (projection, click to jump, pings), the
## notification feed, the selection panel and the HUD events (alerts, pings).


func _producer() -> Array:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32), PlayerState.FIRST_AGE)
	var centre: Building = CombatFixture.building(sim, CombatFixture.TOWN_CENTER, CombatFixture.PLAYER, Vector2i(10, 10))
	EconomyFixture.villagers(sim, [Vector2i(16, 16)] as Array[Vector2i], CombatFixture.PLAYER)
	var panel: CommandPanel = CommandPanel.new()
	add_child_autofree(panel)
	panel.set_world(sim.world, CombatFixture.PLAYER)
	return [sim, centre, panel]


func test_villager_orders_sit_in_fixed_slots_with_hotkeys() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var workers: PackedInt32Array = EconomyFixture.villagers(sim, [Vector2i(5, 5)] as Array[Vector2i], CombatFixture.PLAYER)
	var soldier: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, CombatFixture.PLAYER, Vector2i(8, 8))
	var panel: CommandPanel = CommandPanel.new()
	add_child_autofree(panel)
	panel.set_world(sim.world, CombatFixture.PLAYER)
	panel.show_selection(workers, 0)
	assert_eq(panel.get_slot(CommandPanel.SLOT_BUILD).title, tr("COMMAND_BUILD"))
	assert_eq(panel.get_slot(CommandPanel.SLOT_BUILD).hotkey, KEY_Q)
	assert_eq(panel.get_slot(CommandPanel.SLOT_RETREAT).hotkey, KEY_R, "same key as the R shortcut")
	watch_signals(panel)
	panel.get_slot(CommandPanel.SLOT_ATTACK).pressed.emit()
	assert_signal_emitted(panel, "attack_requested")
	panel.show_selection(PackedInt32Array([soldier.id]), 0)
	assert_eq(panel.get_button_texts(), PackedStringArray([tr("COMMAND_MOVE"), tr("COMMAND_RETREAT"), tr("COMMAND_ATTACK"),
		tr("COMMAND_STOP")]), "military orders only")
	assert_true(panel.get_slot(CommandPanel.SLOT_BUILD).disabled, "an empty slot")


func test_build_page_has_back_in_the_last_slot() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var workers: PackedInt32Array = EconomyFixture.villagers(sim, [Vector2i(5, 5)] as Array[Vector2i], CombatFixture.PLAYER)
	var panel: CommandPanel = CommandPanel.new()
	add_child_autofree(panel)
	panel.set_world(sim.world, CombatFixture.PLAYER)
	panel.show_selection(workers, 0)
	panel.toggle_build_list()
	assert_lte(CommandPanel.buildable_defs(sim.world, CombatFixture.PLAYER).size(), CommandPanel.LAST_SLOT, "every building fits")
	assert_eq(panel.get_slot(CommandPanel.LAST_SLOT).title, tr("COMMAND_BACK"))
	assert_not_null(panel.get_slot(0).get_picture(), "buildings show their portrait")
	panel.get_slot(CommandPanel.LAST_SLOT).pressed.emit()
	assert_eq(panel.get_slot(CommandPanel.SLOT_BUILD).title, tr("COMMAND_BUILD"), "back to the orders")


func test_queue_shows_progress_and_ages_their_number() -> void:
	var parts: Array = _producer()
	var sim: MatchSimulation = parts[0]
	var centre: Building = parts[1]
	var panel: CommandPanel = parts[2]
	panel.show_selection(PackedInt32Array(), centre.id)
	var advance: SlotButton = panel.get_research_button(&"age.expansion") as SlotButton
	assert_eq(advance.count, 2, "the Expansion advance shows age 2")
	sim.submit(TrainUnitCommand.new(CombatFixture.PLAYER, centre.id, &"unit.villager"))
	sim.step(40)
	panel.refresh()
	var queued: Array[Button] = panel.get_queue_buttons()
	assert_eq(queued.size(), 1)
	var head: SlotButton = queued[0] as SlotButton
	assert_gt(head.progress, 0.0, "the first item shows its progress")
	assert_lt(head.progress, 1.0)
	assert_string_contains(head.tooltip_text, tr("COMMAND_CANCEL_TRAIN"))


func test_slot_tooltip_lists_cost_description_and_reason() -> void:
	var slot: SlotButton = SlotButton.new()
	add_child_autofree(slot)
	slot.hotkey = KEY_W
	slot.describe("Casa", {&"wood": 30} as Dictionary[StringName, int], "Abriga 5", "Requer: Expansão")
	var lines: PackedStringArray = slot.tooltip_text.split("\n")
	assert_eq(lines.size(), 4)
	assert_eq(lines[0], "Casa")
	assert_string_contains(lines[1], "30")
	assert_eq(lines[3], "Requer: Expansão")
	var card: Control = slot._make_custom_tooltip("") as Control
	assert_not_null(card, "a parchment card")
	assert_string_contains((card.get_child(0) as Label).text, "[W]")
	card.free()


func test_minimap_projection_jump_and_pings() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var minimap: Minimap = Minimap.new()
	minimap.size = Vector2(128, 64)
	add_child_autofree(minimap)
	minimap.set_world(sim.world)
	var top: Vector2 = minimap.logic_to_local(Vector2.ZERO)
	var bottom: Vector2 = minimap.logic_to_local(Vector2(32, 32))
	assert_almost_eq(top.x, 64.0, 1.0, "cell (0, 0) at the top centre")
	assert_almost_eq(bottom.y - top.y, 64.0, 1.0, "the diamond fills the height")
	var cell: Vector2 = Vector2(12.5, 20.25)
	assert_almost_eq(minimap.local_to_logic(minimap.logic_to_local(cell)).distance_to(cell), 0.0, 0.01)
	watch_signals(minimap)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = minimap.logic_to_local(Vector2(16, 16))
	minimap._gui_input(click)
	var jumped: Array = get_signal_parameters(minimap, "jump_requested")
	var at: Vector2 = jumped[0] if not jumped.is_empty() else Vector2.ZERO
	assert_almost_eq(at.distance_to(IsoMath.logic_to_iso(Vector2(16, 16))), 0.0, 1.0, "jumps to the clicked place")
	minimap.ping(Vector2i(4, 4), Color.RED)
	assert_eq(minimap.ping_count(), 1)
	minimap._process(Minimap.PING_SECONDS + 0.1)
	assert_eq(minimap.ping_count(), 0, "pings fade")


func test_notification_feed_keeps_the_latest_lines() -> void:
	var feed: NotificationFeed = NotificationFeed.new()
	add_child_autofree(feed)
	for index: int in NotificationFeed.MAX_LINES + 2:
		feed.post("linha %d" % index, &"star")
	var texts: PackedStringArray = feed.get_texts()
	assert_eq(texts.size(), NotificationFeed.MAX_LINES)
	assert_eq(texts[texts.size() - 1], "linha %d" % (NotificationFeed.MAX_LINES + 1), "the newest at the bottom")


func test_group_selection_shows_portraits_and_focuses_one() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var units: Array[Entity] = CombatFixture.army(sim, CombatFixture.MILITIA, CombatFixture.PLAYER, Vector2i(6, 6), 3)
	var panel: SelectionPanel = SelectionPanel.new()
	add_child_autofree(panel)
	panel.set_world(sim.world)
	panel.show_selection(CombatFixture.ids(units))
	assert_eq(panel.get_title(), tr("SELECTION_COUNT") % 3)
	watch_signals(panel)
	panel._on_group_slot_pressed(1)
	assert_signal_emitted_with_parameters(panel, "unit_focus_requested", [units[1].id])
	panel.show_selection(PackedInt32Array([units[0].id]))
	assert_eq(panel.get_title(), tr("UNIT_MILITIA"))
	assert_string_contains(panel.get_details_text(), "#%d" % units[0].id, "full details stay available")


func test_hud_events_alert_once_per_interval_and_notify_research() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var mine: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, CombatFixture.PLAYER, Vector2i(6, 6))
	var theirs: Entity = CombatFixture.unit(sim, CombatFixture.MILITIA, CombatFixture.ENEMY, Vector2i(7, 6))
	var hud: MatchHud = MatchHud.new()
	add_child_autofree(hud)
	hud.minimap.set_world(sim.world)
	var events: HudEvents = HudEvents.new(CombatFixture.PLAYER)
	var hit: Dictionary = {"type": &"unit_damaged", "unit": mine.id, "attacker": theirs.id}
	events.present(hud, sim.world, hit)
	events.present(hud, sim.world, hit)
	assert_eq(events.alerts, 1, "one alert, then quiet")
	assert_eq(hud.get_message(), tr("EVENT_UNDER_ATTACK"))
	assert_eq(hud.minimap.ping_count(), 1, "pinged on the minimap")
	events.present(hud, sim.world, {"type": &"unit_damaged", "unit": theirs.id, "attacker": mine.id})
	assert_eq(events.alerts, 1, "hitting the enemy is no alert")
	events.present(hud, sim.world, {"type": &"tech_researched", "player": CombatFixture.PLAYER, "tech": "tech.wheelbarrow"})
	assert_eq(hud.get_message(), tr("EVENT_TECH_RESEARCHED") % tr("TECH_WHEELBARROW"))
	events.present(hud, sim.world, {"type": &"command_rejected", "player": CombatFixture.ENEMY, "reason": "blocked"})
	assert_eq(hud.get_message(), tr("EVENT_TECH_RESEARCHED") % tr("TECH_WHEELBARROW"), "the opponent's refusals are not shown")


func test_every_technology_and_building_icon_is_in_the_atlas() -> void:
	var techs: DefCatalog = World.load_tech_defs()
	for tech_id: StringName in techs.ids():
		var tech: TechDef = techs.get_by_id(tech_id) as TechDef
		assert_false(tech.icon.is_empty(), "%s has an icon" % tech_id)
		assert_true(UIAtlas.has_icon(TechTexts.tech_icon(tech)), "%s: icon %s exists" % [tech_id, tech.icon])
	var objects: DefCatalog = WorldMap.load_object_defs()
	for object_id: StringName in objects.ids():
		var building: BuildingDef = objects.get_by_id(object_id) as BuildingDef
		if building != null and building.player_buildable:
			assert_true(UIAtlas.has_icon(building.icon), "%s: icon %s exists" % [object_id, building.icon])


func test_minimap_repaints_only_the_cells_of_a_removed_object() -> void:
	var sim: MatchSimulation = EconomyFixture.simulation()
	var minimap: Minimap = Minimap.new()
	add_child_autofree(minimap)
	minimap.size = Vector2(176, 96)
	minimap.set_world(sim.world)
	var cell: Vector2i = Vector2i(20, 20)
	var ground: Color = minimap.get_cell_colour(cell)
	var tree: int = sim.world.map.place_obstacle(EconomyFixture.TREE, cell)
	var tree_colour: Color = sim.world.map.get_obstacle(tree).def.map_color
	var shown: Color = minimap.get_cell_colour(cell)
	assert_lt(maxf(absf(shown.r - tree_colour.r), maxf(absf(shown.g - tree_colour.g), absf(shown.b - tree_colour.b))),
		0.01, "a new tree shows at once (8 bits per channel)")
	sim.world.map.remove_obstacle(tree)
	assert_eq(minimap.get_cell_colour(cell), ground, "a felled tree gives its cell back to the terrain")
