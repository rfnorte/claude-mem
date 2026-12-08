class_name AIPlayer
extends RefCounted
## One computer opponent (AI.md §2). MatchSimulation calls `update` every tick
## before the world ticks; the AI refills its command budget and, on its own
## staggered ticks, thinks (perception, census, strategy, economy, building,
## training, scouting — at profile.think_interval, ≤ 2 Hz) or commands its
## army (profile.tactical_interval). Everything it does is a Command; its state
## (strategy, memory, attack groups, budget, RNG) saves and loads with the match.

const PROFILE_PATH: String = "res://data/ai_profiles/%s.tres"
## Villagers are counted at this time for the economy metric (AI.md §8: 12 min).
const METRIC_VILLAGERS_SECONDS: float = 720.0

var player_id: int
var difficulty: StringName
var ctx: AIContext
var economy: AIEconomy = AIEconomy.new()
var builder: AIBuilder = AIBuilder.new()
var military: AIMilitary = AIMilitary.new()
var scout: AIScout = AIScout.new()
## Tick the current strategic state started.
var state_since: int = 0
## Attack strength ratio after adaptation (failed attacks raise it).
var attack_ratio: float
var villagers_lost: int = 0
## State before the current defence, and the last tick an enemy was near the base.
var resume_state: int = AIStrategy.State.DEVELOPMENT
var last_threat_tick: int = -1000000
## Age when EXPANSION was last entered.
var expansion_age: int = 0
## Match metrics for the soak test and the debug panel (AI.md §8).
var metrics: AIMetrics = AIMetrics.new()

var _think_ticks: int
var _tactical_ticks: int
var _offset: int
var _last_villagers: int = 0
## Tick until which the next age is left alone (AIStrategy.AGE_HOLD_SECONDS).
var _age_hold_until: int = 0


func _init(world: World, owner_id: int, level: StringName, submit: Callable, rng_seed: int = 1) -> void:
	player_id = owner_id
	difficulty = level
	var profile: AIProfileDef = load_profile(level)
	ctx = AIContext.new(world, owner_id, profile, submit)
	ctx.rng.seed = hash([rng_seed, owner_id])
	attack_ratio = profile.attack_strength_ratio
	_think_ticks = profile.think_ticks(SimClock.TICK_SECONDS)
	_tactical_ticks = profile.tactical_ticks(SimClock.TICK_SECONDS)
	_offset = owner_id * 7  # opponents think on different ticks


## Profile of a difficulty (data/ai_profiles/<level>.tres); null when unknown.
static func load_profile(level: StringName) -> AIProfileDef:
	var path: String = PROFILE_PATH % level
	return load(path) as AIProfileDef if ResourceLoader.exists(path) else null


func state() -> AIStrategy.State:
	return ctx.state as AIStrategy.State


func update() -> void:
	ctx.budget.refill()
	var started: int = Time.get_ticks_usec()
	var tick: int = ctx.world.tick_count + _offset
	if tick % _think_ticks == 0:
		_think()
	elif tick % _tactical_ticks == _tactical_ticks / 2 and (ctx.state in [AIStrategy.State.ATTACK, AIStrategy.State.DEFENSE] \
			or not ctx.knowledge.threats.is_empty()):
		ctx.knowledge.refresh(ctx.world, ctx.profile.defend_radius)
		_note_threats()
		military.command(ctx)
	else:
		return
	metrics.record_cost(Time.get_ticks_usec() - started)


## One line for the debug panel.
func describe() -> String:
	var last: String = ctx.decisions[ctx.decisions.size() - 1] if not ctx.decisions.is_empty() else "-"
	return "AI %d (%s) %s · army %d · %s" % [player_id, difficulty, AIStrategy.state_name(ctx.state),
		ctx.census.army.size(), last]


func to_dict() -> Dictionary:
	return {"player": player_id, "difficulty": String(difficulty), "state": ctx.state, "since": state_since,
		"ratio": attack_ratio, "lost": villagers_lost, "resume": resume_state, "last_threat": last_threat_tick,
		"expansion_age": expansion_age, "last_villagers": _last_villagers, "age_hold": _age_hold_until,
		"rng": str(ctx.rng.state),  # text: JSON numbers lose 64-bit precision
		"shortfall": _string_keys(ctx.shortfall), "no_room": _string_keys(builder.no_room_until),
		"budget": ctx.budget.to_dict(), "knowledge": ctx.knowledge.to_dict(),
		"economy": economy.to_dict(), "military": military.to_dict(), "scout": scout.to_dict(), "metrics": metrics.to_dict(),
		"log": Array(ctx.decisions)}


