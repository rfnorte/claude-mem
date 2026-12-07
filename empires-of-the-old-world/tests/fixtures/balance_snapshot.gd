class_name BalanceSnapshot
extends RefCounted
## Balance regression (F6, TESTING_STRATEGY §6): every number a player gets
## from the data, per civilization (none + the four) and per state (base, and
## everything its tree allows researched), plus deterministic economy, training
## and battle outcomes per civilization. The golden copy lives in GOLDEN_PATH;
## a change to it must be deliberate: regenerate with
## `godot --headless --path . -s res://tests/tools/update_balance_snapshot.gd`
## and explain the difference in docs/GAME_BALANCE.md and the DEVELOPMENT_LOG.

const GOLDEN_PATH: String = "res://tests/fixtures/balance/balance_snapshot.json"
const FORMAT: int = 1
const NO_CIV: String = "none"
const PRECISION: float = 0.0001
const ECONOMY_TICKS: int = 2400
const BATTLE_BUDGET: int = 1200


static func build() -> Dictionary:
	var civs: Dictionary = {}
	var scenarios: Dictionary = {}
	var civ_ids: Array[StringName] = [&""]
	civ_ids.append_array(World.load_civ_defs().ids())
	for civ_id: StringName in civ_ids:
		var name: String = NO_CIV if civ_id.is_empty() else String(civ_id)
		civs[name] = {"base": _stats(civ_id, false), "complete": _stats(civ_id, true)}
		scenarios[name] = {"economy": _economy(civ_id), "battle": _battle(civ_id)}
	return {"format": FORMAT, "civilizations": civs, "scenarios": scenarios}


static func load_golden() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GOLDEN_PATH))
	return parsed if parsed is Dictionary else {}


static func to_text(snapshot: Dictionary) -> String:
	return JSON.stringify(snapshot, "\t", true) + "\n"


## Paths whose values differ between `expected` and `actual` ("path: old -> new").
static func differences(expected: Variant, actual: Variant, path: String = "") -> Array[String]:
	var found: Array[String] = []
	if expected is Dictionary and actual is Dictionary:
		var left: Dictionary = expected
		var right: Dictionary = actual
		var keys: Array = left.keys()
		for key: Variant in right.keys():
			if not left.has(key):
				keys.append(key)
		keys.sort()
		for key: Variant in keys:
			found.append_array(differences(left.get(key), right.get(key), "%s/%s" % [path, key]))
	elif (expected is float or expected is int) and (actual is float or actual is int):
		var old_value: float = expected
		var new_value: float = actual
		if absf(old_value - new_value) > PRECISION:
			found.append("%s: %s -> %s" % [path, expected, actual])
	elif expected != actual:
		found.append("%s: %s -> %s" % [path, expected, actual])
	return found


# --- Effective stats --------------------------------------------------------------------

static func _simulation(civ_id: StringName, complete: bool) -> MatchSimulation:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(48, 48))
	sim.world.set_civilization(CombatFixture.PLAYER, civ_id)
	if complete:
		_research_everything(sim.world, CombatFixture.PLAYER)
	return sim


static func _research_everything(world: World, player_id: int) -> void:
	var player: PlayerState = world.get_player(player_id)
	for age: int in range(PlayerState.FIRST_AGE, PlayerState.LAST_AGE + 1):
		for tech_id: StringName in world.tech_defs.ids():
			var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
			if def.age == age and TechTree.tech_visibility(world, player, def) == TechTree.OK:
				ResearchSystem.complete(world, player_id, tech_id)


static func _stats(civ_id: StringName, complete: bool) -> Dictionary:
	var world: World = _simulation(civ_id, complete).world
	var units: Dictionary = {}
	var buildings: Dictionary = {}
	var techs: Dictionary = {}
	for unit_id: StringName in world.unit_defs.ids():
		if TechTree.unit_status(world, CombatFixture.PLAYER, unit_id) != TechTree.OTHER_CIV:
			units[String(unit_id)] = _numbers(world.unit_def_for(CombatFixture.PLAYER, unit_id))
	for building_id: StringName in world.map.obstacle_defs.ids():
		var status: StringName = TechTree.building_status(world, CombatFixture.PLAYER, building_id)
		if status != TechTree.UNKNOWN and status != TechTree.OTHER_CIV:
			buildings[String(building_id)] = _numbers(world.building_def_for(CombatFixture.PLAYER, building_id))
	for tech_id: StringName in world.tech_defs.ids():
		var player: PlayerState = world.get_player(CombatFixture.PLAYER)
		var def: TechDef = world.tech_defs.get_by_id(tech_id) as TechDef
		if not complete and TechTree.tech_visibility(world, player, def) == TechTree.OK:
			techs[String(tech_id)] = _numbers(world.tech_def_for(CombatFixture.PLAYER, tech_id))
	var result: Dictionary = {"units": units, "buildings": buildings}
	if not complete:
		result["techs"] = techs
	else:
		result["researched"] = world.get_player(CombatFixture.PLAYER).researched.size()
		result["lines"] = _lines(world)
	return result


