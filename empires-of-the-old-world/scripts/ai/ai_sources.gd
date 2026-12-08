class_name AISources
extends RefCounted
## Where an AI's villagers gather (AI.md §5): the source for one more gatherer
## of a resource among what the AI knows (its own farms, the sites catalogued
## while exploring, AIKnowledge.resource_sites), the gatherers counted on each,
## and the sources villagers failed to reach — skipped for BLOCK_SECONDS, then
## forgotten when it happens again (a site walled in by other obstacles). An
## animal a hunter gave up on without hitting it is skipped for BLOCK_SECONDS too
## (no region query: that could pay a full RegionMap rebuild inside the AI).

const FARM: StringName = &"building.farm"
## A source two villagers gave up on (idle again with it not depleted) is
## skipped for this long (s): sending more only spends the action budget.
const BLOCK_SECONDS: float = 120.0
const FAILURES_TO_BLOCK: int = 2

## Gatherers per source (object id), counted each decision plus those sent since.
var _gatherers: Dictionary[int, int] = {}
## Per decision: last source found per resource, and resources with none found.
var _cache: Dictionary[StringName, int] = {}
var _exhausted: Dictionary[StringName, bool] = {}
## Sources villagers failed to reach: object id -> tick until which they are
## skipped (kept after that: a second block forgets the site).
var _blocked: Dictionary[int, int] = {}
## Villager id -> source it was last sent to, and failures seen per source.
var _sent: Dictionary[int, int] = {}
var _failures: Dictionary[int, int] = {}
## Villager id -> animal it was sent to hunt; animal id -> tick until which it is skipped.
var _hunting: Dictionary[int, int] = {}
var _animals_blocked: Dictionary[int, int] = {}


## Starts a decision: recounts the gatherers and clears the per-decision cache.
func begin(ctx: AIContext) -> void:
	_gatherers = ResourceFinder.gatherer_counts(ctx.world)
	_cache.clear()
	_exhausted.clear()


func gatherers_at(source: int) -> int:
	return _gatherers.get(source, 0)


## Records villagers ordered to `source` (counted, and watched until they reach it).
func sent(ids: PackedInt32Array, source: int) -> void:
	_gatherers[source] = _gatherers.get(source, 0) + ids.size()
	for villager_id: int in ids:
		_sent[villager_id] = source


func unwatch(ids: PackedInt32Array) -> void:
	for villager_id: int in ids:
		_sent.erase(villager_id)
		_hunting.erase(villager_id)


## Records villagers sent to hunt `animal` (watched until they reach it).
func hunting(ids: PackedInt32Array, animal: int) -> void:
	for villager_id: int in ids:
		_hunting[villager_id] = animal


func animal_blocked(ctx: AIContext, animal: int) -> bool:
	return _animals_blocked.get(animal, -1) > ctx.world.tick_count


## Source for one more gatherer of `resource_type` (0 when none is known).
## Food: a free own farm, else a carcass. Others: the known site (catalogued
## while exploring) nearest to an own drop-off of that resource. Cached per
## decision: the last source found is reused while it has room, and a
## resource with nothing found is not searched again until the next one.
func find(ctx: AIContext, resource_type: StringName) -> int:
	if _exhausted.has(resource_type):
		return 0
	var cached: int = _cache.get(resource_type, 0)
	if cached != 0 and has_room(ctx, cached):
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
		if (distance < best_distance or (distance == best_distance and site < best)) and has_room(ctx, site):
			best = site
			best_distance = distance
	for site: int in depleted:
		ctx.knowledge.forget_site(resource_type, site)
	return best


## An own finished farm nobody works (0 when none).
func _free_farm(ctx: AIContext) -> int:
	for farm: Building in ctx.census.finished(FARM):
		if _gatherers.get(farm.id, 0) == 0 and ResourceFinder.source_usable(ctx.world, ctx.player_id, farm.id):
			return farm.id
	return 0


## Villagers that reached their source, or were given other work since, are
## no longer watched for a failure to reach it.
func forget_reached(ctx: AIContext) -> void:
	for villager: Entity in ctx.census.villagers:
		var source: int = _sent.get(villager.id, 0)
		if source == 0 or villager.state == Entity.State.IDLE:
			continue
		var work: Work = villager.work
		if work.task != Work.Task.GATHER or work.target_id != source or work.phase != Work.Phase.TO_TARGET:
			_sent.erase(villager.id)
	for villager_id: int in _hunting.keys():
		var hunter: Entity = ctx.world.get_entity(villager_id)
		if hunter == null or (hunter.state != Entity.State.IDLE and hunter.work.target_unit != _hunting[villager_id]):
			_hunting.erase(villager_id)  # reached it (now on the carcass) or doing something else


## An idle villager whose last source is still there gave up reaching it.
func note_failure(ctx: AIContext, villager_id: int) -> void:
	_note_failed_hunt(ctx, villager_id)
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


## An idle hunter whose prey is alive and unhurt never got to it.
func _note_failed_hunt(ctx: AIContext, villager_id: int) -> void:
	var animal: int = _hunting.get(villager_id, 0)
	_hunting.erase(villager_id)
	var prey: Entity = ctx.world.get_entity(animal) if animal != 0 else null
	if prey == null or prey.hp < prey.def.max_hp or animal_blocked(ctx, animal):
		return
	_animals_blocked[animal] = ctx.world.tick_count + roundi(BLOCK_SECONDS / SimClock.TICK_SECONDS)
	ctx.note("animal %d unreachable: skipped for %ds" % [animal, roundi(BLOCK_SECONDS)])


func has_room(ctx: AIContext, source: int) -> bool:
	if _blocked.get(source, -1) > ctx.world.tick_count:
		return false
	if not ResourceFinder.source_usable(ctx.world, ctx.player_id, source):
		return false
	var def: ObstacleDef = ctx.world.source_def(source)
	return def.max_gatherers <= 0 or _gatherers.get(source, 0) < def.max_gatherers


func to_dict() -> Dictionary:
	return {"blocked": _pairs(_blocked), "sent": _pairs(_sent), "failures": _pairs(_failures),
		"hunting": _pairs(_hunting), "animals": _pairs(_animals_blocked)}


func load_dict(data: Dictionary) -> void:
	_load_pairs(_blocked, data.get("blocked", []))
	_load_pairs(_sent, data.get("sent", []))
	_load_pairs(_failures, data.get("failures", []))
	_load_pairs(_hunting, data.get("hunting", []))
	_load_pairs(_animals_blocked, data.get("animals", []))


static func _pairs(map: Dictionary[int, int]) -> Array:
	var rows: Array = []
	for key: int in map:
		rows.append([key, map[key]])
	return rows


static func _load_pairs(map: Dictionary[int, int], saved: Variant) -> void:
	map.clear()
	var rows: Array = saved
	for entry: Variant in rows:
		var row: Array = entry
		var key: int = row[0]
		var value: int = row[1]
		map[key] = value
