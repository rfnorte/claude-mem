class_name AIArmyComposer
extends RefCounted
## Which unit an AI trains next at a production building (AI.md §7).
## Without counters: the profile's preferred lines in turn (the one it has
## fewest of). With counters: every unit the building offers is scored against
## the enemy mix the AI has seen — damage per second it deals per enemy hit
## point over what it takes per own hit point, per resource spent — with the
## profile's preferences as a tie-breaker and a penalty on what it already has
## plenty of. Enemy units are judged by their base defs (upgrades are unknown).

## Score bonus of a unit the profile prefers.
const PREFERENCE_BONUS: float = 0.15
## Weight of the current share of a unit in the army (keeps the mix varied).
const SHARE_PENALTY: float = 0.5


## Unit id to train at `building` now ("" when nothing is open or affordable).
## With `affordable` false, the unit it would train with enough resources
## (what the army then asks the gatherers for).
static func choose(ctx: AIContext, building: Building, affordable: bool = true) -> StringName:
	var options: Array[StringName] = _options(ctx, building, affordable)
	if options.is_empty():
		return &""
	if not ctx.profile.uses_counters or ctx.knowledge.enemy_mix.is_empty():
		return _preferred(ctx, options)
	var best: StringName = &""
	var best_score: float = -INF
	for unit_id: StringName in options:
		var score: float = counter_score(ctx, unit_id)
		if score > best_score:
			best = unit_id
			best_score = score
	return best


## How well `unit_id` fights the enemy mix seen, per resource (higher is better).
static func counter_score(ctx: AIContext, unit_id: StringName) -> float:
	var own: UnitDef = ctx.world.unit_def_for(ctx.player_id, unit_id)
	var trade: float = 0.0
	var seen: float = 0.0
	for enemy_id: StringName in ctx.knowledge.enemy_mix:
		var enemy: UnitDef = ctx.world.unit_defs.get_by_id(enemy_id) as UnitDef
		if enemy == null:
			continue
		var weight: float = ctx.knowledge.enemy_mix[enemy_id]
		var dealt: float = _dps(own, enemy) / maxf(enemy.max_hp, 1.0)
		var taken: float = _dps(enemy, own) / maxf(own.max_hp, 1.0)
		trade += weight * dealt / (taken + 0.02)
		seen += weight
	var cost: float = 0.0
	for resource_type: StringName in own.cost:
		cost += own.cost[resource_type]
	var score: float = trade / maxf(seen, 1.0) / maxf(cost, 1.0) * 100.0
	if _is_preferred(ctx, own):
		score *= 1.0 + PREFERENCE_BONUS
	var army: int = maxi(ctx.census.army.size(), 1)
	return score * (1.0 - SHARE_PENALTY * ctx.census.unit_total(unit_id) / float(army + 1))


## Damage per second of `attacker` against `target` (bonuses and armour included).
static func _dps(attacker: UnitDef, target: UnitDef) -> float:
	if not attacker.can_attack():
		return 0.0
	return DamageCalculator.against_unit(attacker, target) / maxf(attacker.attack_cooldown, 0.1)


## The preferred line the AI has fewest of among `options` (profile order on ties).
static func _preferred(ctx: AIContext, options: Array[StringName]) -> StringName:
	var best: StringName = &""
	var fewest: int = 1 << 30
	for line_id: StringName in ctx.profile.army_units:
		var unit_id: StringName = ctx.world.stats_of(ctx.player_id).current_unit(line_id)
		if options.has(unit_id) and ctx.census.unit_total(unit_id) < fewest:
			best = unit_id
			fewest = ctx.census.unit_total(unit_id)
	return best if best != &"" else options[0]


static func _is_preferred(ctx: AIContext, def: UnitDef) -> bool:
	return ctx.profile.army_units.has(def.id) or ctx.profile.army_units.has(def.line_id())


## Military units `building` trains for the player now (and that it can afford);
## support units without a weapon (skald, F10) are left to the player.
static func _options(ctx: AIContext, building: Building, affordable: bool) -> Array[StringName]:
	var options: Array[StringName] = []
	var age: int = ctx.player().age
	for unit_id: StringName in TechTree.trainable_at(ctx.world, building):
		var def: UnitDef = ctx.world.unit_def_for(ctx.player_id, unit_id)
		if def != null and def.age <= age and def.tags.has(&"military") and def.can_attack() \
				and (not affordable or ctx.can_afford(def.cost)):
			options.append(unit_id)
	return options
