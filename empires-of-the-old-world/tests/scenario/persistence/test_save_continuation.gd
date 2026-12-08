extends GutTest
## A match saved to a .eows file mid-game and loaded back goes on exactly as
## the match that was never interrupted (F10, TESTING_STRATEGY §4): in the
## middle of a fight, with foundations being built, units on the move, research
## under way, AIs playing and a campaign mission running. The save goes through
## the whole path: MatchSnapshot → SaveFile bytes → decode → MatchSnapshot.

const TICKS_PER_MINUTE: int = 1200
const DIR: String = "user://test_save_continuation"

var _campaigns: CampaignCatalog = CampaignCatalog.load_all()


func after_all() -> void:
	var slots: SaveSlots = SaveSlots.new(DIR)
	for slot: StringName in SaveSlots.all_slots():
		slots.delete(slot)


## `sim` written to bytes and read back as a new, independent simulation.
func _through_file(sim: MatchSimulation, request: MapRequest = MapRequest.new(), mission: MissionDef = null,
		difficulty: int = 1) -> MatchSimulation:
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.simulation = sim
	snapshot.request = request
	snapshot.mission = mission
	snapshot.difficulty = difficulty
	snapshot.camera_position = Vector2(320, 160)
	snapshot.zoom = 2
	snapshot.groups = {1: PackedInt32Array([1, 2])}
	var bytes: PackedByteArray = SaveFile.encode(snapshot.make_header(SaveHeader.Kind.MANUAL, "test"), snapshot.to_payload())
	var result: SaveFile.Result = SaveFile.decode(bytes)
	assert_true(result.is_ok(), "the file reads back: %s" % result.detail)
	var loaded: MatchSnapshot = MatchSnapshot.from_payload(result.payload, _campaigns)
	assert_not_null(loaded, "the payload makes a match")
	if loaded == null:
		return null
	assert_eq(loaded.zoom, 2)
	assert_eq(loaded.camera_position, Vector2(320, 160))
	var group: PackedInt32Array = loaded.groups.get(1, PackedInt32Array())
	assert_eq(group, PackedInt32Array([1, 2]))
	assert_eq(loaded.simulation.world.state_hash(), sim.world.state_hash(), "identical when loaded")
	return loaded.simulation


func _continue_both(sim: MatchSimulation, restored: MatchSimulation, ticks: int) -> void:
	for chunk: int in range(0, ticks, 20):
		sim.step(20)
		restored.step(20)
		sim.world.drain_events()
		restored.world.drain_events()
	assert_eq(restored.world.state_hash(), sim.world.state_hash(), "the loaded match goes on identically")


func _moving_units(world: World) -> int:
	var count: int = 0
	for entity: Entity in world.get_entities():
		if entity.position != entity.previous_position:
			count += 1
	return count


func _foundations(world: World) -> int:
	var count: int = 0
	for building: Building in world.get_buildings():
		if not building.complete and building.progress > 0.0:
			count += 1
	return count


func _researching(world: World) -> int:
	var count: int = 0
	for building: Building in world.get_buildings():
		if not building.queue.is_empty() and (String(building.queue[0]).begins_with("tech.")
				or String(building.queue[0]).begins_with("age.")):
			count += 1
	return count


func test_mid_fight_save_continues_identically() -> void:
	var sim: MatchSimulation = CombatFixture.simulation()
	CombatFixture.army(sim, CombatFixture.MILITIA, 1, Vector2i(8, 10), 8)
	CombatFixture.army(sim, CombatFixture.ARCHER, 1, Vector2i(8, 14), 4)
	CombatFixture.army(sim, CombatFixture.SPEARMAN, 2, Vector2i(16, 10), 8, 5, true)
	CombatFixture.army(sim, CombatFixture.CATAPULT, 2, Vector2i(18, 14), 1, 5, true)
	CombatFixture.engage(sim)
	var hurt: int = 0
	while hurt == 0 and sim.world.tick_count < 2000:
		sim.step()
		hurt += CombatFixture.events_of(sim.world.drain_events(), &"unit_damaged").size()
	sim.step(30)
	sim.world.drain_events()
	assert_gt(hurt, 0, "the fight has started")
	assert_gt(_moving_units(sim.world), 0, "units are on the move")
	var restored: MatchSimulation = _through_file(sim)
	if restored != null:
		_continue_both(sim, restored, 900)
		assert_eq(CombatFixture.alive(restored, 1), CombatFixture.alive(sim, 1))


func test_fight_under_auras_continues_identically() -> void:
	# F10: the boosts change only every AuraSystem.PERIOD ticks; saving between
	# two refreshes must keep them (save v7).
	var sim: MatchSimulation = CombatFixture.simulation()
	CombatFixture.army(sim, CombatFixture.MILITIA, 1, Vector2i(8, 10), 6)
	var skald: Entity = CombatFixture.unit(sim, &"unit.skald", 1, Vector2i(7, 11))
	var courier: Entity = CombatFixture.unit(sim, &"unit.yam_courier", 1, Vector2i(7, 12))
	CombatFixture.army(sim, CombatFixture.SPEARMAN, 2, Vector2i(16, 10), 6, 5, true)
	CombatFixture.engage(sim)
	sim.submit(MoveCommand.new(1, PackedInt32Array([skald.id, courier.id]), Vector2i(11, 11)))
	sim.step(61)
	sim.world.drain_events()
	assert_ne(sim.world.tick_count % AuraSystem.PERIOD, 0, "saved between two refreshes")
	var boosted: int = 0
	for entity: Entity in sim.world.get_entities():
		if entity.combat.boost_attack > 0:
			boosted += 1
	assert_gt(boosted, 0, "the skald's aura is active")
	var restored: MatchSimulation = _through_file(sim)
	if restored != null:
		_continue_both(sim, restored, 600)


