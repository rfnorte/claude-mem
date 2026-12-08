extends RefCounted
## Authoring helpers for the campaign content (F9): one-line constructors for
## the defs of a mission and a canvas to draw its map in ASCII. Used only by
## the campaign sources in this folder and generate_campaigns.gd; the game
## reads the .tres files they produce (data/campaigns, data/codex).

const LEGEND_PATH: String = "res://data/campaigns/campaign_legend.tres"
## Symbol -> [terrain, object] of every campaign map.
const LEGEND: Array[Array] = [
	[".", &"terrain.grass", &""], [",", &"terrain.dirt", &""], [":", &"terrain.sand", &""],
	["~", &"terrain.water", &""], ["^", &"terrain.mountain", &""], ["f", &"terrain.forest", &""],
	["T", &"terrain.grass", &"obstacle.tree"], ["F", &"terrain.forest", &"obstacle.tree"],
	["G", &"terrain.grass", &"obstacle.gold_mine"], ["S", &"terrain.grass", &"obstacle.stone_mine"],
	["r", &"terrain.grass", &"obstacle.rock"], ["B", &"terrain.dirt", &"obstacle.boulder"],
]

static var _legend: MapLegendDef = null


static func legend() -> MapLegendDef:
	if _legend == null:
		_legend = MapLegendDef.new()
		_legend.id = &"legend.campaign"
		for entry: Array in LEGEND:
			_legend.symbols.append(str(entry[0]))
			_legend.terrains.append(entry[1] as StringName)
			_legend.objects.append(entry[2] as StringName)
	return _legend


## A map drawn character by character; `rows()` gives the MissionMapDef rows.
class Canvas:
	var size: Vector2i
	var _cells: Array[PackedStringArray] = []
	var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

	func _init(map_size: Vector2i, fill: String = ".", rng_seed: int = 1) -> void:
		size = map_size
		_rng.seed = rng_seed
		for y: int in size.y:
			var row: PackedStringArray = []
			for x: int in size.x:
				row.append(fill)
			_cells.append(row)

	func put(x: int, y: int, symbol: String) -> void:
		if x >= 0 and y >= 0 and x < size.x and y < size.y:
			_cells[y][x] = symbol

	func get_at(x: int, y: int) -> String:
		return _cells[y][x]

	func rect(x: int, y: int, w: int, h: int, symbol: String) -> void:
		for cy: int in range(y, y + h):
			for cx: int in range(x, x + w):
				put(cx, cy, symbol)

	func ellipse(centre: Vector2, radii: Vector2, symbol: String) -> void:
		for cy: int in size.y:
			for cx: int in size.x:
				if ((Vector2(cx, cy) - centre) / radii).length_squared() <= 1.0:
					put(cx, cy, symbol)

	## A line `width` cells wide through the points, in order (roads, rivers, ridges).
	func path(points: PackedVector2Array, symbol: String, width: int = 1) -> void:
		for index: int in range(1, points.size()):
			var from: Vector2 = points[index - 1]
			var to: Vector2 = points[index]
			var steps: int = ceili(from.distance_to(to)) * 2
			for step: int in steps + 1:
				var at: Vector2 = from.lerp(to, step / float(maxi(steps, 1)))
				rect(roundi(at.x) - width / 2, roundi(at.y) - width / 2, width, width, symbol)

	## Trees on `density` of the cells of the rect that hold `on` (one free cell around none needed: trees are 1×1).
	func scatter(x: int, y: int, w: int, h: int, symbol: String, density: float, on: String = ".") -> void:
		for cy: int in range(y, y + h):
			for cx: int in range(x, x + w):
				if cx < size.x and cy < size.y and cx >= 0 and cy >= 0 and _cells[cy][cx] == on \
						and _rng.randf() < density:
					_cells[cy][cx] = symbol

	## An object of `footprint` cells at (x, y): its origin symbol, the rest `ground`.
	func object(x: int, y: int, symbol: String, footprint: Vector2i, ground: String = ".") -> void:
		rect(x, y, footprint.x, footprint.y, ground)
		put(x, y, symbol)

	func rows() -> PackedStringArray:
		var out: PackedStringArray = []
		for row: PackedStringArray in _cells:
			out.append("".join(row))
		return out


static func map_def(id: StringName, canvas: Canvas) -> MissionMapDef:
	var def: MissionMapDef = MissionMapDef.new()
	def.id = id
	def.legend = legend()
	def.rows = canvas.rows()
	return def


static func player(id: int, civ: StringName, name_key: String, ai: StringName, age: int, stock: Array = [0, 0, 0, 0]) -> MissionPlayerDef:
	var def: MissionPlayerDef = MissionPlayerDef.new()
	def.id = id
	def.civ = civ
	def.name_key = name_key
	def.ai = ai
	def.age = age
	def.food = stock[0]
	def.wood = stock[1]
	def.stone = stock[2]
	def.gold = stock[3]
	return def


static func place(def_id: StringName, owner: int, cell: Vector2i, count: int = 1, tag: StringName = &"") -> MissionPlacementDef:
	var def: MissionPlacementDef = MissionPlacementDef.new()
	def.def_id = def_id
	def.owner = owner
	def.cell = cell
	def.count = count
	def.tag = tag
	return def