## Null when the data names no known difficulty.
static func from_dict(data: Dictionary, world: World, submit: Callable) -> AIPlayer:
	var level: StringName = StringName(str(data.get("difficulty", "")))
	var owner_id: int = data.get("player", 0)
	if owner_id <= 0 or load_profile(level) == null:
		return null
	var ai: AIPlayer = AIPlayer.new(world, owner_id, level, submit)
	ai.ctx.state = data.get("state", AIStrategy.State.DEVELOPMENT)
	ai.state_since = data.get("since", 0)
	ai.attack_ratio = data.get("ratio", ai.attack_ratio)
	ai.villagers_lost = data.get("lost", 0)
	ai.resume_state = data.get("resume", AIStrategy.State.DEVELOPMENT)
	ai.last_threat_tick = data.get("last_threat", ai.last_threat_tick)
	ai.expansion_age = data.get("expansion_age", 0)
	ai._last_villagers = data.get("last_villagers", 0)
	ai._age_hold_until = data.get("age_hold", 0)
	ai.ctx.rng.state = str(data.get("rng", ai.ctx.rng.state)).to_int()
	var shortfall: Dictionary = data.get("shortfall", {})
	for key: Variant in shortfall:
		var amount: int = shortfall[key]
		ai.ctx.shortfall[StringName(str(key))] = amount
	var no_room: Dictionary = data.get("no_room", {})
	for key: Variant in no_room:
		var until: float = no_room[key]
		ai.builder.no_room_until[StringName(str(key))] = until
	var budget: Dictionary = data.get("budget", {})
	var knowledge: Dictionary = data.get("knowledge", {})
	var economy_data: Dictionary = data.get("economy", {})
	var military_data: Dictionary = data.get("military", {})
	var scout_data: Dictionary = data.get("scout", {})
	var metrics_data: Dictionary = data.get("metrics", {})
	var decisions: Array = data.get("log", [])
	ai.ctx.budget.load_dict(budget)
	ai.ctx.knowledge.load_dict(knowledge)
	ai.economy.load_dict(economy_data)
	ai.military.load_dict(military_data)
	ai.scout.load_dict(scout_data)
	ai.military.scout_id = ai.scout.scout_id
	ai.metrics = AIMetrics.from_dict(metrics_data)
	ai.ctx.decisions = PackedStringArray(decisions)
	return ai


