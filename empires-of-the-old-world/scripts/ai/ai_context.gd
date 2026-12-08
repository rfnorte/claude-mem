class_name AIContext
extends RefCounted
## What the managers of one AI share (AI.md §2): the world they read, the
## profile, the census and knowledge of this decision, the command budget and
## the only way out — `issue`, which spends budget, submits the Command to the
## simulation queue and logs the reason. Managers never touch the World.

const LOG_LIMIT: int = 80

var world: World
var player_id: int
var profile: AIProfileDef
var budget: AICommandBudget
var knowledge: AIKnowledge
var census: AICensus = AICensus.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Current strategic state (AIStrategy.State).
var state: int = AIStrategy.State.DEVELOPMENT
## Resources the top purchases still lack (adaptive gathering): cleared once the
## economy has used it each decision, then filled by the army and the builder.
var shortfall: Dictionary[StringName, int] = {}
## Food sources missing: set by AIEconomy when idle farmers found no farm.
var farms_wanted: int = 0
## Resources already promised by commands of this decision (not yet executed).
var committed: Dictionary[StringName, int] = {}
## Commands issued and skipped for lack of budget (metrics).
var commands_issued: int = 0
var commands_skipped: int = 0
## Most recent decisions with their reasons ("[mm:ss] text").
var decisions: PackedStringArray = PackedStringArray()

var _submit: Callable


func _init(match_world: World, owner_id: int, ai_profile: AIProfileDef, submit: Callable) -> void:
	world = match_world
	player_id = owner_id
	profile = ai_profile
	_submit = submit
	budget = AICommandBudget.new(profile.actions_per_minute, SimClock.TICK_SECONDS)
	knowledge = AIKnowledge.new(owner_id, world.map.get_size())


func player() -> PlayerState:
	return world.get_player(player_id)


func seconds() -> float:
	return world.tick_count * SimClock.TICK_SECONDS


## Sends `command` if the budget allows; logs `reason` when given.
func issue(command: Command, reason: String = "") -> bool:
	if not budget.spend():
		commands_skipped += 1
		return false
	_submit.call(command)
	commands_issued += 1
	if not reason.is_empty():
		note(reason)
	return true


func note(text: String) -> void:
	var total: int = floori(seconds())
	decisions.append("[%02d:%02d] %s" % [total / 60, total % 60, text])
	if decisions.size() > LOG_LIMIT:
		decisions.remove_at(0)


## Affordable with what this decision has not promised yet.
func can_afford(cost: Dictionary[StringName, int]) -> bool:
	var stock: ResourceStock = player().stock
	for resource_type: StringName in cost:
		if stock.amount(resource_type) - committed.get(resource_type, 0) < cost[resource_type]:
			return false
	return true


## Issues a command that spends `cost` when it is affordable and in budget.
func buy(command: Command, cost: Dictionary[StringName, int], reason: String = "") -> bool:
	if not can_afford(cost) or not issue(command, reason):
		return false
	for resource_type: StringName in cost:
		committed[resource_type] = committed.get(resource_type, 0) + cost[resource_type]
	return true


## Adds what `cost` lacks beyond the stock to the shortfall.
func add_shortfall(cost: Dictionary[StringName, int]) -> void:
	var stock: ResourceStock = player().stock
	for resource_type: StringName in cost:
		var missing: int = cost[resource_type] - stock.amount(resource_type)
		if missing > 0:
			shortfall[resource_type] = shortfall.get(resource_type, 0) + missing


func unit_cost(unit_id: StringName) -> Dictionary[StringName, int]:
	var def: UnitDef = world.unit_def_for(player_id, unit_id)
	return def.cost if def != null else {}


func building_cost(building_id: StringName) -> Dictionary[StringName, int]:
	var def: BuildingDef = world.building_def_for(player_id, building_id)
	return def.cost if def != null else {}


func tech_cost(tech_id: StringName) -> Dictionary[StringName, int]:
	var def: TechDef = world.tech_def_for(player_id, tech_id)
	return def.cost if def != null else {}
