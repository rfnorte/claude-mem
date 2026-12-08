extends SceneTree
## AI vs AI matches, headless (AI.md §8, TESTING_STRATEGY §ai_soak): plays full
## matches and prints one line of metrics per AI plus a summary. Exit code 1
## when an AI stalled or a match failed to start or rejected commands exceed
## REJECTED_LIMIT. Usage:
##   godot --headless --path . -s res://tests/ai_soak/run_ai_matches.gd -- \
##     [--matches=20] [--minutes=25] [--levels=normal,normal] [--size=96] [--seed=1]
##     [--template=continental] [--log]   (--log prints every AI's decision log)

const REJECTED_LIMIT: float = 0.02
## An AI alive (AI.md §8) that issued no command and whose progress (villagers, army,
## buildings, technologies, age, stock) did not grow for this long is stalled.
const STALL_SECONDS: float = 60.0
## ... while it could pay for a villager or a unit of its profile (AI.md §8:
## "com recursos disponíveis"; a crushed player whose stock buys nothing is not stalled).
const CIVS: Array[StringName] = [&"civ.byzantine", &"civ.viking", &"civ.mongol", &"civ.chinese"]

var matches: int = 20
var minutes: float = 25.0
var levels: Array[StringName] = [&"normal", &"normal"]
var map_size: int = 96
var first_seed: int = 1
var template: MapRequest.Template = MapRequest.Template.CONTINENTAL
var print_log: bool = false

var _wins: Dictionary[int, int] = {}
var _ms_total: float = 0.0
var _ms_count: int = 0
var _worst_p99: float = 0.0
var _durations: float = 0.0
## Player -> rejection reason -> count, for the current match.
var _rejections: Dictionary[int, Dictionary] = {}


func _init() -> void:
	_read_options()
	var failures: int = 0
	for index: int in matches:
		if not _play(first_seed + index):
			failures += 1
	print("summary: %d matches %s vs %s, %d failed, winners %s, mean duration %s, AI mean %.3f ms/tick, worst p99 %.2f ms" % [
		matches, levels[0], levels[1], failures, _wins, _clock(_durations / maxf(matches, 1.0)),
		_ms_total / maxf(_ms_count, 1.0), _worst_p99])
	quit(1 if failures > 0 else 0)


func _read_options() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--matches="):
			matches = value.to_int()
		elif arg.begins_with("--minutes="):
			minutes = value.to_float()
		elif arg.begins_with("--levels="):
			var parts: PackedStringArray = value.split(",")
			levels = [StringName(parts[0]), StringName(parts[mini(1, parts.size() - 1)])]
		elif arg.begins_with("--size="):
			map_size = value.to_int()
		elif arg.begins_with("--seed="):
			first_seed = value.to_int()
		elif arg.begins_with("--template="):
			template = MapRequest.parse_template(value, template)
		elif arg == "--log":
			print_log = true


## Plays one match; false when it failed (no start, stalled AI, too many rejections).
func _play(match_seed: int) -> bool:
	var request: MapRequest = MapRequest.new(template, Vector2i(map_size, map_size), match_seed)
	var civs: Array[StringName] = [CIVS[match_seed % CIVS.size()], CIVS[(match_seed + 1) % CIVS.size()]]
	var sim: MatchSimulation = MatchStart.ai_match(request, levels, civs)
	if sim == null:
		print("match seed %d: no two connected starts" % match_seed)
		return false
	var limit: int = roundi(minutes * 60.0 / SimClock.TICK_SECONDS)
	var winner: int = -1
	var last_progress: Dictionary[int, int] = {}
	var last_issued: Dictionary[int, int] = {}
	var last_command_tick: Dictionary[int, int] = {}
	var last_tick: Dictionary[int, int] = {}
	_rejections.clear()
	var stalled: Dictionary[int, bool] = {}
	var started: int = Time.get_ticks_msec()
	var tick: int = 0
	while tick < limit and winner < 0:
		sim.step(1)
		tick += 1
		if tick % 20 != 0:
			continue
		winner = _drain(sim)
		for ai: AIPlayer in sim.ais:
			var progress: int = _progress(sim, ai.player_id)
			if progress > last_progress.get(ai.player_id, -1):
				last_tick[ai.player_id] = tick
			last_progress[ai.player_id] = progress  # growth since the last sample counts, even after losses
			if ai.ctx.commands_issued != last_issued.get(ai.player_id, -1):
				last_issued[ai.player_id] = ai.ctx.commands_issued
				last_command_tick[ai.player_id] = tick
			var progressed: int = last_tick.get(ai.player_id, 0)
			var commanded: int = last_command_tick.get(ai.player_id, 0)
			var quiet: int = tick - maxi(progressed, commanded)
			if quiet * SimClock.TICK_SECONDS > STALL_SECONDS and not sim.victory.is_defeated(ai.player_id) \
					and _can_buy_something(sim, ai):
				stalled[ai.player_id] = true
	var seconds: float = tick * SimClock.TICK_SECONDS
	_wins[winner] = _wins.get(winner, 0) + 1
	_durations += seconds
	print("match seed %d %s vs %s (%s vs %s): winner %s at %s, %d ticks in %.1f s" % [match_seed, levels[0], levels[1],
		civs[0], civs[1], str(winner) if winner >= 0 else "none", _clock(seconds), tick,
		(Time.get_ticks_msec() - started) / 1000.0])
	var ok: bool = stalled.is_empty()
	for ai: AIPlayer in sim.ais:
		ok = _report(sim, ai, tick, stalled.has(ai.player_id)) and ok
	return ok


