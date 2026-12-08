class_name MapRequest
extends RefCounted
## Parameters of a new match: map template, size and seed, and (F6) the
## civilizations of the player and of the opponent (ids of data/civilizations;
## empty = no civilization). Until the skirmish set-up screen exists (M2) this
## is the whole match request.
## Command line (after `--`): --map-template=<TEMPLATE_NAMES entry>,
## --map-size=<n> or <w>x<h>, --map-seed=<int>, --civ=<name>|none,
## --enemy-civ=<name>|none (name: byzantine, viking, mongol, chinese),
## --ai=easy|normal|hard|none (F7: difficulty of the AI opponent; none = no
## opponent, the sandbox of the earlier phases).

## F10: the GDD §10 map types follow the three technical templates; each is a
## MapTypeDef in data/maps/templates/<name>.tres.
enum Template { FLAT, TEST_PATTERN, CONTINENTAL, DANUBE_PLAINS, FJORDS, YELLOW_RIVER, ANATOLIAN_HILLS, ARENA }

const TEMPLATE_NAMES: PackedStringArray = [
	"flat", "test_pattern", "continental", "danube_plains", "fjords", "yellow_river", "anatolian_hills", "arena",
]
## Free-battle map types (GDD §10), in menu order.
const MAP_TYPES: Array[Template] = [
	Template.DANUBE_PLAINS, Template.FJORDS, Template.YELLOW_RIVER, Template.ANATOLIAN_HILLS, Template.ARENA,
]
## GDD §2: Small 96², Medium 128², Large 160². "Test" is for quick debugging.
const SIZE_PRESETS: Array[int] = [48, 96, 128, 160]
const DEFAULT_SIZE: int = 128
const MAX_SEED: int = 999999
const CIV_PREFIX: String = "civ."
const DEFAULT_PLAYER_CIV: StringName = &"civ.byzantine"
const DEFAULT_ENEMY_CIV: StringName = &"civ.viking"
## Difficulties of data/ai_profiles (file names); "none" = no AI opponent.
const AI_LEVELS: PackedStringArray = ["easy", "normal", "hard"]
const AI_NONE: StringName = &"none"
const DEFAULT_AI: StringName = &"normal"

var template: Template = Template.CONTINENTAL
var size: Vector2i = Vector2i(DEFAULT_SIZE, DEFAULT_SIZE)
var rng_seed: int = 1
var player_civ: StringName = DEFAULT_PLAYER_CIV
var enemy_civ: StringName = DEFAULT_ENEMY_CIV
var ai_difficulty: StringName = DEFAULT_AI


func _init(map_template: Template = Template.CONTINENTAL, map_size: Vector2i = Vector2i(DEFAULT_SIZE, DEFAULT_SIZE),
		map_seed: int = 1) -> void:
	template = map_template
	size = map_size
	rng_seed = map_seed


func duplicate_request() -> MapRequest:
	var copy: MapRequest = MapRequest.new(template, size, rng_seed)
	copy.player_civ = player_civ
	copy.enemy_civ = enemy_civ
	copy.ai_difficulty = ai_difficulty
	return copy


func describe() -> String:
	return "%s %dx%d seed %d" % [template_name(template), size.x, size.y, rng_seed]


func to_dict() -> Dictionary:
	return {"template": template_name(template), "size": [size.x, size.y], "seed": rng_seed,
		"civ": String(player_civ), "enemy_civ": String(enemy_civ), "ai": String(ai_difficulty)}


static func from_dict(data: Dictionary) -> MapRequest:
	var request: MapRequest = MapRequest.new()
	request.template = parse_template(str(data.get("template", "")), request.template)
	var size_list: Array = data.get("size", [])
	if size_list.size() == 2:
		var width: int = size_list[0]
		var height: int = size_list[1]
		request.size = Vector2i(width, height)
	var map_seed: int = data.get("seed", request.rng_seed)
	request.rng_seed = map_seed
	request.player_civ = StringName(str(data.get("civ", DEFAULT_PLAYER_CIV)))
	request.enemy_civ = StringName(str(data.get("enemy_civ", DEFAULT_ENEMY_CIV)))
	request.ai_difficulty = parse_ai(str(data.get("ai", DEFAULT_AI)), DEFAULT_AI)
	return request


## Applies command-line overrides; invalid values are ignored and reported.
func apply_args(args: PackedStringArray) -> PackedStringArray:
	var issues: PackedStringArray = []
	for arg: String in args:
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--map-template="):
			var parsed: int = TEMPLATE_NAMES.find(value)
			if parsed < 0:
				issues.append("unknown map template '%s'" % value)
			else:
				template = parsed as Template
		elif arg.begins_with("--map-size="):
			var parsed_size: Vector2i = parse_size(value)
			if WorldMap.is_valid_size(parsed_size):
				size = parsed_size
			else:
				issues.append("invalid map size '%s' (%d..%d)" % [value, WorldMap.MIN_SIZE, WorldMap.MAX_SIZE])
		elif arg.begins_with("--map-seed="):
			if value.is_valid_int():
				rng_seed = value.to_int()
			else:
				issues.append("invalid map seed '%s'" % value)
		elif arg.begins_with("--civ="):
			player_civ = parse_civ(value)
		elif arg.begins_with("--enemy-civ="):
			enemy_civ = parse_civ(value)
		elif arg.begins_with("--ai="):
			var level: StringName = parse_ai(value, &"")
			if level == &"":
				issues.append("unknown AI difficulty '%s' (easy, normal, hard, none)" % value)
			else:
				ai_difficulty = level
	return issues


## "viking" -> &"civ.viking"; "none" or "" -> no civilization. Unknown ids are
## refused later by World.set_civilization (logged by the session).
static func parse_civ(text: String) -> StringName:
	var name: String = text.strip_edges().to_lower()
	if name.is_empty() or name == "none":
		return &""
	return StringName(name if name.begins_with(CIV_PREFIX) else CIV_PREFIX + name)


## "Hard" -> &"hard"; "none" -> AI_NONE; unknown -> `fallback`.
static func parse_ai(text: String, fallback: StringName) -> StringName:
	var level: String = text.strip_edges().to_lower()
	if level == String(AI_NONE) or AI_LEVELS.has(level):
		return StringName(level)
	return fallback


## This request with no AI opponent (the sandbox of F4–F6; tests and tools).
func without_ai() -> MapRequest:
	ai_difficulty = AI_NONE
	return self


func has_ai() -> bool:
	return ai_difficulty != AI_NONE


static func template_name(map_template: Template) -> String:
	return TEMPLATE_NAMES[map_template]


static func parse_template(text: String, fallback: Template) -> Template:
	var index: int = TEMPLATE_NAMES.find(text)
	return fallback if index < 0 else index as Template


## "128" -> (128, 128); "96x160" -> (96, 160); invalid -> (0, 0).
static func parse_size(text: String) -> Vector2i:
	var parts: PackedStringArray = text.to_lower().split("x")
	if parts.size() == 1 and parts[0].is_valid_int():
		return Vector2i(parts[0].to_int(), parts[0].to_int())
	if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		return Vector2i(parts[0].to_int(), parts[1].to_int())
	return Vector2i.ZERO
