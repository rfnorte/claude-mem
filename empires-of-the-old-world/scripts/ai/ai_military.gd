class_name AIMilitary
extends RefCounted
## Army of an AI (AI.md §7): trains units (AIArmyComposer) at its production
## buildings, defends the base, and runs attacks in one or more groups
## (profile.attack_groups) towards remembered enemy buildings — or, before it
## has found any, towards where its scouting says the enemy should be.
## Tactics at profile.tactical_interval: engage enemies near the group, hit
## the target building, otherwise walk on. Micro (focus fire, pulling wounded
## units back) only where the profile enables it.

## Enemies this close (cells) to a group's centre make it fight.
const ENGAGE_RADIUS: float = 9.0
## A target building this close to a group's centre is attacked.
const SIEGE_RADIUS: float = 12.0
## Units below this share of their hit points leave the fight (pull_back_wounded).
const WOUNDED_SHARE: float = 0.3
## Queue length a production building is kept at.
const QUEUE_AHEAD: int = 2
## Profiles planning this deep keep up with the enemy army they have seen.
const PLANNED_DEFENCE_DEPTH: int = 3
## A raid of at most this many soldiers may be fought by villagers
## (villagers_defend), VILLAGERS_PER_RAIDER each, those within RAID_RESPONSE_RADIUS cells.
const RAID_MAX_UNITS: int = 3
const VILLAGERS_PER_RAIDER: int = 4
const RAID_RESPONSE_RADIUS: float = 10.0

## Units of the current attack, per group (ids), and how many were sent.
var groups: Array[PackedInt32Array] = []
var attackers_sent: int = 0
## Where the AI believes the enemy base is when it knows no building (NO_CELL = unknown).
var enemy_guess: Vector2i = Locomotion.NO_CELL
## Unit away scouting (kept out of the home defence), set by AIScout.
var scout_id: int = 0


func train(ctx: AIContext) -> void:
	var player: PlayerState = ctx.player()
	if player.population_room() <= 0 or not _wants_units(ctx):
		return
	var used: int = 0
	var short: bool = false
	for building: Building in ctx.census.buildings:
		if used >= ctx.profile.max_production_buildings or not ctx.budget.can_spend():
			return
		if not building.complete or building.def.trains.is_empty() or building.def.id == &"building.town_center" \
				or building.queue.size() >= QUEUE_AHEAD:
			continue
		var unit_id: StringName = AIArmyComposer.choose(ctx, building)
		if unit_id == &"":
			# Nothing affordable here: the gatherers follow what the army lacks (once per think),
			# and another building may still train something the stock pays for.
			if not short and at_war(ctx):
				var wanted: StringName = AIArmyComposer.choose(ctx, building, false)
				if wanted != &"":
					ctx.add_shortfall(ctx.unit_cost(wanted))
					short = true
			continue
		var cost: Dictionary[StringName, int] = ctx.unit_cost(unit_id)
		if _keeps_reserve(ctx, cost) and ctx.buy(TrainUnitCommand.new(ctx.player_id, building.id, unit_id), cost):
			used += 1


## Starts an attack with the whole army (split into the profile's groups).
func launch(ctx: AIContext) -> void:
	groups.clear()
	var count: int = maxi(ctx.profile.attack_groups, 1)
	for _i: int in count:
		groups.append(PackedInt32Array())
	var index: int = 0
	for entity: Entity in ctx.census.army:
		groups[index % count].append(entity.id)
		index += 1
	attackers_sent = ctx.census.army.size()
	ctx.note("attack with %d units in %d group(s)" % [attackers_sent, count])


## Brings the attackers home (a lost attack) and forgets the groups.
func recall(ctx: AIContext) -> void:
	var ids: PackedInt32Array = PackedInt32Array()
	for group: PackedInt32Array in groups:
		ids.append_array(_alive(ctx, group))
	groups.clear()
	if not ids.is_empty():
		ctx.issue(RetreatCommand.new(ctx.player_id, ids), "recall %d attackers" % ids.size())


func attackers_alive(ctx: AIContext) -> int:
	var alive: int = 0
	for group: PackedInt32Array in groups:
		alive += _alive(ctx, group).size()
	return alive


## Army control for the current state: attack groups lead on, and the army at
## home answers any enemy near the base (all of it in DEFENSE).
func command(ctx: AIContext) -> void:
	if ctx.state == AIStrategy.State.ATTACK:
		for index: int in groups.size():
			_lead(ctx, index)
	if not ctx.knowledge.threats.is_empty():
		_defend(ctx)


## Strength of the army units not in an attack group.
func home_strength(ctx: AIContext) -> float:
	var away: Dictionary[int, bool] = _attackers_set()
	var strength: float = 0.0
	for entity: Entity in ctx.census.army:
		if not away.has(entity.id):
			strength += AIKnowledge.unit_strength(entity.def, entity.hp)
	return strength


func has_target(ctx: AIContext) -> bool:
	return not ctx.knowledge.known_buildings.is_empty() or enemy_guess != Locomotion.NO_CELL


