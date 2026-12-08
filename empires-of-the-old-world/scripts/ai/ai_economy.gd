class_name AIEconomy
extends RefCounted
## Villager management of an AI (AI.md §5): trains villagers up to the target
## of its age, sends idle ones to the resource that lacks gatherers most,
## staffs foundations nobody builds and, under attack, sends endangered
## villagers to safety (`run`, before the builder); moves gatherers between
## resources (`rebalance`, adaptive profiles, after the builder so routine
## moves never take the action budget a purchase needs).
## Sources come from what the AI has explored; animals only when in sight.

const VILLAGER: StringName = &"unit.villager"
const FARM: StringName = &"building.farm"
const RESOURCES: Array[StringName] = [&"food", &"wood", &"gold", &"stone"]
## Animals further than this (cells) from the base are not hunted.
const HUNT_RADIUS: int = 24
## Weight added to a resource the next purchase lacks (adaptive gathering).
const SHORTFALL_WEIGHT: float = 0.5
## A villager this close (cells) to an armed threat runs to a building.
const DANGER_RADIUS: float = 6.0
## A source two villagers gave up on (idle again with it not depleted) is
## skipped for this long (s): it is walled in, so sending more only spends
## the action budget.
const BLOCK_SECONDS: float = 120.0
const FAILURES_TO_BLOCK: int = 2
## Food gatherers missing before more farms are asked for (hysteresis).
const FARM_DEFICIT: int = 2
## Foundations staffed per decision.
const FOUNDATIONS_PER_THINK: int = 2
## Gatherers are moved between resources at most this often (s): the split
## follows the next purchase, which changes every decision, so a faster pace
## only swaps villagers back and forth and spends the action budget.
const REBALANCE_SECONDS: float = 10.0
## Moves are summed into one log line this often (s).
const MOVES_LOG_SECONDS: float = 60.0

var _gatherers: Dictionary[int, int] = {}
## Per decision: last source found per resource, and resources with none found.
var _cache: Dictionary[StringName, int] = {}
var _exhausted: Dictionary[StringName, bool] = {}
## Sources villagers failed to reach: object id -> tick until which they are
## skipped (kept after that: a second block forgets the site).
var _blocked: Dictionary[int, int] = {}
## Villager id -> source it was last sent to, and failures seen per source
## (not saved: after a load a failure is only detected one decision later).
var _sent: Dictionary[int, int] = {}
var _failures: Dictionary[int, int] = {}
## Moves since the last log line ("food -> wood" -> villagers); debug log only.
var _moves: Dictionary[String, int] = {}
var _moves_logged_at: float = 0.0


func run(ctx: AIContext) -> void:
	_gatherers = ResourceFinder.gatherer_counts(ctx.world)
	_cache.clear()
	_exhausted.clear()
	if ctx.state == AIStrategy.State.DEFENSE and ctx.profile.villagers_flee:
		_flee(ctx)
	_train_villager(ctx)
	_forget_reached(ctx)
	_staff_foundations(ctx)
	ctx.farms_wanted = 0
	_assign_idle(ctx)
	_want_farms(ctx)


## Gatherers wanted per resource for the current villagers.
func desired_split(ctx: AIContext) -> Dictionary[StringName, int]:
	var war: bool = ctx.state in [AIStrategy.State.MILITARY_PREP, AIStrategy.State.ATTACK, AIStrategy.State.DEFENSE]
	var weights: Dictionary[StringName, float] = (ctx.profile.war_gather_weights if war else ctx.profile.gather_weights).duplicate()
	if ctx.profile.adaptive_gathering and not ctx.shortfall.is_empty():
		var missing: float = 0.0
		for resource_type: StringName in ctx.shortfall:
			missing += ctx.shortfall[resource_type]
		for resource_type: StringName in ctx.shortfall:
			weights[resource_type] = weights.get(resource_type, 0.0) + SHORTFALL_WEIGHT * ctx.shortfall[resource_type] / missing
	var total: float = 0.0
	for resource_type: StringName in RESOURCES:
		total += weights.get(resource_type, 0.0)
	var workers: int = ctx.census.villagers.size() - ctx.census.builders
	var split: Dictionary[StringName, int] = {}
	for resource_type: StringName in RESOURCES:
		var weight: float = weights.get(resource_type, 0.0)
		split[resource_type] = roundi(workers * weight / maxf(total, 0.001))
	return split


