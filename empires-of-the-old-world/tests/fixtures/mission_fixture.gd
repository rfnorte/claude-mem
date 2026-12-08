class_name MissionFixture
extends RefCounted
## Missions built in code for the F9 tests of the Campaign module: a small
## open map, the player (1) and a side without AI (2), two areas and helpers
## to write conditions, actions, triggers and objectives in one line, and to
## run a mission on a plain MatchSimulation (MissionRunner as tick step 11).

const PLAYER: int = 1
const ENEMY: int = 2
const SIZE: Vector2i = Vector2i(32, 32)


static func legend() -> MapLegendDef:
	var def: MapLegendDef = MapLegendDef.new()
	def.id = &"legend.test"
	def.symbols = [".", "~", "t", "g"]
	def.terrains = [&"terrain.grass", &"terrain.water", &"terrain.grass", &"terrain.grass"]
	def.objects = [&"", &"", &"obstacle.tree", &"obstacle.gold_mine"]
	return def


static func map_def(size: Vector2i = SIZE) -> MissionMapDef:
	var def: MissionMapDef = MissionMapDef.new()
	def.id = &"map.test"
	def.legend = legend()
	var rows: PackedStringArray = []
	for y: int in size.y:
		var row: String = ".".repeat(size.x)
		if y == 1:
			row = "t" + row.substr(1)
		if y == size.y - 3:
			row = row.substr(0, size.x - 3) + "g.."
		rows.append(row)
	def.rows = rows
	return def


static func mission() -> MissionDef:
	var def: MissionDef = MissionDef.new()
	def.id = &"mission.test"
	def.title_key = "T"
	def.place_key = "P"
	def.date_key = "D"
	def.briefing_key = "B"
	def.epilogue_key = "E"
	def.map = map_def()
	def.players = [player(PLAYER, &"civ.byzantine"), player(ENEMY, &"civ.viking")]
	def.areas = [area(&"home", Rect2i(2, 2, 6, 6)), area(&"gate", Rect2i(20, 20, 6, 6))]
	def.start_area = &"home"
	return def


static func player(id: int, civ: StringName, ai: StringName = MissionPlayerDef.AI_NONE) -> MissionPlayerDef:
	var def: MissionPlayerDef = MissionPlayerDef.new()
	def.id = id
	def.civ = civ
	def.ai = ai
	def.name_key = "N"
	def.age = PlayerState.LAST_AGE
	return def


static func area(id: StringName, rect: Rect2i) -> MissionAreaDef:
	var def: MissionAreaDef = MissionAreaDef.new()
	def.id = id
	def.rect = rect
	return def


static func cond(kind: StringName, target: StringName = &"", value: float = 1.0, player_id: int = PLAYER,
		area_id: StringName = &"", comparison: StringName = &">=") -> ConditionDef:
	var def: ConditionDef = ConditionDef.new()
	def.kind = kind
	def.target = target
	def.value = value
	def.player = player_id
	def.area = area_id
	def.compare = comparison
	return def


static func act(kind: StringName, target: StringName = &"", value: float = 0.0, player_id: int = PLAYER,
		area_id: StringName = &"", tag: StringName = &"", text_key: String = "") -> ActionDef:
	var def: ActionDef = ActionDef.new()
	def.kind = kind
	def.target = target
	def.value = value
	def.player = player_id
	def.area = area_id
	def.tag = tag
	def.text_key = text_key
	return def


static func trigger(id: StringName, conditions: Array[ConditionDef], actions: Array[ActionDef], delay: float = 0.0,
		repeatable: bool = false) -> TriggerDef:
	var def: TriggerDef = TriggerDef.new()
	def.id = id
	def.conditions = conditions
	def.actions = actions
	def.delay = delay
	def.repeatable = repeatable
	return def


static func objective(id: StringName, primary: bool, complete: Array[ConditionDef], fail: Array[ConditionDef] = [],
		visible: bool = true) -> ObjectiveDef:
	var def: ObjectiveDef = ObjectiveDef.new()
	def.id = id
	def.primary = primary
	def.text_key = "O"
	def.complete = complete
	def.fail = fail
	def.visible = visible
	return def


## Open-map match with players 1 and 2 (last age), a villager of the player at
## (4, 4) and `mission` running at `difficulty` as the last system of the tick.
static func run(def: MissionDef, difficulty: int = 1) -> MatchSimulation:
	var sim: MatchSimulation = CombatFixture.simulation(SIZE)
	CombatFixture.unit(sim, &"unit.villager", PLAYER, Vector2i(4, 4))
	sim.set_mission(MissionRunner.new(def, difficulty, sim.submit))
	return sim


static func events_of(sim: MatchSimulation, type: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in sim.world.drain_events():
		if event["type"] == type:
			found.append(event)
	return found