## -1 while the match runs, else the winner (0 = nobody). Tallies rejections.
func _drain(sim: MatchSimulation) -> int:
	var winner: int = -1
	for event: Dictionary in sim.world.drain_events():
		if event["type"] == &"match_ended":
			winner = event["winner"]
		elif event["type"] == &"command_rejected":
			var player_id: int = event["player"]
			var key: String = "%s:%s" % [event["command"], event["reason"]]
			var reasons: Dictionary = _rejections.get(player_id, {})
			var count: int = reasons.get(key, 0)
			reasons[key] = count + 1
			_rejections[player_id] = reasons
	return winner


## Grows while a player develops: villagers, army, buildings, research, age, stock.
func _progress(sim: MatchSimulation, player_id: int) -> int:
	var player: PlayerState = sim.world.get_player(player_id)
	var assets: int = 0
	for entity: Entity in sim.world.get_entities():
		if entity.owner == player_id:
			assets += 1
	for building: Building in sim.world.get_buildings():
		if building.owner == player_id:
			assets += 1
	return assets * 1000 + player.researched.size() * 100 + player.age * 10000 + player.stock.total() / 50


func _can_buy_something(sim: MatchSimulation, ai: AIPlayer) -> bool:
	var player: PlayerState = sim.world.get_player(ai.player_id)
	if player.population_room() <= 0:
		return false
	var stock: ResourceStock = player.stock
	var units: Array[StringName] = [&"unit.villager"]
	units.append_array(ai.ctx.profile.army_units)
	for unit_id: StringName in units:
		var def: UnitDef = sim.world.unit_def_for(ai.player_id, unit_id)
		if def != null and TechTree.unit_status(sim.world, ai.player_id, unit_id) == TechTree.OK \
				and stock.can_afford(def.cost) and _has_trainer(sim, ai.player_id, unit_id):
			return true
	return false


func _has_trainer(sim: MatchSimulation, player_id: int, unit_id: StringName) -> bool:
	for building: Building in sim.world.get_buildings():
		if building.owner == player_id and building.complete and building.def.trains.has(unit_id):
			return true
	return false


## Prints one AI's metrics; false when its rejected commands exceed the limit.
func _report(sim: MatchSimulation, ai: AIPlayer, ticks: int, stalled: bool) -> bool:
	var stats: Dictionary[StringName, float] = sim.world.stats
	var sent: float = stats.get(CommandSystem.player_stat(&"commands", ai.player_id), 0.0)
	var rejected: float = stats.get(CommandSystem.player_stat(&"commands_rejected", ai.player_id), 0.0)
	var share: float = rejected / maxf(sent, 1.0)
	var costs: PackedInt32Array = ai.metrics.costs.duplicate()
	costs.sort()
	var p99: float = costs[mini(costs.size() - 1, floori(costs.size() * 0.99))] / 1000.0 if not costs.is_empty() else 0.0
	var per_tick: float = ai.metrics.usec_total / 1000.0 / maxf(ticks, 1.0)
	_ms_total += per_tick
	_ms_count += 1
	_worst_p99 = maxf(_worst_p99, p99)
	var player: PlayerState = sim.world.get_player(ai.player_id)
	var census: AICensus = ai.ctx.census
	print(("  P%d %s [%s] age %d · age2 %s age3 %s · vil@12 %d · first attack %s · attacks %d (failed %d) · "
		+ "vil %d army %d bld %d · cmds %d rejected %.1f%% · idle %.1f · AI %.3f ms/tick p99 %.2f max %.2f%s") % [
		ai.player_id, ai.difficulty, AIStrategy.state_name(ai.ctx.state), player.age,
		_clock(ai.metrics.age_time(2)), _clock(ai.metrics.age_time(3)),
		ai.metrics.villagers_at_12, _clock(ai.metrics.first_attack), ai.metrics.attacks, ai.metrics.failed_attacks,
		census.villagers.size(), census.army.size(), census.buildings.size(), roundi(sent), share * 100.0,
		ai.metrics.idle_average(), per_tick, p99, ai.metrics.usec_max / 1000.0, " STALLED" if stalled else ""])
	if share > 0.0:
		print("    rejected: ", _rejections.get(ai.player_id, {}))
	if print_log:
		print("    phases (ms): ", _phases(ai.metrics))
		for entry: String in ai.ctx.decisions:
			print("    ", entry)
	return share <= REJECTED_LIMIT


func _phases(metrics: AIMetrics) -> String:
	var parts: PackedStringArray = []
	for phase: StringName in metrics.phase_usec:
		parts.append("%s %.0f" % [phase, metrics.phase_usec[phase] / 1000.0])
	return ", ".join(parts)


func _clock(seconds: float) -> String:
	if seconds < 0.0:
		return "-"
	return "%d:%02d" % [floori(seconds / 60.0), floori(seconds) % 60]