func to_dict() -> Dictionary:
	var saved: Array = []
	for group: PackedInt32Array in groups:
		saved.append(Array(group))
	return {"groups": saved, "sent": attackers_sent, "guess": [enemy_guess.x, enemy_guess.y]}


func load_dict(data: Dictionary) -> void:
	groups.clear()
	for entry: Variant in data.get("groups", []):
		var ids: Array = entry
		groups.append(PackedInt32Array(ids))
	attackers_sent = data.get("sent", 0)
	var guess: Array = data.get("guess", [Locomotion.NO_CELL.x, Locomotion.NO_CELL.y])
	var x: int = guess[0]
	var y: int = guess[1]
	enemy_guess = Vector2i(x, y)


# --- Internals -----------------------------------------------------------------------------

## At war always; in peace a standing army (share of the population) and, for a
## planning profile, an army as strong as the enemy's known one.
func _wants_units(ctx: AIContext) -> bool:
	if at_war(ctx):
		return true
	if ctx.profile.planning_depth >= PLANNED_DEFENCE_DEPTH and ctx.census.army_strength < ctx.knowledge.enemy_strength:
		return true
	return ctx.census.army.size() < roundi(ctx.player().population_used * ctx.profile.standing_army_share)


## True when buying `cost` is allowed: at war the army comes first (it trains
## before the builder spends); in peace it leaves what the builder saves for.
func _keeps_reserve(ctx: AIContext, cost: Dictionary[StringName, int]) -> bool:
	if not ctx.can_afford(cost):
		return false
	if at_war(ctx):
		return true
	for resource_type: StringName in cost:
		if ctx.shortfall.has(resource_type):
			return false
	return true


static func at_war(ctx: AIContext) -> bool:
	return ctx.state in [AIStrategy.State.MILITARY_PREP, AIStrategy.State.ATTACK, AIStrategy.State.DEFENSE]


func _defend(ctx: AIContext) -> void:
	var armed: PackedInt32Array = _armed(ctx, ctx.knowledge.threats)
	# No region check at home (raiders reach the base; a check could pay a region rebuild).
	var target: Entity = _pick_target(ctx, armed if not armed.is_empty() else ctx.knowledge.threats,
		ctx.census.base_centre(), INF, Locomotion.NO_CELL)
	if target == null:
		return
	if not armed.is_empty() and ctx.profile.villagers_defend and armed.size() <= RAID_MAX_UNITS \
			and home_strength(ctx) < ctx.knowledge.threat_strength:
		_villagers_fight(ctx, target, armed.size())
	var away: Dictionary[int, bool] = _attackers_set()
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in ctx.census.army:
		if away.has(entity.id) or entity.id == scout_id:
			continue
		if entity.state in [Entity.State.IDLE, Entity.State.MOVING] or (ctx.profile.focus_fire and entity.combat.target_unit != target.id):
			ids.append(entity.id)
	if not ids.is_empty():
		ctx.issue(AttackCommand.new(ctx.player_id, ids, target.id), "defend: %d units on %s" % [ids.size(), target.def.id])


## The villagers nearest a raider attack it, VILLAGERS_PER_RAIDER for each
## armed enemy, when the home army is too weak to stop a small raid.
func _villagers_fight(ctx: AIContext, target: Entity, raiders: int) -> void:
	var ids: PackedInt32Array = PackedInt32Array()
	var fighting: int = 0
	for villager: Entity in ctx.census.villagers:
		if villager.state in [Entity.State.ATTACKING, Entity.State.CHASING]:
			fighting += 1
		elif villager.position.distance_to(target.position) <= RAID_RESPONSE_RADIUS:
			ids.append(villager.id)
	var wanted: int = raiders * VILLAGERS_PER_RAIDER - fighting
	if wanted <= 0 or ids.is_empty():
		return
	if ids.size() > wanted:
		ids.resize(wanted)
	ctx.issue(AttackCommand.new(ctx.player_id, ids, target.id), "%d villagers fight a raid (%s)" % [ids.size(), target.def.id])


func _armed(ctx: AIContext, unit_ids: PackedInt32Array) -> PackedInt32Array:
	var armed: PackedInt32Array = PackedInt32Array()
	for unit_id: int in unit_ids:
		var entity: Entity = ctx.world.get_entity(unit_id)
		if entity != null and entity.hp > 0 and AIKnowledge.unit_strength(entity.def) > 0.0:
			armed.append(unit_id)
	return armed