static func area(id: StringName, rect: Rect2i) -> MissionAreaDef:
	var def: MissionAreaDef = MissionAreaDef.new()
	def.id = id
	def.rect = rect
	return def


static func cond(kind: StringName, target: StringName = &"", value: float = 1.0, comparison: StringName = &">=",
		area_id: StringName = &"", player_id: int = 1) -> ConditionDef:
	var def: ConditionDef = ConditionDef.new()
	def.kind = kind
	def.target = target
	def.value = value
	def.compare = comparison
	def.area = area_id
	def.player = player_id
	return def


static func act(kind: StringName, target: StringName = &"", value: float = 0.0, player_id: int = 1,
		area_id: StringName = &"", tag: StringName = &"", text_key: String = "", scaled: bool = false) -> ActionDef:
	var def: ActionDef = ActionDef.new()
	def.kind = kind
	def.target = target
	def.value = value
	def.player = player_id
	def.area = area_id
	def.tag = tag
	def.text_key = text_key
	def.scaled = scaled
	return def


static func trigger(id: StringName, conditions: Array[ConditionDef], actions: Array[ActionDef], delay: float = 0.0,
		repeatable: bool = false, cooldown: float = 1.0) -> TriggerDef:
	var def: TriggerDef = TriggerDef.new()
	def.id = id
	def.conditions = conditions
	def.actions = actions
	def.delay = delay
	def.repeatable = repeatable
	def.cooldown = cooldown
	return def


static func objective(id: StringName, primary: bool, text_key: String, complete: Array[ConditionDef],
		fail: Array[ConditionDef] = [], visible: bool = true) -> ObjectiveDef:
	var def: ObjectiveDef = ObjectiveDef.new()
	def.id = id
	def.primary = primary
	def.text_key = text_key
	def.complete = complete
	def.fail = fail
	def.visible = visible
	return def


## `lines`: [[speaker id (empty: narrator), text key], ...].
static func dialogue(id: StringName, pause: bool, lines: Array) -> DialogueDef:
	var def: DialogueDef = DialogueDef.new()
	def.id = id
	def.pause = pause
	for raw: Variant in lines:
		var pair: Array = raw
		var line: DialogueLineDef = DialogueLineDef.new()
		line.speaker = StringName(str(pair[0]))
		line.text_key = str(pair[1])
		def.lines.append(line)
	return def


## `look`: portrait fields (skin, hair, beard, headgear, garment, trim, aged).
static func person(id: StringName, key: String, status: HistoryNoteDef.Status, unit_tag: StringName, look: Dictionary) -> CharacterDef:
	var def: CharacterDef = CharacterDef.new()
	def.id = id
	def.name_key = key + "_NAME"
	def.role_key = key + "_ROLE"
	def.bio_key = key + "_BIO"
	def.status = status
	def.unit_tag = unit_tag
	for field: String in look:
		def.set(field, look[field])
	return def


static func note(id: StringName, key: String, status: HistoryNoteDef.Status, has_source: bool = true) -> HistoryNoteDef:
	var def: HistoryNoteDef = HistoryNoteDef.new()
	def.id = id
	def.status = status
	def.title_key = key + "_TITLE"
	def.date_key = key + "_DATE"
	def.text_key = key + "_TEXT"
	def.source_key = key + "_SOURCE" if has_source else ""
	return def


static func codex(id: StringName, civ: StringName, key: String, status: HistoryNoteDef.Status) -> CodexEntryDef:
	var def: CodexEntryDef = CodexEntryDef.new()
	def.id = id
	def.civ = civ
	def.status = status
	def.title_key = key + "_TITLE"
	def.body_key = key + "_BODY"
	def.source_key = key + "_SOURCE"
	return def


static func chapter(id: StringName, key: String, position: Vector2, missions: Array[MissionDef] = []) -> ChapterDef:
	var def: ChapterDef = ChapterDef.new()
	def.id = id
	def.title_key = key + "_TITLE"
	def.date_key = key + "_DATE"
	def.summary_key = key + "_SUMMARY"
	def.map_position = position
	def.missions = missions
	return def


static func mission(id: StringName, key: String) -> MissionDef:
	var def: MissionDef = MissionDef.new()
	def.id = id
	def.title_key = key + "_TITLE"
	def.place_key = key + "_PLACE"
	def.date_key = key + "_DATE"
	def.briefing_key = key + "_BRIEFING"
	def.epilogue_key = key + "_EPILOGUE"
	return def


static func campaign(id: StringName, civ: StringName, order: int, key: String, map_seed: int, land: float) -> CampaignDef:
	var def: CampaignDef = CampaignDef.new()
	def.id = id
	def.civ = civ
	def.order = order
	def.title_key = key + "_TITLE"
	def.protagonist_key = key + "_PROTAGONIST"
	def.date_key = key + "_DATE"
	def.intro_key = key + "_INTRO"
	def.map_seed = map_seed
	def.map_land = land
	return def
