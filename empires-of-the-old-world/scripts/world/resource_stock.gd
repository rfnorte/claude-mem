class_name ResourceStock
extends RefCounted
## A player's stockpile of the four resources (ECONOMY.md §2). Integer amounts;
## every operation validates first and then applies, so a failed call changes
## nothing and an amount can never become negative.

const FOOD: StringName = &"food"
const WOOD: StringName = &"wood"
const STONE: StringName = &"stone"
const GOLD: StringName = &"gold"
const TYPES: Array[StringName] = [FOOD, WOOD, STONE, GOLD]

var limit: int = 999999

var _amounts: Dictionary[StringName, int] = {FOOD: 0, WOOD: 0, STONE: 0, GOLD: 0}


static func is_type(resource_type: StringName) -> bool:
	return TYPES.has(resource_type)


## True when every entry names a resource and is not negative.
static func is_valid_cost(cost: Dictionary[StringName, int]) -> bool:
	for resource_type: StringName in cost:
		if not is_type(resource_type) or cost[resource_type] < 0:
			return false
	return true


## A cost as JSON-compatible data (resource name -> amount).
static func amounts_to_dict(cost: Dictionary) -> Dictionary:
	var data: Dictionary = {}
	for resource_type: Variant in cost:
		data[str(resource_type)] = cost[resource_type]
	return data


## A cost read back from amounts_to_dict; unknown resources and negative amounts are dropped.
static func amounts_from_dict(data: Dictionary) -> Dictionary[StringName, int]:
	var cost: Dictionary[StringName, int] = {}
	for key: Variant in data:
		var resource_type: StringName = StringName(str(key))
		var value: Variant = data[key]
		if is_type(resource_type) and (value is int or value is float):
			var number: float = value
			if number >= 0.0:
				cost[resource_type] = int(number)
	return cost


func amount(resource_type: StringName) -> int:
	return _amounts.get(resource_type, 0)


func total() -> int:
	var sum: int = 0
	for resource_type: StringName in TYPES:
		sum += _amounts[resource_type]
	return sum


## Adds `value` (>= 0) of a resource; false (nothing changes) when invalid or over the limit.
func add(resource_type: StringName, value: int) -> bool:
	if not is_type(resource_type) or value < 0 or _amounts[resource_type] > limit - value:
		return false
	_amounts[resource_type] += value
	return true


func can_afford(cost: Dictionary[StringName, int]) -> bool:
	if not is_valid_cost(cost):
		return false
	for resource_type: StringName in cost:
		if _amounts[resource_type] < cost[resource_type]:
			return false
	return true


## Pays the whole cost or nothing.
func spend(cost: Dictionary[StringName, int]) -> bool:
	if not can_afford(cost):
		return false
	for resource_type: StringName in cost:
		_amounts[resource_type] -= cost[resource_type]
	return true


## Adds every entry of `amounts` or nothing (refunds).
func add_all(amounts: Dictionary[StringName, int]) -> bool:
	if not is_valid_cost(amounts):
		return false
	for resource_type: StringName in amounts:
		if _amounts[resource_type] > limit - amounts[resource_type]:
			return false
	for resource_type: StringName in amounts:
		_amounts[resource_type] += amounts[resource_type]
	return true


func to_dict() -> Dictionary:
	var data: Dictionary = {}
	for resource_type: StringName in TYPES:
		data[String(resource_type)] = _amounts[resource_type]
	return data


## Null when an amount is negative or not an integer.
static func from_dict(data: Dictionary) -> ResourceStock:
	var restored: ResourceStock = ResourceStock.new()
	for resource_type: StringName in TYPES:
		var value: Variant = data.get(String(resource_type), 0)
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			return null
		var number: float = value
		if number < 0.0 or number != floorf(number):
			return null
		restored._amounts[resource_type] = int(number)
	return restored
