class_name QAInvariants
extends RefCounted
## F11 world invariants checked while a long session plays (TESTING_STRATEGY
## §soak, docs/qa): resources, units, buildings, stuck units, AI activity and
## the Conquest outcome. `check()` is called every few seconds of game time and
## returns the new findings; each kind of finding is reported once per object.

## A unit with an order that has not left its cell for this long is jammed
## (a notice: traffic in a narrow pass) and, for the longer time, stuck (a defect).
const CONGESTION_SECONDS: float = 30.0
const STUCK_SECONDS: float = 90.0
## An AI still in the match that sent no command for this long is quiet: a
## notice while it saves up (no idle worker), a defect (stalled) otherwise.
const AI_SILENT_SECONDS: float = 120.0
## Kinds reported for the QA log that do not fail a session.
const NOTICE_KINDS: Array[String] = ["congestion", "ai_silent"]
## Grace after a player loses everything before VictorySystem must have noticed.
const VICTORY_GRACE_TICKS: int = 60

## Kind -> count of findings, for the summary.
var counts: Dictionary[String, int] = {}

var _last_cell: Dictionary[int, Vector2i] = {}
var _still_since: Dictionary[int, int] = {}
var _reported: Dictionary[String, bool] = {}
var _ai_last_issued: Dictionary[int, int] = {}
var _ai_last_tick: Dictionary[int, int] = {}
var _assetless_since: Dictionary[int, int] = {}


## New findings since the last call (empty when all is well).
func check(sim: MatchSimulation) -> PackedStringArray:
	var found: PackedStringArray = []
	_check_players(sim.world, found)
	_check_units(sim.world, found)
	_check_buildings(sim.world, found)
	_check_ais(sim, found)
	_check_victory(sim, found)
	return found


## Defects found (notices excluded).
func total() -> int:
	var sum: int = 0
	for kind: String in counts:
		if not NOTICE_KINDS.has(kind):
			sum += counts[kind]
	return sum


## Notices found (see NOTICE_KINDS).
func notices() -> int:
	var sum: int = 0
	for kind: String in NOTICE_KINDS:
		sum += counts.get(kind, 0)
	return sum


func _report(found: PackedStringArray, kind: String, key: String, text: String) -> void:
	if _reported.has(kind + key):
		return
	_reported[kind + key] = true
	counts[kind] = counts.get(kind, 0) + 1
	found.append("%s: %s" % [kind, text])


func _check_players(world: World, found: PackedStringArray) -> void:
	for player_id: int in world.players:
		var player: PlayerState = world.players[player_id]
		for resource_type: StringName in ResourceStock.TYPES:
			var amount: int = player.stock.amount(resource_type)
			if amount < 0 or amount > player.stock.limit:
				_report(found, "resources", "%d%s" % [player_id, resource_type],
					"player %d has %d %s" % [player_id, amount, resource_type])
		if player.population_cap > world.rules.population_max or player.population_used < 0:
			_report(found, "population", str(player_id), "player %d population %d/%d" % [
				player_id, player.population_used, player.population_cap])


func _check_units(world: World, found: PackedStringArray) -> void:
	var alive: Dictionary[int, bool] = {}
	for entity: Entity in world.get_entities():
		alive[entity.id] = true
		var cell: Vector2i = entity.get_cell()
		if not world.map.in_bounds(cell) or not entity.position.is_finite():
			_report(found, "unit_out_of_map", str(entity.id), "%s #%d at %s" % [entity.def.id, entity.id, entity.position])
			continue
		if entity.hp <= 0 or entity.hp > entity.def.max_hp:
			_report(found, "unit_hp", str(entity.id), "%s #%d hp %d/%d" % [entity.def.id, entity.id, entity.hp, entity.def.max_hp])
		_track_stuck(world, entity, cell, found)
	for entity_id: int in _last_cell.keys():
		if not alive.has(entity_id):
			_last_cell.erase(entity_id)
			_still_since.erase(entity_id)