## One tactical step of attack group `index`.
func _lead(ctx: AIContext, index: int) -> void:
	var ids: PackedInt32Array = _alive(ctx, groups[index])
	groups[index] = ids
	if ids.is_empty():
		return
	if ctx.profile.pull_back_wounded:
		ids = _pull_back_wounded(ctx, index, ids)
	var centre: Vector2 = _centre(ctx, ids)
	var from: Vector2i = ctx.world.get_entity(ids[0]).get_cell()
	var enemy: Entity = _pick_target(ctx, ctx.knowledge.visible_enemies, centre, ENGAGE_RADIUS, from)
	if enemy != null:
		var free: PackedInt32Array = _not_fighting(ctx, ids, enemy.id)
		if not free.is_empty():
			ctx.issue(AttackCommand.new(ctx.player_id, free, enemy.id))
		return
	var building_id: int = _target_building(ctx, index, centre)
	if building_id != 0:
		var cell: Vector2i = ctx.knowledge.known_buildings[building_id]["cell"]
		if centre.distance_to(Vector2(cell)) <= SIEGE_RADIUS and ctx.world.get_building(building_id) != null:
			var idle: PackedInt32Array = _not_fighting(ctx, ids, 0)
			if not idle.is_empty():
				ctx.issue(AttackCommand.new(ctx.player_id, idle, 0, building_id), "group %d attacks building %d" % [index, building_id])
			return
		_march(ctx, ids, cell)
	elif enemy_guess != Locomotion.NO_CELL:
		_march(ctx, ids, enemy_guess)


## Walks the idle members of a group to `cell` (members already walking keep going).
func _march(ctx: AIContext, ids: PackedInt32Array, cell: Vector2i) -> void:
	var idle: PackedInt32Array = PackedInt32Array()
	for unit_id: int in ids:
		var entity: Entity = ctx.world.get_entity(unit_id)
		if entity.state == Entity.State.IDLE:
			idle.append(unit_id)
	if not idle.is_empty():
		ctx.issue(MoveCommand.new(ctx.player_id, idle, cell, false))


## Building group `index` goes for: groups spread over the known buildings.
func _target_building(ctx: AIContext, index: int, centre: Vector2) -> int:
	var nearest: int = ctx.knowledge.nearest_known_building(centre)
	if index == 0 or ctx.knowledge.known_buildings.size() < 2:
		return nearest
	var ids: Array[int] = ctx.knowledge.known_buildings.keys()
	ids.sort()
	return ids[index % ids.size()]


## The weakest (focus fire) or the nearest of `candidates` within `radius` of
## `point`; one walled off from `from` (a unit's cell) is skipped, as an order
## on it would keep the army chasing for ever.
func _pick_target(ctx: AIContext, candidates: PackedInt32Array, point: Vector2, radius: float,
		from: Vector2i) -> Entity:
	var best: Entity = null
	var best_key: float = INF
	for unit_id: int in candidates:
		var entity: Entity = ctx.world.get_entity(unit_id)
		if entity == null or entity.hp <= 0:
			continue
		if from != Locomotion.NO_CELL and not ctx.world.regions.same_region(from, entity.get_cell()):
			continue
		var distance: float = entity.position.distance_to(point)
		if distance > radius:
			continue
		var key: float = float(entity.hp) * 1000.0 + distance if ctx.profile.focus_fire else distance
		if key < best_key:
			best = entity
			best_key = key
	return best


func _pull_back_wounded(ctx: AIContext, index: int, ids: PackedInt32Array) -> PackedInt32Array:
	var healthy: PackedInt32Array = PackedInt32Array()
	var wounded: PackedInt32Array = PackedInt32Array()
	for unit_id: int in ids:
		var entity: Entity = ctx.world.get_entity(unit_id)
		if entity.hp < entity.def.max_hp * WOUNDED_SHARE and not ctx.census.near_building(entity.position, 2.0):
			wounded.append(unit_id)
		else:
			healthy.append(unit_id)
	if not wounded.is_empty() and ctx.issue(RetreatCommand.new(ctx.player_id, wounded), "pull back %d wounded" % wounded.size()):
		groups[index] = healthy
		return healthy
	return ids


## Members not already fighting `target_id` (any target when 0).
func _not_fighting(ctx: AIContext, ids: PackedInt32Array, target_id: int) -> PackedInt32Array:
	var free: PackedInt32Array = PackedInt32Array()
	for unit_id: int in ids:
		var entity: Entity = ctx.world.get_entity(unit_id)
		var fighting: bool = entity.state in [Entity.State.ATTACKING, Entity.State.CHASING]
		if not fighting or (target_id != 0 and ctx.profile.focus_fire and entity.combat.target_unit != target_id):
			free.append(unit_id)
	return free


func _attackers_set() -> Dictionary[int, bool]:
	var away: Dictionary[int, bool] = {}
	for group: PackedInt32Array in groups:
		for unit_id: int in group:
			away[unit_id] = true
	return away


func _alive(ctx: AIContext, ids: PackedInt32Array) -> PackedInt32Array:
	var alive: PackedInt32Array = PackedInt32Array()
	for unit_id: int in ids:
		var entity: Entity = ctx.world.get_entity(unit_id)
		if entity != null and entity.hp > 0 and entity.owner == ctx.player_id:
			alive.append(unit_id)
	return alive


func _centre(ctx: AIContext, ids: PackedInt32Array) -> Vector2:
	var total: Vector2 = Vector2.ZERO
	for unit_id: int in ids:
		total += ctx.world.get_entity(unit_id).position
	return total / maxf(ids.size(), 1.0)