func _train_villager(ctx: AIContext) -> void:
	var centre: Building = ctx.census.town_center
	var player: PlayerState = ctx.player()
	if centre == null or player.population_room() <= 0:
		return
	if ctx.census.unit_total(VILLAGER) >= ctx.profile.villager_target(player.age):
		return
	for item: StringName in centre.queue:
		if item != VILLAGER:
			return  # an age or technology is in the shared queue: do not pay for units stuck behind it
	if centre.queue.size() >= (2 if ctx.profile.planning_depth >= 3 else 1):
		return
	var cost: Dictionary[StringName, int] = ctx.unit_cost(VILLAGER)
	if _saving_for_age(ctx, cost):
		return
	ctx.buy(TrainUnitCommand.new(ctx.player_id, centre.id, VILLAGER), cost)


## A planning profile stops villagers while it saves for the next age with
## what they cost (the last decision's shortfall); others keep training.
func _saving_for_age(ctx: AIContext, cost: Dictionary[StringName, int]) -> bool:
	if ctx.state != AIStrategy.State.EXPANSION or not ctx.profile.saves_for_priority:
		return false
	for resource_type: StringName in cost:
		if ctx.shortfall.has(resource_type):
			return true
	return false


func _staff_foundations(ctx: AIContext) -> void:
	var staffed: int = 0
	for building: Building in ctx.census.unattended:
		if staffed >= FOUNDATIONS_PER_THINK or not ctx.budget.can_spend():
			return
		var workers: PackedInt32Array = ctx.census.take_workers(building.centre(), ctx.profile.builders_per_building)
		if workers.is_empty():
			return
		if ctx.issue(BuildCommand.new(ctx.player_id, workers, building.id),
				"build %s with %d villagers" % [building.def.id, workers.size()]):
			staffed += 1


func _assign_idle(ctx: AIContext) -> void:
	if ctx.census.idle_villagers.is_empty():
		return
	var split: Dictionary[StringName, int] = desired_split(ctx)
	var current: Dictionary[StringName, int] = {}
	for resource_type: StringName in RESOURCES:
		current[resource_type] = ctx.census.gatherer_count(resource_type)
	var dangers: PackedVector2Array = _armed_threats(ctx)
	for villager: Entity in ctx.census.idle_villagers:
		_note_failure(ctx, villager.id)
		if not ctx.budget.can_spend():
			return
		if _wounded(villager) and _in_danger(villager.position, dangers, DANGER_RADIUS * 2.0):
			continue  # sheltering: back to work once the threat is gone
		var order: Array[StringName] = RESOURCES.duplicate()
		order.sort_custom(func(a: StringName, b: StringName) -> bool:
			return split[a] - current[a] > split[b] - current[b])
		for resource_type: StringName in order:
			if split[resource_type] <= 0 and resource_type == &"stone":
				continue
			if _send_to(ctx, PackedInt32Array([villager.id]), resource_type):
				current[resource_type] += 1
				break


## Moves gatherers from the most over-staffed resource to the most lacking
## one, once every REBALANCE_SECONDS (the decision count gives the pace, so it
## needs no saved state).
func rebalance(ctx: AIContext) -> void:
	if not ctx.profile.adaptive_gathering or ctx.profile.rebalance_per_think <= 0:
		return
	var think_ticks: int = ctx.profile.think_ticks(SimClock.TICK_SECONDS)
	var every: int = maxi(1, ceili(REBALANCE_SECONDS / (think_ticks * SimClock.TICK_SECONDS)))
	if (ctx.world.tick_count / think_ticks) % every != 0:
		return
	_rebalance_once(ctx)
	if ctx.seconds() - _moves_logged_at >= MOVES_LOG_SECONDS and not _moves.is_empty():
		ctx.note("gatherers moved in the last minute: %s" % _moves)
		_moves.clear()
		_moves_logged_at = ctx.seconds()


func _rebalance_once(ctx: AIContext) -> void:
	var split: Dictionary[StringName, int] = desired_split(ctx)
	var surplus_type: StringName = &""
	var deficit_type: StringName = &""
	var surplus: int = 1
	var deficit: int = 1
	for resource_type: StringName in RESOURCES:
		var gap: int = ctx.census.gatherer_count(resource_type) - split[resource_type]
		if gap > surplus:
			surplus = gap
			surplus_type = resource_type
		elif -gap > deficit:
			deficit = -gap
			deficit_type = resource_type
	if surplus_type == &"" or deficit_type == &"":
		return
	if _find_source(ctx, deficit_type) == 0 and (deficit_type != &"food" or _nearest_animal(ctx) == 0):
		return  # nowhere to send them (no free farm yet): the builder adds one
	var moved: PackedInt32Array = PackedInt32Array()
	for entity: Entity in ctx.census.gatherers[surplus_type]:
		if moved.size() >= mini(ctx.profile.rebalance_per_think, mini(surplus, deficit)):
			break
		moved.append(entity.id)
	if _send_to(ctx, moved, deficit_type):
		var key: String = "%s -> %s" % [surplus_type, deficit_type]
		_moves[key] = _moves.get(key, 0) + moved.size()