func test_research_training_and_a_foundation_under_way_continue_identically() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(48, 48), 3)
	EconomyFixture.set_stock(sim, {&"food": 5000, &"wood": 5000, &"stone": 5000, &"gold": 5000})
	CombatFixture.building(sim, CombatFixture.HOUSE, 1, Vector2i(40, 40))
	var barracks: Building = CombatFixture.building(sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	assert_true(sim.processor.execute(sim.world, ResearchCommand.new(1, barracks.id, &"tech.line_soldier")).ok)
	assert_true(sim.processor.execute(sim.world, TrainUnitCommand.new(1, barracks.id, CombatFixture.MILITIA)).ok)
	var foundation: Building = CombatFixture.building(sim, CombatFixture.HOUSE, 1, Vector2i(24, 24), false)
	var builders: PackedInt32Array = EconomyFixture.villagers(sim, [Vector2i(30, 30), Vector2i(31, 30), Vector2i(30, 31)])
	sim.submit(BuildCommand.new(1, builders, foundation.id))
	sim.step(60)
	sim.world.drain_events()
	assert_gt(_researching(sim.world), 0, "research under way")
	assert_gt(_moving_units(sim.world), 0, "builders on their way")
	assert_false(foundation.complete, "the house is not finished yet")
	var restored: MatchSimulation = _through_file(sim)
	if restored != null:
		_continue_both(sim, restored, 2400)
		assert_true(restored.world.get_player(1).has_researched(&"tech.line_soldier"))
		assert_true(restored.world.get_building(foundation.id).complete, "the house was finished after loading")


func test_ai_match_with_construction_and_movement_continues_identically() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(96, 96), 3)
	var sim: MatchSimulation = MatchStart.ai_match(request, [&"normal", &"hard"], [&"civ.byzantine", &"civ.viking"])
	assert_not_null(sim)
	var together: bool = false
	while sim.world.tick_count < TICKS_PER_MINUTE * 10 and not together:
		sim.step(20)
		sim.world.drain_events()
		together = _foundations(sim.world) > 0 and _moving_units(sim.world) > 0
	assert_true(together, "construction and movement at the same moment (tick %d)" % sim.world.tick_count)
	var restored: MatchSimulation = _through_file(sim, request)
	if restored != null:
		assert_eq(restored.ais.size(), 2, "the AIs are saved")
		_continue_both(sim, restored, TICKS_PER_MINUTE * 2)


func test_campaign_mission_continues_identically() -> void:
	var mission: MissionDef = _campaigns.campaigns[0].get_missions()[0]
	var start: MissionStart = MissionStart.begin(mission, 1, World.load_unit_defs())
	assert_not_null(start.simulation)
	var sim: MatchSimulation = start.simulation
	sim.step(TICKS_PER_MINUTE / 2)
	sim.world.drain_events()
	var restored: MatchSimulation = _through_file(sim, MapRequest.new(), mission, 1)
	if restored != null:
		assert_not_null(restored.mission, "the mission runner is saved")
		assert_eq(EconomyFixture.json(restored.mission.to_dict()), EconomyFixture.json(sim.mission.to_dict()))
		_continue_both(sim, restored, TICKS_PER_MINUTE)
		assert_eq(EconomyFixture.json(restored.mission.to_dict()), EconomyFixture.json(sim.mission.to_dict()),
			"objectives, triggers and timers advance the same")


func test_saved_slot_on_disk_loads_through_the_service() -> void:
	var sim: MatchSimulation = CombatFixture.simulation()
	CombatFixture.army(sim, CombatFixture.MILITIA, 1, Vector2i(8, 10), 3)
	sim.step(10)
	var service: SaveService = SaveService.new(DIR)
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.simulation = sim
	var slot: StringName = SaveSlots.manual_slot(1)
	assert_eq(service.slots.write(slot, snapshot.make_header(SaveHeader.Kind.MANUAL, "disco"), snapshot.to_payload()), OK)
	var outcome: SaveService.SaveOutcome = service.load_slot(slot, _campaigns)
	assert_true(outcome.ok, outcome.message_key)
	assert_eq(outcome.message_key, "SAVE_LOADED")
	assert_eq(outcome.snapshot.simulation.world.state_hash(), sim.world.state_hash())
	var listing: Dictionary[StringName, SaveFile.Result] = service.slots.list()
	assert_eq(listing[slot].header.title, "disco")
	assert_eq(listing[slot].header.mode, SaveHeader.Mode.SKIRMISH)
