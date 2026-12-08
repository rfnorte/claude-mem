extends GutTest
## Every committed match save (tests/fixtures/saves/match_v*.eows, written by
## tests/tools/make_save_fixture.gd with the schema of its time) still loads
## with the current code: through SaveMigrator for the file and World's
## migrators for the world inside, and the match goes on (F10, save-system rules).

const FIXTURES: String = "res://tests/fixtures/saves"
## The state written by make_save_fixture.gd for schema 1 (world version 6).
const V1_HASH: String = "72d7df00d10f1d1ee41f8630f6ae3f4a5adb3bc8ca6c4440d747e2b98d09a366"


func _fixtures() -> PackedStringArray:
	var paths: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(FIXTURES):
		if file_name.begins_with("match_v") and file_name.ends_with(SaveSlots.EXTENSION):
			paths.append(FIXTURES.path_join(file_name))
	return paths


func test_there_is_a_fixture_for_the_current_schema() -> void:
	assert_true(_fixtures().has(FIXTURES.path_join("match_v%d.eows" % SaveFile.SCHEMA_VERSION)),
		"run tests/tools/make_save_fixture.gd when SaveFile.SCHEMA_VERSION changes")


func test_every_fixture_loads_and_the_match_goes_on() -> void:
	for path: String in _fixtures():
		var result: SaveFile.Result = SaveFile.read(path)
		assert_true(result.is_ok(), "%s: %s %s" % [path, SaveFile.status_name(result.status), result.detail])
		if not result.is_ok():
			continue
		assert_eq(result.header.kind, SaveHeader.Kind.MANUAL)
		assert_eq(result.header.map_size, Vector2i(32, 32))
		var snapshot: MatchSnapshot = MatchSnapshot.from_payload(result.payload, null)
		assert_not_null(snapshot, "%s makes a match" % path)
		if snapshot == null:
			continue
		var world: World = snapshot.simulation.world
		assert_eq(world.tick_count, result.header.tick)
		assert_eq(snapshot.zoom, 2)
		assert_eq(snapshot.request.template, MapRequest.Template.FLAT)
		var researching: bool = world.get_buildings().any(func(b: Building) -> bool:
			return not b.queue.is_empty() and String(b.queue[0]).begins_with("tech."))
		assert_true(researching, "%s: research still queued" % path)
		snapshot.simulation.step(200)
		assert_gt(world.tick_count, result.header.tick, "%s: the match goes on" % path)


func test_v1_fixture_loads_bit_for_bit_while_the_world_format_is_unchanged() -> void:
	var result: SaveFile.Result = SaveFile.read(FIXTURES.path_join("match_v1.eows"))
	assert_true(result.is_ok())
	if result.header.world_version != World.SAVE_VERSION:
		pass_test("the world format changed since v1: covered by the load test above")
		return
	var snapshot: MatchSnapshot = MatchSnapshot.from_payload(result.payload, null)
	assert_eq(snapshot.simulation.world.state_hash(), V1_HASH)