func _track_stuck(world: World, entity: Entity, cell: Vector2i, found: PackedStringArray) -> void:
	var moving: bool = entity.locomotion.is_active()
	if not moving or _last_cell.get(entity.id, Locomotion.NO_CELL) != cell:
		_last_cell[entity.id] = cell
		_still_since[entity.id] = world.tick_count
		return
	var still: float = (world.tick_count - _still_since[entity.id]) * SimClock.TICK_SECONDS
	if still >= CONGESTION_SECONDS:
		_report(found, "stuck_unit" if still >= STUCK_SECONDS else "congestion", "%d@%s" % [entity.id, cell], "P%d %s #%d at %s for %.0f s (to %s, state %s, blocked %d, repaths %d)" % [
			entity.owner, entity.def.id, entity.id, cell, still, entity.locomotion.destination,
			Entity.State.keys()[entity.state], entity.locomotion.blocked_ticks, entity.locomotion.repaths])


func _check_buildings(world: World, found: PackedStringArray) -> void:
	for building: Building in world.get_buildings():
		if building.hp() < 0 or building.progress < 0.0 or building.progress > 1.0001:
			_report(found, "building", str(building.id), "%s #%d hp %d progress %.2f" % [
				building.def.id, building.id, building.hp(), building.progress])
		if building.queue.size() > world.rules.production_queue_max:
			_report(found, "queue", str(building.id), "%s #%d queue %d" % [building.def.id, building.id, building.queue.size()])
	for source_id: int in world.harvested_sources():
		if world.resource_left(source_id) < 0:
			_report(found, "source", str(source_id), "source %d left %d" % [source_id, world.resource_left(source_id)])


func _check_ais(sim: MatchSimulation, found: PackedStringArray) -> void:
	for ai: AIPlayer in sim.ais:
		if sim.victory.is_defeated(ai.player_id) or sim.victory.has_ended():
			continue
		var tick: int = sim.world.tick_count
		if ai.ctx.commands_issued != _ai_last_issued.get(ai.player_id, -1):
			_ai_last_issued[ai.player_id] = ai.ctx.commands_issued
			_ai_last_tick[ai.player_id] = tick
		var silent: float = (tick - _ai_last_tick.get(ai.player_id, tick)) * SimClock.TICK_SECONDS
		if silent >= AI_SILENT_SECONDS:
			var idle: int = _idle_workers(sim.world, ai.player_id)
			_report(found, "ai_stalled" if idle > 0 else "ai_silent", "%d@%d" % [ai.player_id, _ai_last_tick[ai.player_id]],
				"P%d sent no command for %.0f s (%s · idle workers %d)" % [ai.player_id, silent, _ai_context(sim.world, ai), idle])


## What a quiet AI had at hand: last decision, stock and population.
func _ai_context(world: World, ai: AIPlayer) -> String:
	var player: PlayerState = world.get_player(ai.player_id)
	var stock: PackedStringArray = []
	for resource_type: StringName in ResourceStock.TYPES:
		stock.append("%s %d" % [resource_type, player.stock.amount(resource_type)])
	return "%s · %s · pop %d/%d" % [ai.describe(), ", ".join(stock), player.population_used, player.population_cap]


## Workers of `player_id` with no task and no order.
static func _idle_workers(world: World, player_id: int) -> int:
	var idle: int = 0
	for entity: Entity in world.get_entities():
		if entity.owner == player_id and entity.def.carry_capacity > 0 and entity.work.task == Work.Task.NONE \
				and not entity.locomotion.is_active():
			idle += 1
	return idle


## Conquest: a player that lost every asset must be out within the grace.
func _check_victory(sim: MatchSimulation, found: PackedStringArray) -> void:
	var holding: Dictionary[int, bool] = VictorySystem.assets_by_player(sim.world)
	for player_id: int in sim.world.players:
		if player_id <= 0 or holding.has(player_id) or sim.victory.is_defeated(player_id) or sim.victory.has_ended():
			_assetless_since.erase(player_id)
			continue
		var since: int = _assetless_since.get(player_id, sim.world.tick_count)
		_assetless_since[player_id] = since
		if sim.world.tick_count - since > VICTORY_GRACE_TICKS:
			_report(found, "victory", str(player_id), "player %d has nothing left but is not defeated" % player_id)
