extends SceneTree
## Writes tests/fixtures/saves/match_v<schema>.eows (F10): a small match in the
## middle of things (a fight, a foundation, research queued) saved with the
## current SaveFile.SCHEMA_VERSION. Run once per schema version, before a format
## change, and commit the file: test_save_fixture.gd loads every one of them.
##   godot --headless --path . -s res://tests/tools/make_save_fixture.gd

const OUT: String = "res://tests/fixtures/saves/match_v%d.eows"


func _init() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32), 3)
	EconomyFixture.set_stock(sim, {&"food": 900, &"wood": 900, &"stone": 300, &"gold": 600})
	var barracks: Building = CombatFixture.building(sim, CombatFixture.BARRACKS, 1, Vector2i(4, 4))
	sim.processor.execute(sim.world, ResearchCommand.new(1, barracks.id, &"tech.line_soldier"))
	var foundation: Building = CombatFixture.building(sim, CombatFixture.HOUSE, 1, Vector2i(4, 20), false)
	sim.submit(BuildCommand.new(1, EconomyFixture.villagers(sim, [Vector2i(8, 22), Vector2i(9, 22)]), foundation.id))
	CombatFixture.army(sim, CombatFixture.MILITIA, 1, Vector2i(14, 12), 4)
	CombatFixture.army(sim, CombatFixture.ARCHER, 2, Vector2i(20, 12), 4, 5, true)
	CombatFixture.engage(sim)
	sim.step(160)
	sim.world.drain_events()
	var snapshot: MatchSnapshot = MatchSnapshot.new()
	snapshot.simulation = sim
	snapshot.request = MapRequest.new(MapRequest.Template.FLAT, Vector2i(32, 32), 11)
	snapshot.camera_position = Vector2(96, 48)
	snapshot.zoom = 2
	snapshot.groups = {1: PackedInt32Array([sim.world.get_entities()[0].id])}
	snapshot.elapsed_seconds = 8.0
	var header: SaveHeader = snapshot.make_header(SaveHeader.Kind.MANUAL, "fixture v%d" % SaveFile.SCHEMA_VERSION)
	var path: String = ProjectSettings.globalize_path(OUT % SaveFile.SCHEMA_VERSION)
	var err: Error = SaveFile.write(path, header, snapshot.to_payload())
	print("wrote %s (%s) tick %d hash %s" % [path, error_string(err), sim.world.tick_count, sim.world.state_hash()])
	quit(0 if err == OK else 1)
