extends GutTest
## F9 MissionRunner (CAMPAIGN.md §3): start, triggers (once, delayed,
## repeatable, disabled), objectives, outcome, actions that become commands,
## and the round trip of a mission saved with triggers still pending.

const F = preload("res://tests/fixtures/mission_fixture.gd")


func _var(sim: MatchSimulation, variable: StringName) -> float:
	var value: float = sim.mission.state.variables.get(variable, 0.0)
	return value


func _mission() -> MissionDef:
	var def: MissionDef = F.mission()
	def.objectives = [F.objective(&"gold", true, [F.cond(&"resource_amount", &"gold", 5000.0)])]
	return def


func test_visible_objectives_start_active_and_the_mission_announces_itself() -> void:
	var def: MissionDef = _mission()
	def.objectives.append(F.objective(&"hidden", false, [F.cond(&"time_elapsed", &"", 999.0)], [], false))
	var sim: MatchSimulation = F.run(def)
	sim.step(1)
	assert_eq(sim.mission.state.objective(&"gold"), MissionState.Objective.ACTIVE)
	assert_eq(sim.mission.state.objective(&"hidden"), MissionState.Objective.HIDDEN)
	assert_eq(F.events_of(sim, &"mission_started").size(), 1)


func test_a_trigger_fires_once_when_its_conditions_hold() -> void:
	var def: MissionDef = _mission()
	def.triggers = [F.trigger(&"bonus", [F.cond(&"time_elapsed", &"", 1.0)], [F.act(&"give_resources", &"gold", 30.0)])]
	var sim: MatchSimulation = F.run(def)
	var before: int = sim.world.get_player(1).stock.amount(&"gold")
	sim.step(15)
	assert_eq(sim.mission.state.times_fired(&"bonus"), 0, "not before one second")
	sim.step(60)
	assert_eq(sim.mission.state.times_fired(&"bonus"), 1)
	assert_eq(sim.world.get_player(1).stock.amount(&"gold"), before + 30, "granted through a command, once")


func test_a_delayed_trigger_waits_and_a_repeatable_one_respects_its_cooldown() -> void:
	var def: MissionDef = _mission()
	var repeat: TriggerDef = F.trigger(&"tick", [], [F.act(&"add_variable", &"count", 1.0)], 0.0, true)
	repeat.cooldown = 1.0
	def.triggers = [F.trigger(&"late", [], [F.act(&"set_variable", &"late", 1.0)], 2.0), repeat]
	var sim: MatchSimulation = F.run(def)
	sim.step(30)
	assert_false(sim.mission.state.variables.has(&"late"), "still waiting")
	assert_true(sim.mission.state.is_waiting(&"late"))
	sim.step(20)
	assert_eq(_var(sim, &"late"), 1.0)
	assert_eq(_var(sim, &"count"), 3.0, "at 0, 1 and 2 s")


func test_disabled_triggers_wait_for_enable_trigger() -> void:
	var def: MissionDef = _mission()
	var sleeper: TriggerDef = F.trigger(&"sleeper", [], [F.act(&"set_variable", &"woke", 1.0)])
	sleeper.enabled = false
	def.triggers = [sleeper, F.trigger(&"alarm", [F.cond(&"time_elapsed", &"", 1.0)], [F.act(&"enable_trigger", &"sleeper")])]
	var sim: MatchSimulation = F.run(def)
	sim.step(15)
	assert_false(sim.mission.state.variables.has(&"woke"))
	sim.step(15)
	assert_eq(_var(sim, &"woke"), 1.0)


func test_completing_every_primary_objective_wins_and_unlocks_the_codex() -> void:
	var def: MissionDef = _mission()
	def.codex_unlocks = [&"codex.test"]
	def.objectives.append(F.objective(&"extra", false, [F.cond(&"time_elapsed", &"", 999.0)]))
	var sim: MatchSimulation = F.run(def)
	sim.world.get_player(1).stock.add(&"gold", 5000)
	sim.step(5)
	var events: Array[Dictionary] = sim.world.drain_events()
	assert_true(sim.mission.is_over())
	assert_eq(sim.mission.state.outcome, MissionState.Outcome.VICTORY)
	assert_eq(sim.mission.state.objective(&"extra"), MissionState.Objective.ACTIVE, "secondary left undone")
	assert_true(sim.mission.state.codex.has(&"codex.test"))
	var types: Array = events.map(func(event: Dictionary) -> StringName: return event["type"])
	assert_has(types, &"objective_changed")
	assert_has(types, &"codex_unlocked")
	assert_has(types, &"mission_ended")


func test_a_failed_primary_objective_loses() -> void:
	var def: MissionDef = _mission()
	def.objectives[0].fail = [F.cond(&"time_elapsed", &"", 1.0)]
	var sim: MatchSimulation = F.run(def)
	sim.step(25)
	assert_eq(sim.mission.state.objective(&"gold"), MissionState.Objective.FAILED)
	assert_eq(sim.mission.state.outcome, MissionState.Outcome.DEFEAT)
	assert_eq(sim.mission.state.reason_key, "MISSION_REASON_OBJECTIVE_FAILED")


