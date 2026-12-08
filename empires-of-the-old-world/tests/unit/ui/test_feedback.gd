extends GutTest
## F8 feedback and animations: the shared UIAnim tweens, floating texts over the
## world, resource bar flashes, slot press/deny feedback, the age banner and the
## events that drive them (WorldFeedback, HudEvents).


func test_shake_ends_where_it_started_even_when_restarted() -> void:
	var box: Control = Control.new()
	add_child_autofree(box)
	box.position = Vector2(40, 10)
	UIAnim.shake(box)
	await wait_process_frames(3)
	var tween: Tween = UIAnim.shake(box)
	await tween.finished
	assert_eq(box.position, Vector2(40, 10), "back at rest, not where the first shake left it")
	assert_false(box.has_meta(UIAnim.META_REST))


func test_fade_in_and_pop_end_at_rest() -> void:
	var box: Control = Control.new()
	add_child_autofree(box)
	box.size = Vector2(20, 10)
	await UIAnim.fade_in(box).finished
	assert_eq(box.modulate.a, 1.0)
	await UIAnim.pop(box).finished
	assert_eq(box.scale, Vector2.ONE)
	assert_eq(box.pivot_offset, Vector2(10, 5), "pops around its centre")


func test_floating_texts_rise_expire_and_are_capped() -> void:
	var texts: FloatingTexts = FloatingTexts.new()
	add_child_autofree(texts)
	texts.spawn(Vector2(10, 10), "+10", Color.WHITE, UIAtlas.icon(&"wood"))
	assert_eq(texts.get_texts(), PackedStringArray(["+10"]))
	texts.advance(FloatingTexts.SECONDS * 0.5)
	assert_eq(texts.count(), 1, "still rising")
	texts.advance(FloatingTexts.SECONDS)
	assert_eq(texts.count(), 0, "gone after its life")
	texts.spawn(Vector2(10, 10), "+5", Color.WHITE)
	texts.spawn(Vector2(14, 10), "+7", Color.WHITE)
	assert_lt(texts.get_anchor(1).y, texts.get_anchor(0).y, "a neighbour stacks above, not on top")
	for index: int in FloatingTexts.MAX_TEXTS + 5:
		texts.spawn(Vector2.ZERO, str(index), Color.WHITE)
	assert_eq(texts.count(), FloatingTexts.MAX_TEXTS, "the oldest give way")
	assert_eq(texts.get_texts()[0], "5")


func test_world_feedback_shows_only_the_local_players_events() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var workers: PackedInt32Array = EconomyFixture.villagers(sim, [Vector2i(5, 5)] as Array[Vector2i], CombatFixture.PLAYER)
	var centre: Building = CombatFixture.building(sim, CombatFixture.TOWN_CENTER, CombatFixture.PLAYER, Vector2i(10, 10))
	var texts: FloatingTexts = FloatingTexts.new()
	add_child_autofree(texts)
	var feedback: WorldFeedback = WorldFeedback.new(CombatFixture.PLAYER)
	feedback.present(texts, sim.world, {"type": &"resources_deposited", "unit": workers[0], "player": CombatFixture.PLAYER,
		"resource": "wood", "amount": 10})
	feedback.present(texts, sim.world, {"type": &"resources_deposited", "unit": workers[0], "player": CombatFixture.ENEMY,
		"resource": "wood", "amount": 10})
	feedback.present(texts, sim.world, {"type": &"unit_trained", "unit": workers[0], "def": "unit.villager",
		"building": centre.id, "player": CombatFixture.PLAYER})
	feedback.present(texts, sim.world, {"type": &"building_completed", "building": centre.id, "player": CombatFixture.PLAYER})
	feedback.present(texts, sim.world, {"type": &"unit_died", "unit": workers[0], "owner": CombatFixture.PLAYER})
	assert_eq(texts.get_texts(), PackedStringArray(["+10", tr("UNIT_VILLAGER"), tr(centre.def.name_key)]),
		"the opponent's delivery and unrelated events show nothing")


func test_resource_bar_flashes_gains_and_spending() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var bar: ResourceBar = ResourceBar.new()
	add_child_autofree(bar)
	var player: PlayerState = sim.world.get_player(CombatFixture.PLAYER)
	bar.set_player(player, sim.world)
	assert_eq(bar.get_flash(&"wood"), 0, "the first values are no change")
	player.stock.add(&"wood", 25)
	bar.refresh()
	assert_eq(bar.get_flash(&"wood"), 1)
	player.stock.spend({&"wood": 10} as Dictionary[StringName, int])
	bar.refresh()
	assert_eq(bar.get_flash(&"wood"), -1)
	assert_eq(bar.get_flash(&"gold"), 0, "untouched")
	bar.set_player(player, sim.world)
	assert_eq(bar.get_flash(&"wood"), 0, "a new match starts quiet")


func test_slot_flashes_when_pressed_and_explains_when_denied() -> void:
	var slot: SlotButton = SlotButton.new()
	add_child_autofree(slot)
	watch_signals(slot)
	slot._pressed()
	assert_gt(slot.get_flash(), 0.0, "a press flashes")
	slot.disabled = true
	slot.deny()
	assert_signal_not_emitted(slot, "denied", "nothing to say without a reason")
	slot.reason = "Not enough gold"
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	slot._gui_input(click)
	assert_signal_emitted_with_parameters(slot, "denied", ["Not enough gold"])


func test_disabled_order_hotkey_reports_why() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32), PlayerState.FIRST_AGE)
	var centre: Building = CombatFixture.building(sim, CombatFixture.TOWN_CENTER, CombatFixture.PLAYER, Vector2i(10, 10))
	EconomyFixture.set_stock(sim, {}, CombatFixture.PLAYER)
	var panel: CommandPanel = CommandPanel.new()
	add_child_autofree(panel)
	panel.set_world(sim.world, CombatFixture.PLAYER)
	panel.show_selection(PackedInt32Array(), centre.id)
	var slot: SlotButton = panel.get_slot(0)
	assert_true(slot.disabled, "nothing affordable without resources")
	watch_signals(panel)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = slot.hotkey
	key.pressed = true
	panel._shortcut_input(key)
	assert_signal_emitted_with_parameters(panel, "order_denied", [slot.reason])


func test_new_age_shows_a_banner_that_fades_away() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	var hud: MatchHud = MatchHud.new()
	add_child_autofree(hud)
	hud.minimap.set_world(sim.world)
	var events: HudEvents = HudEvents.new(CombatFixture.PLAYER)
	events.present(hud, sim.world, {"type": &"age_reached", "player": CombatFixture.ENEMY, "age": 2, "tech": "age.expansion"})
	assert_eq(hud.banner.get_text(), "", "the opponent's age is not announced")
	events.present(hud, sim.world, {"type": &"age_reached", "player": CombatFixture.PLAYER, "age": 2, "tech": "age.expansion"})
	assert_eq(hud.banner.get_text(), "%s · %s" % [tr("BANNER_NEW_AGE"), TechTexts.age_name(2)])
	await wait_seconds(HudBanner.HOLD_SECONDS + HudBanner.FADE_SECONDS + 0.2)
	assert_eq(hud.banner.get_text(), "", "hidden again")


func test_refusal_message_shakes_and_returns() -> void:
	var hud: MatchHud = MatchHud.new()
	add_child_autofree(hud)
	await wait_process_frames(2)
	hud.show_message("Blocked")
	await wait_seconds(UIAnim.SHAKE_SECONDS + 0.1)
	assert_eq(hud.get_message(), "Blocked")
	var label: Label = hud.get_message_label()
	assert_eq(label.position.x, 0.0, "full width, back at rest")