## Orders `ids` to gather `resource_type`; false when no source is known.
func _send_to(ctx: AIContext, ids: PackedInt32Array, resource_type: StringName) -> bool:
	if ids.is_empty():
		return false
	if resource_type == &"food":
		var animal: int = _nearest_animal(ctx)
		if animal != 0:
			return ctx.issue(GatherCommand.new(ctx.player_id, ids, 0, animal))
	var source: int = _find_source(ctx, resource_type)
	if source == 0:
		if resource_type == &"food":
			ctx.farms_wanted += 1
		return false
	_gatherers[source] = _gatherers.get(source, 0) + ids.size()
	if not ctx.issue(GatherCommand.new(ctx.player_id, ids, source)):
		return false
	for villager_id: int in ids:
		_sent[villager_id] = source
	return true


## Source for one more gatherer of `resource_type` (0 when none is known).
## Food: a free own farm, else a carcass. Others: the known site (catalogued
## while exploring) nearest to an own drop-off of that resource. Cached per
## decision: the last source found is reused while it has room, and a
## resource with nothing found is not searched again until the next one.
func _find_source(ctx: AIContext, resource_type: StringName) -> int:
	if _exhausted.has(resource_type):
		return 0
	var cached: int = _cache.get(resource_type, 0)
	if cached != 0 and _has_room(ctx, cached):
		return cached
	var source: int = _free_farm(ctx) if resource_type == &"food" else 0
	if source == 0:
		source = _nearest_site(ctx, resource_type)
	if source == 0:
		_exhausted[resource_type] = true
	else:
		_cache[resource_type] = source
	return source


## Known site of `resource_type` with room, nearest to an own drop-off for it.
func _nearest_site(ctx: AIContext, resource_type: StringName) -> int:
	var anchors: PackedVector2Array = PackedVector2Array()
	for building: Building in ctx.census.buildings:
		if building.complete and building.def.dropoff_types.has(resource_type):
			anchors.append(building.centre())
	if anchors.is_empty():
		anchors.append(ctx.census.base_centre())
	var best: int = 0
	var best_distance: float = INF
	var depleted: PackedInt32Array = PackedInt32Array()
	var sites: PackedInt32Array = ctx.knowledge.resource_sites.get(resource_type, PackedInt32Array())
	for site: int in sites:
		if ctx.world.resource_left(site) <= 0:
			depleted.append(site)
			continue
		var obstacle: MapObstacle = ctx.world.map.get_obstacle(site)
		var point: Vector2 = Vector2(obstacle.origin) + Vector2(obstacle.def.footprint) * 0.5
		var distance: float = INF
		for anchor: Vector2 in anchors:
			distance = minf(distance, point.distance_squared_to(anchor))
		if (distance < best_distance or (distance == best_distance and site < best)) and _has_room(ctx, site):
			best = site
			best_distance = distance
	for site: int in depleted:
		ctx.knowledge.forget_site(resource_type, site)
	return best


## Farms for the food gatherers the split wants beyond those at work and the
## farms already free or being built (rebalancing alone never asks for one).
func _want_farms(ctx: AIContext) -> void:
	var split: Dictionary[StringName, int] = desired_split(ctx)
	var spare: int = 0
	for farm: Building in ctx.census.by_def.get(FARM, []):
		if not farm.complete or _gatherers.get(farm.id, 0) == 0:
			spare += 1
	var lacking: int = split[&"food"] - ctx.census.gatherer_count(&"food") - spare
	if lacking >= FARM_DEFICIT:
		ctx.farms_wanted = maxi(ctx.farms_wanted, lacking)


## An own finished farm nobody works (0 when none).
func _free_farm(ctx: AIContext) -> int:
	for farm: Building in ctx.census.finished(FARM):
		if _gatherers.get(farm.id, 0) == 0 and ResourceFinder.source_usable(ctx.world, ctx.player_id, farm.id):
			return farm.id
	return 0


## Villagers that reached their source, or were given other work since, are
## no longer watched for a failure to reach it.
func _forget_reached(ctx: AIContext) -> void:
	for villager: Entity in ctx.census.villagers:
		var source: int = _sent.get(villager.id, 0)
		if source == 0 or villager.state == Entity.State.IDLE:
			continue
		var work: Work = villager.work
		if work.task != Work.Task.GATHER or work.target_id != source or work.phase != Work.Phase.TO_TARGET:
			_sent.erase(villager.id)