func test_losing_everything_loses_the_mission() -> void:
	var sim: MatchSimulation = F.run(_mission())
	sim.step(1)
	for entity: Entity in sim.world.get_entities().duplicate():
		sim.world.remove_entity(entity.id)
	sim.step(10)
	assert_eq(sim.mission.state.outcome, MissionState.Outcome.DEFEAT)
	assert_eq(sim.mission.state.reason_key, "MISSION_REASON_ELIMINATED")


func test_victory_and_defeat_actions_end_the_mission_once() -> void:
	var def: MissionDef = _mission()
	def.triggers = [F.trigger(&"win", [], [F.act(&"victory", &"", 0.0, 1, &"", &"", "WHY"), F.act(&"defeat", &"", 0.0, 1, &"", &"", "NO")])]
	var sim: MatchSimulation = F.run(def)
	sim.step(5)
	assert_eq(sim.mission.state.outcome, MissionState.Outcome.VICTORY)
	assert_eq(sim.mission.state.reason_key, "WHY")
	assert_eq(F.events_of(sim, &"mission_ended").size(), 1)


func test_spawned_units_are_tagged_and_scaled_by_difficulty() -> void:
	var def: MissionDef = _mission()
	var spawn: ActionDef = F.act(&"spawn_units", &"unit.militia", 5.0, 2, &"gate", &"raiders")
	spawn.scaled = true
	def.triggers = [F.trigger(&"raid", [], [spawn])]
	var easy: MatchSimulation = F.run(def, 0)
	var hard: MatchSimulation = F.run(def, 2)
	easy.step(10)
	hard.step(10)
	assert_eq(easy.world.tags.units(easy.world, &"raiders").size(), 3, "5 × 0.6")
	assert_eq(hard.world.tags.units(hard.world, &"raiders").size(), 7, "5 × 1.4")
	for entity: Entity in hard.world.tags.units(hard.world, &"raiders"):
		assert_eq(entity.owner, 2)


func test_tagged_units_attack_the_nearest_asset_of_a_side() -> void:
	var def: MissionDef = _mission()
	def.triggers = [F.trigger(&"raid", [], [F.act(&"spawn_units", &"unit.knight", 3.0, 2, &"gate", &"raiders")]),
		F.trigger(&"charge", [F.cond(&"tag_alive", &"raiders", 3.0)], [F.act(&"attack", &"", 0.0, 1, &"", &"raiders")])]
	var sim: MatchSimulation = F.run(def)
	sim.step(15)
	for entity: Entity in sim.world.tags.units(sim.world, &"raiders"):
		assert_true(entity.combat.ordered, "ordered to attack")
		assert_eq(sim.world.get_entity(entity.combat.target_unit).owner, 1)


func test_timers_and_transfers() -> void:
	var def: MissionDef = _mission()
	def.placements = []
	def.triggers = [
		F.trigger(&"go", [], [F.act(&"spawn_units", &"unit.militia", 2.0, 2, &"gate", &"deserters"),
			F.act(&"start_timer", &"wait", 1.0, 1, &"", &"", "TIMER")]),
		F.trigger(&"join", [F.cond(&"timer_expired", &"wait")], [F.act(&"transfer_units", &"", 0.0, 1, &"", &"deserters")]),
	]
	var sim: MatchSimulation = F.run(def)
	sim.step(10)
	assert_eq(sim.world.tags.units(sim.world, &"deserters")[0].owner, 2)
	sim.step(30)
	for entity: Entity in sim.world.tags.units(sim.world, &"deserters"):
		assert_eq(entity.owner, 1, "changed sides")


func test_round_trip_with_pending_triggers_continues_identically() -> void:
	var def: MissionDef = _mission()
	def.triggers = [F.trigger(&"late", [], [F.act(&"spawn_units", &"unit.militia", 2.0, 2, &"gate", &"late")], 3.0),
		F.trigger(&"clock", [], [F.act(&"start_timer", &"t", 10.0, 1, &"", &"", "TIMER")])]
	var sim: MatchSimulation = F.run(def)
	sim.step(20)
	assert_true(sim.mission.state.is_waiting(&"late"))
	var saved: Dictionary = EconomyFixture.json(sim.to_dict())
	var catalogs: World = sim.world
	var restored: MatchSimulation = MatchSimulation.from_dict(saved, catalogs.map.terrains, catalogs.map.obstacle_defs,
		catalogs.unit_defs, def)
	assert_not_null(restored)
	assert_eq(EconomyFixture.json(restored.to_dict()), saved, "identical after the round trip")
	sim.step(80)
	restored.step(80)
	assert_eq(restored.world.state_hash(), sim.world.state_hash())
	assert_eq(restored.mission.to_dict(), sim.mission.to_dict())
	assert_eq(restored.world.tags.units(restored.world, &"late").size(), 2)


func test_a_save_of_another_mission_is_refused() -> void:
	var sim: MatchSimulation = F.run(_mission())
	sim.step(5)
	var other: MissionDef = _mission()
	other.id = &"mission.other"
	var catalogs: World = sim.world
	assert_null(MatchSimulation.from_dict(EconomyFixture.json(sim.to_dict()), catalogs.map.terrains,
		catalogs.map.obstacle_defs, catalogs.unit_defs, other))
