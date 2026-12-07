class_name PlayerState
extends RefCounted
## Per-player state (ECONOMY.md §2, CIVILIZATIONS.md §2): the stockpile, the
## population counters, the civilization, the age reached and the technologies
## researched (in completion order). Population is derived from units and
## buildings each tick (PopulationSystem) and saved only for convenience; the
## effective defs (`stats`) are derived from civ + researched and not saved.

const FIRST_AGE: int = 1
const LAST_AGE: int = 4

var id: int
var stock: ResourceStock = ResourceStock.new()
var population_used: int = 0
var population_cap: int = 0
## Civilization def id; empty = none (tests, older saves): no bonuses, shared tree.
var civ: StringName = &""
var age: int = FIRST_AGE
var researched: Array[StringName] = []
## Effective defs (set and rebuilt by World.refresh_player).
var stats: PlayerStats = null


func _init(player_id: int) -> void:
	id = player_id


func population_room() -> int:
	return maxi(population_cap - population_used, 0)


func has_researched(tech_id: StringName) -> bool:
	return researched.has(tech_id)


func to_dict() -> Dictionary:
	var researched_list: Array[String] = []
	for tech_id: StringName in researched:
		researched_list.append(String(tech_id))
	return {"id": id, "stock": stock.to_dict(), "population_used": population_used, "population_cap": population_cap,
		"civ": String(civ), "age": age, "researched": researched_list}


## v3 data has no civilization part: no civilization, first age, nothing
## researched (WorldCodec then moves pre-v4 players to the last age).
static func from_dict(data: Dictionary) -> PlayerState:
	var player_id: int = data.get("id", -1)
	var stock_data: Dictionary = data.get("stock", {})
	var restored_stock: ResourceStock = ResourceStock.from_dict(stock_data)
	var age_value: int = data.get("age", FIRST_AGE)
	if player_id < 0 or restored_stock == null or age_value < FIRST_AGE or age_value > LAST_AGE:
		return null
	var player: PlayerState = PlayerState.new(player_id)
	player.stock = restored_stock
	var used: int = data.get("population_used", 0)
	var cap: int = data.get("population_cap", 0)
	player.population_used = maxi(used, 0)
	player.population_cap = maxi(cap, 0)
	player.civ = StringName(str(data.get("civ", "")))
	player.age = age_value
	for entry: Variant in data.get("researched", []):
		var tech_id: StringName = StringName(str(entry))
		if player.researched.has(tech_id):
			return null
		player.researched.append(tech_id)
	return player
