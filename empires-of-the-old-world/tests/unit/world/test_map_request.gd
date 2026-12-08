extends GutTest


func test_defaults() -> void:
	var request: MapRequest = MapRequest.new()
	assert_eq(request.template, MapRequest.Template.CONTINENTAL)
	assert_eq(request.size, Vector2i(MapRequest.DEFAULT_SIZE, MapRequest.DEFAULT_SIZE))
	for preset: int in MapRequest.SIZE_PRESETS:
		assert_true(WorldMap.is_valid_size(Vector2i(preset, preset)))


func test_apply_args() -> void:
	var request: MapRequest = MapRequest.new()
	var issues: PackedStringArray = request.apply_args(["--map-template=test_pattern", "--map-size=96x160",
		"--map-seed=1234", "--unrelated=1"])
	assert_eq(issues.size(), 0)
	assert_eq(request.template, MapRequest.Template.TEST_PATTERN)
	assert_eq(request.size, Vector2i(96, 160))
	assert_eq(request.rng_seed, 1234)


func test_apply_args_reports_invalid_values() -> void:
	var request: MapRequest = MapRequest.new()
	var issues: PackedStringArray = request.apply_args(["--map-template=islands", "--map-size=8",
		"--map-size=abc", "--map-seed=x"])
	assert_eq(issues.size(), 4)
	assert_eq(request.describe(), MapRequest.new().describe(), "nothing changed")


func test_parse_size() -> void:
	assert_eq(MapRequest.parse_size("128"), Vector2i(128, 128))
	assert_eq(MapRequest.parse_size("64X32"), Vector2i(64, 32))
	assert_eq(MapRequest.parse_size("1x2x3"), Vector2i.ZERO)


func test_round_trip() -> void:
	var request: MapRequest = MapRequest.new(MapRequest.Template.FLAT, Vector2i(48, 96), 77)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(request.to_dict()))
	var restored: MapRequest = MapRequest.from_dict(parsed)
	assert_eq(restored.to_dict(), request.to_dict())
	var copy: MapRequest = request.duplicate_request()
	copy.rng_seed = 1
	assert_eq(request.rng_seed, 77, "duplicate is independent")


func test_ai_difficulty_from_args_and_data() -> void:
	var request: MapRequest = MapRequest.new()
	assert_eq(request.ai_difficulty, MapRequest.DEFAULT_AI)
	assert_true(request.has_ai())
	assert_eq(request.apply_args(["--ai=hard"]).size(), 0)
	assert_eq(request.ai_difficulty, &"hard")
	assert_eq(request.apply_args(["--ai=none"]).size(), 0)
	assert_false(request.has_ai())
	assert_eq(request.apply_args(["--ai=godlike"]).size(), 1, "unknown difficulty reported")
	assert_eq(request.ai_difficulty, MapRequest.AI_NONE, "and ignored")
	request.ai_difficulty = &"easy"
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(request.to_dict()))
	assert_eq(MapRequest.from_dict(parsed).ai_difficulty, &"easy")
	assert_eq(MapRequest.from_dict({}).ai_difficulty, MapRequest.DEFAULT_AI, "older data: the default AI")
	assert_eq(MapRequest.from_dict({"ai": "nonsense"}).ai_difficulty, MapRequest.DEFAULT_AI)


func test_without_ai_is_a_sandbox() -> void:
	var request: MapRequest = MapRequest.new().without_ai()
	assert_false(request.has_ai())
	assert_false(request.duplicate_request().has_ai(), "the copy keeps it")
