class_name PlayerState
extends RefCounted
## Per-player economic state (ECONOMY.md §2): the stockpile and the population
## counters. Population is derived from units and buildings each tick
## (PopulationSystem) and saved only for convenience.

var id: int
var stock: ResourceStock = ResourceStock.new()
var population_used: int = 0
var population_cap: int = 0


func _init(player_id: int) -> void:
	id = player_id


func population_room() -> int:
	return maxi(population_cap - population_used, 0)


func to_dict() -> Dictionary:
	return {"id": id, "stock": stock.to_dict(), "population_used": population_used, "population_cap": population_cap}


static func from_dict(data: Dictionary) -> PlayerState:
	var player_id: int = data.get("id", -1)
	var stock_data: Dictionary = data.get("stock", {})
	var restored_stock: ResourceStock = ResourceStock.from_dict(stock_data)
	if player_id < 0 or restored_stock == null:
		return null
	var player: PlayerState = PlayerState.new(player_id)
	player.stock = restored_stock
	var used: int = data.get("population_used", 0)
	var cap: int = data.get("population_cap", 0)
	player.population_used = maxi(used, 0)
	player.population_cap = maxi(cap, 0)
	return player