## F10: the decision's carry-over (the shortfall the economy reads next, the
## buildings with no room) is saved so a loaded match decides the same.
static func _string_keys(map: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in map:
		result[str(key)] = map[key]
	return result


# --- Thinking --------------------------------------------------------------------------------

func _think() -> void:
	var player: PlayerState = ctx.player()
	if player == null:
		return
	var mark: int = Time.get_ticks_usec()
	ctx.committed.clear()
	ctx.knowledge.refresh(ctx.world, ctx.profile.defend_radius)
	mark = _phase(&"knowledge", mark)
	ctx.census.refresh(ctx.world, player_id)
	mark = _phase(&"census", mark)
	metrics.idle_samples += 1
	metrics.idle_total += ctx.census.idle_villagers.size()
	_track_losses()
	_note_threats()
	_decide()
	if ctx.state in [AIStrategy.State.DEFENSE, AIStrategy.State.ATTACK] or not ctx.knowledge.threats.is_empty():
		military.command(ctx)
	mark = _phase(&"strategy", mark)
	economy.run(ctx)
	ctx.shortfall.clear()  # the economy used last decision's; the army and the builder set this one's
	mark = _phase(&"economy", mark)
	if AIMilitary.at_war(ctx):
		military.train(ctx)  # at war the army is bought before buildings and research
	builder.run(ctx)
	mark = _phase(&"builder", mark)
	if not AIMilitary.at_war(ctx):
		military.train(ctx)
	economy.rebalance(ctx)
	scout.run(ctx, military)
	_phase(&"military", mark)
	_record(player)


func _phase(phase: StringName, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	metrics.record_phase(phase, now - since)
	return now


## Only armed enemies keep a defence going (see AIStrategy.decide).
func _note_threats() -> void:
	if ctx.knowledge.threat_strength > 0.0:
		last_threat_tick = ctx.world.tick_count


func _decide() -> void:
	var situation: AISituation = _situation()
	var decision: AIStrategy.Decision = AIStrategy.decide(situation, ctx.profile, attack_ratio)
	if decision.state == ctx.state:
		return
	var previous: int = ctx.state
	ctx.note("%s -> %s: %s" % [AIStrategy.state_name(previous), AIStrategy.state_name(decision.state), decision.reason])
	if decision.state == AIStrategy.State.DEFENSE:
		resume_state = previous
	elif decision.state == AIStrategy.State.EXPANSION and previous != AIStrategy.State.DEFENSE:
		expansion_age = ctx.player().age
	elif previous == AIStrategy.State.EXPANSION and ctx.player().age == expansion_age:
		_age_hold_until = ctx.world.tick_count + roundi(AIStrategy.AGE_HOLD_SECONDS / SimClock.TICK_SECONDS)
	ctx.state = decision.state
	state_since = ctx.world.tick_count
	metrics.state_changes += 1
	if decision.state == AIStrategy.State.ATTACK:
		military.launch(ctx)
		metrics.attacks += 1
		if metrics.first_attack < 0.0:
			metrics.first_attack = ctx.seconds()
	elif previous == AIStrategy.State.ATTACK:
		_end_attack(decision.state)
	if decision.state == AIStrategy.State.RECOVERY or previous == AIStrategy.State.DEFENSE:
		villagers_lost = 0


func _end_attack(next_state: AIStrategy.State) -> void:
	if next_state == AIStrategy.State.RECOVERY:
		metrics.failed_attacks += 1
		military.recall(ctx)
		if ctx.profile.adapts:
			attack_ratio += ctx.profile.adapt_ratio_step
			ctx.note("adapt: attack ratio now %.2f" % attack_ratio)
	elif next_state == AIStrategy.State.DEFENSE:
		military.recall(ctx)
	else:
		military.groups.clear()


func _situation() -> AISituation:
	var situation: AISituation = AISituation.new()
	var player: PlayerState = ctx.player()
	situation.seconds = ctx.seconds()
	situation.state = ctx.state
	situation.state_seconds = (ctx.world.tick_count - state_since) * SimClock.TICK_SECONDS
	situation.villagers = ctx.census.villagers.size()
	situation.villager_target = ctx.profile.villager_target(player.age)
	situation.age = player.age
	situation.expansion_age = expansion_age
	situation.age_on_hold = ctx.world.tick_count < _age_hold_until
	var age_tech: StringName = builder.next_age_tech(ctx)
	situation.aging_up = age_tech != &"" and ctx.census.queued.has(age_tech)
	situation.age_up_threshold = ctx.profile.age_up_threshold(player.age) if age_tech != &"" else -1
	situation.army_size = ctx.census.army.size()
	situation.army_strength = ctx.census.army_strength
	situation.enemy_strength = ctx.knowledge.enemy_strength
	situation.threat_count = ctx.knowledge.threats.size()
	situation.threat_strength = ctx.knowledge.threat_strength
	situation.home_strength = military.home_strength(ctx)
	situation.threat_free_seconds = (ctx.world.tick_count - last_threat_tick) * SimClock.TICK_SECONDS
	situation.resume_state = resume_state
	situation.attackers = military.attackers_alive(ctx)
	situation.attackers_sent = military.attackers_sent
	situation.has_target = military.has_target(ctx)
	situation.villagers_lost = villagers_lost
	return situation


func _track_losses() -> void:
	var now: int = ctx.census.villagers.size()
	if now < _last_villagers:
		villagers_lost += _last_villagers - now
	_last_villagers = now


func _record(player: PlayerState) -> void:
	if player.age > 1 and not metrics.age_seconds.has(player.age):
		metrics.age_seconds[player.age] = ctx.seconds()
		ctx.note("reached age %d" % player.age)
	if metrics.villagers_at_12 < 0 and ctx.seconds() >= METRIC_VILLAGERS_SECONDS:
		metrics.villagers_at_12 = ctx.census.villagers.size()