## An idle villager whose last source is still there gave up reaching it.
func _note_failure(ctx: AIContext, villager_id: int) -> void:
	var source: int = _sent.get(villager_id, 0)
	_sent.erase(villager_id)
	if source == 0 or ctx.world.resource_left(source) <= 0:
		return
	var failures: int = _failures.get(source, 0) + 1
	_failures[source] = failures
	if failures < FAILURES_TO_BLOCK:
		return
	_failures.erase(source)
	if _blocked.has(source):  # blocked before: walled in for good, drop it from what the AI knows
		_blocked.erase(source)
		ctx.knowledge.forget_site(ctx.world.source_def(source).resource_type, source)
		ctx.note("source %d unreachable again: forgotten" % source)
		return
	_blocked[source] = ctx.world.tick_count + roundi(BLOCK_SECONDS / SimClock.TICK_SECONDS)
	ctx.note("source %d unreachable: skipped for %ds" % [source, roundi(BLOCK_SECONDS)])


func _has_room(ctx: AIContext, source: int) -> bool:
	if _blocked.get(source, -1) > ctx.world.tick_count:
		return false
	if not ResourceFinder.source_usable(ctx.world, ctx.player_id, source):
		return false
	var def: ObstacleDef = ctx.world.source_def(source)
	return def.max_gatherers <= 0 or _gatherers.get(source, 0) < def.max_gatherers


func _nearest_animal(ctx: AIContext) -> int:
	var base: Vector2 = ctx.census.base_centre()
	var best: int = 0
	var best_distance: float = float(HUNT_RADIUS * HUNT_RADIUS)
	for animal_id: int in ctx.knowledge.visible_animals:
		var animal: Entity = ctx.world.get_entity(animal_id)
		if animal == null or animal.hp <= 0:
			continue
		var distance: float = animal.position.distance_squared_to(base)
		if distance < best_distance:
			best = animal_id
			best_distance = distance
	return best


## Positions of the armed enemies threatening the base.
func _armed_threats(ctx: AIContext) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for threat_id: int in ctx.knowledge.threats:
		var threat: Entity = ctx.world.get_entity(threat_id)
		if threat != null and threat.hp > 0 and AIKnowledge.unit_strength(threat.def) > 0.0:
			points.append(threat.position)
	return points


static func _in_danger(point: Vector2, dangers: PackedVector2Array, radius: float) -> bool:
	for danger: Vector2 in dangers:
		if point.distance_squared_to(danger) <= radius * radius:
			return true
	return false


## A villager below this share of its hit points runs from a nearby threat;
## the others keep working (or fight a small raid, AIMilitary): sending every
## villager near a raider home stopped the economy for the whole defence.
const FLEE_HP_SHARE: float = 0.6


## A villager this close (cells) to an own building is already sheltered.
const SHELTER_DISTANCE: float = 2.0


static func _wounded(villager: Entity) -> bool:
	return villager.hp < villager.def.max_hp * FLEE_HP_SHARE


## Wounded working villagers near an armed threat run to the nearest own building (RetreatCommand).
func _flee(ctx: AIContext) -> void:
	var dangers: PackedVector2Array = _armed_threats(ctx)
	var endangered: PackedInt32Array = PackedInt32Array()
	for villager: Entity in ctx.census.villagers:
		if villager.state in [Entity.State.RETREATING, Entity.State.IDLE, Entity.State.ATTACKING, Entity.State.CHASING]:
			continue  # already safe, or fighting a raid (AIMilitary)
		if _wounded(villager) and _in_danger(villager.position, dangers, DANGER_RADIUS) \
				and not ctx.census.near_building(villager.position, SHELTER_DISTANCE):
			endangered.append(villager.id)
	for villager_id: int in endangered:
		_sent.erase(villager_id)  # idle after fleeing is no failure to reach a source
	if not endangered.is_empty():
		ctx.issue(RetreatCommand.new(ctx.player_id, endangered), "%d villagers flee" % endangered.size())


func to_dict() -> Dictionary:
	var blocked: Array = []
	for source: int in _blocked:
		blocked.append([source, _blocked[source]])
	return {"blocked": blocked}


func load_dict(data: Dictionary) -> void:
	_blocked.clear()
	for entry: Variant in data.get("blocked", []):
		var row: Array = entry
		var source: int = row[0]
		var until: int = row[1]
		_blocked[source] = until