## Every number (int, float, dictionary of numbers) the def's script declares.
static func _numbers(def: Resource) -> Dictionary:
	var result: Dictionary = {}
	for property: Dictionary in def.get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var name: String = property["name"]
		var value: Variant = def.get(name)
		if value is int:
			result[name] = value
		elif value is float:
			var number: float = value
			result[name] = snappedf(number, PRECISION)
		elif value is Dictionary:
			var table: Dictionary = value
			var copy: Dictionary = {}
			for key: Variant in table:
				var entry: float = table[key]
				copy[str(key)] = snappedf(entry, PRECISION)
			result[name] = copy
	return result


static func _lines(world: World) -> Dictionary:
	var lines: Dictionary = {}
	var stats: PlayerStats = world.stats_of(CombatFixture.PLAYER)
	for unit_id: StringName in world.unit_defs.ids():
		var def: UnitDef = world.unit_defs.get_by_id(unit_id) as UnitDef
		if def.line.is_empty() and def.tags.has(&"military") and def.civ.is_empty():
			lines[String(unit_id)] = String(stats.current_unit(unit_id))
	return lines


# --- Scenarios ----------------------------------------------------------------------------

## Three villagers each on wood, gold and a field next to a village hall for
## ECONOMY_TICKS, and the training times of a villager and a levy.
static func _economy(civ_id: StringName) -> Dictionary:
	var sim: MatchSimulation = _simulation(civ_id, false)
	var world: World = sim.world
	CombatFixture.building(sim, CombatFixture.TOWN_CENTER, CombatFixture.PLAYER, Vector2i(10, 10))
	CombatFixture.building(sim, CombatFixture.HOUSE, CombatFixture.PLAYER, Vector2i(30, 30))
	CombatFixture.building(sim, CombatFixture.HOUSE, CombatFixture.PLAYER, Vector2i(33, 30))
	var farm: Building = CombatFixture.building(sim, &"building.farm", CombatFixture.PLAYER, Vector2i(14, 10))
	var mine: int = world.map.place_obstacle(EconomyFixture.GOLD_MINE, Vector2i(10, 15))
	var tree: int = world.map.place_obstacle(EconomyFixture.TREE, Vector2i(6, 10))
	for i: int in 4:
		world.map.place_obstacle(EconomyFixture.TREE, Vector2i(5, 11 + i))
	var jobs: Array[int] = [tree, mine, farm.id]
	for job: int in jobs.size():
		var cells: Array[Vector2i] = []
		for i: int in 3:
			cells.append(Vector2i(20 + i, 20 + job * 2))
		var ids: PackedInt32Array = EconomyFixture.villagers(sim, cells)
		sim.submit(GatherCommand.new(CombatFixture.PLAYER, ids, jobs[job]))
	sim.step(ECONOMY_TICKS)
	var result: Dictionary = {}
	for resource_type: String in ["food", "wood", "gold"]:
		var gathered: float = world.stats.get(StringName("gathered_" + resource_type), 0.0)
		result["gathered_" + resource_type] = roundi(gathered)
	result["villager_ticks"] = Building.ticks_to_train(world.unit_def_for(CombatFixture.PLAYER, CombatFixture.VILLAGER))
	result["militia_ticks"] = Building.ticks_to_train(world.unit_def_for(CombatFixture.PLAYER, CombatFixture.MILITIA))
	return result


## The civilization's unique unit (levies for no civilization) against
## knights of a player without civilization, same budget.
static func _battle(civ_id: StringName) -> Dictionary:
	var sim: MatchSimulation = _simulation(civ_id, false)
	var unit_id: StringName = CombatFixture.MILITIA
	if not civ_id.is_empty():
		unit_id = (sim.world.civ_defs.get_by_id(civ_id) as CivilizationDef).unique_units[0]
	var own: int = CombatFixture.count_for(sim, unit_id, BATTLE_BUDGET)
	var enemy: int = CombatFixture.count_for(sim, CombatFixture.KNIGHT, BATTLE_BUDGET)
	CombatFixture.army(sim, unit_id, CombatFixture.PLAYER, Vector2i(8, 10), own)
	CombatFixture.army(sim, CombatFixture.KNIGHT, CombatFixture.ENEMY, Vector2i(20, 10), enemy, 5, true)
	CombatFixture.engage(sim)
	CombatFixture.battle(sim)
	return {"unit": String(unit_id), "own": own, "enemy": enemy, "ticks": sim.world.tick_count,
		"own_left": CombatFixture.alive(sim, CombatFixture.PLAYER), "enemy_left": CombatFixture.alive(sim, CombatFixture.ENEMY),
		"own_hp": _hp_left(sim.world, CombatFixture.PLAYER), "enemy_hp": _hp_left(sim.world, CombatFixture.ENEMY)}


static func _hp_left(world: World, owner_id: int) -> int:
	var total: int = 0
	for entity: Entity in world.get_entities():
		total += entity.hp if entity.owner == owner_id else 0
	return total
