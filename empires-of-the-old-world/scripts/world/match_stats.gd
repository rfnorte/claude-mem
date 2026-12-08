class_name MatchStats
extends RefCounted
## Per-player match statistics for the end screen (GDD §13, save v5): counters
## derived from the simulation events as they are pushed (units trained, lost
## and killed, buildings built, lost and razed, technologies, age times) and from
## deposits (resources gathered), plus a population/army timeline sampled every
## SAMPLE_TICKS. Pure data; the World records into it, nothing reads it in the
## simulation. Owner 0 (nature) is not counted.

const SAMPLE_TICKS: int = SimClock.TICK_RATE * 30
## Two hours of samples; later ones replace every other sample (halving detail).
const MAX_SAMPLES: int = 240
const COUNTERS: PackedStringArray = [
	"gathered_food", "gathered_wood", "gathered_stone", "gathered_gold",
	"units_trained", "units_lost", "units_killed", "buildings_built", "buildings_lost", "buildings_razed",
	"techs_researched",
]

## player id -> counter -> value.
var counters: Dictionary[int, Dictionary] = {}
## player id -> age -> tick it was reached.
var ages: Dictionary[int, Dictionary] = {}
## player id -> samples of [population, military units], every `sample_ticks`.
var timeline: Dictionary[int, Array] = {}
var sample_ticks: int = SAMPLE_TICKS


func add(player: int, counter: String, amount: int = 1) -> void:
	if player <= 0:
		return
	if not counters.has(player):
		counters[player] = {}
	var values: Dictionary = counters[player]
	values[counter] = _int(values.get(counter, 0)) + amount


func value(player: int, counter: String) -> int:
	var values: Dictionary = counters.get(player, {})
	return _int(values.get(counter, 0))


## Total gathered of all four resources.
func gathered(player: int) -> int:
	var total: int = 0
	for resource_type: String in ["food", "wood", "stone", "gold"]:
		total += value(player, "gathered_" + resource_type)
	return total


## Tick the player reached `age` (-1: not reached; the first age is tick 0).
func age_tick(player: int, age: int) -> int:
	if age <= PlayerState.FIRST_AGE:
		return 0
	var reached: Dictionary = ages.get(player, {})
	return _int(reached.get(age, -1))


## Counts one simulation event (kills: the owner of the victim's last attacker).
func record(event: Dictionary) -> void:
	var type: StringName = event.get("type", &"")
	match type:
		&"unit_trained":
			add(_int(event.get("player", 0)), "units_trained")
		&"unit_died":
			var victim_owner: int = event.get("owner", 0)
			add(victim_owner, "units_lost")
			var killer_owner: int = _int(event.get("killer_owner", 0))
			if victim_owner > 0 and killer_owner != victim_owner:  # hunting is not a kill
				add(killer_owner, "units_killed")
		&"building_completed":
			add(_int(event.get("player", 0)), "buildings_built")
		&"building_destroyed":
			add(_int(event.get("owner", 0)), "buildings_lost")
			if _int(event.get("destroyer", 0)) != _int(event.get("owner", 0)):
				add(_int(event.get("destroyer", 0)), "buildings_razed")
		&"tech_researched":
			add(_int(event.get("player", 0)), "techs_researched")
		&"age_reached":
			var player: int = event.get("player", 0)
			if player > 0:
				if not ages.has(player):
					ages[player] = {}
				var reached: Dictionary = ages[player]
				reached[_int(event.get("age", 0))] = _int(event.get("tick", 0))


## Appends one [population, military] sample per player; past MAX_SAMPLES every
## other sample is dropped and the interval doubles, so the timeline stays short.
func sample(populations: Dictionary[int, Vector2i]) -> void:
	for player: int in populations:
		if player <= 0:
			continue
		if not timeline.has(player):
			timeline[player] = []
		var at: Vector2i = populations[player]
		var samples: Array = timeline[player]
		samples.append([at.x, at.y])
	var longest: int = 0
	for samples: Array in timeline.values():
		longest = maxi(longest, samples.size())
	if longest > MAX_SAMPLES:
		for player: int in timeline:
			var samples: Array = timeline[player]
			var kept: Array = []
			for index: int in range(0, samples.size(), 2):
				kept.append(samples[index])
			timeline[player] = kept
		sample_ticks *= 2


func is_sample_tick(tick: int) -> bool:
	return tick > 0 and tick % sample_ticks == 0


## Called by World.tick(): samples [population used, military units] on schedule.
func after_tick(world: World) -> void:
	if not is_sample_tick(world.tick_count):
		return
	var populations: Dictionary[int, Vector2i] = {}
	for player_id: int in world.players:
		populations[player_id] = Vector2i(world.players[player_id].population_used, 0)
	for entity: Entity in world.get_entities():
		if populations.has(entity.owner) and entity.def.carry_capacity == 0 and entity.def.population_cost > 0:
			populations[entity.owner] += Vector2i(0, 1)
	sample(populations)


func to_dict() -> Dictionary:
	var data: Dictionary = {"sample_ticks": sample_ticks, "players": {}}
	var players: Array[int] = []
	for player: int in counters.keys() + ages.keys() + timeline.keys():
		if not players.has(player):
			players.append(player)
	players.sort()
	var saved: Dictionary = data["players"]
	for player: int in players:
		var reached: Dictionary = {}
		var player_ages: Dictionary = ages.get(player, {})
		for age: int in player_ages:
			reached[str(age)] = player_ages[age]
		var player_counters: Dictionary = counters.get(player, {})
		var samples: Array = timeline.get(player, [])
		saved[str(player)] = {"counters": player_counters.duplicate(), "ages": reached, "timeline": samples.duplicate(true)}
	return data


## Null when the data is malformed (negative counters, unknown counters, bad samples).
static func from_dict(data: Dictionary) -> MatchStats:
	var stats: MatchStats = MatchStats.new()
	stats.sample_ticks = maxi(_int(data.get("sample_ticks", SAMPLE_TICKS)), 1)
	var players: Dictionary = data.get("players", {})
	for key: String in players:
		var player: int = key.to_int()
		var entry: Dictionary = players[key] if players[key] is Dictionary else {}
		if player <= 0 or not _load_player(stats, player, entry):
			return null
	return stats


## A saved or event number as int (JSON numbers arrive as floats); 0 otherwise.
static func _int(raw: Variant) -> int:
	if raw is int or raw is float or raw is bool:
		var number: int = raw
		return number
	return 0


static func _load_player(stats: MatchStats, player: int, entry: Dictionary) -> bool:
	var saved_counters: Dictionary = entry.get("counters", {})
	for counter: String in saved_counters:
		var amount: int = _int(saved_counters[counter])
		if not COUNTERS.has(counter) or amount < 0:
			return false
		stats.add(player, counter, amount)
	var saved_ages: Dictionary = entry.get("ages", {})
	var reached: Dictionary = {}
	for age_key: String in saved_ages:
		reached[age_key.to_int()] = _int(saved_ages[age_key])
	if not reached.is_empty():
		stats.ages[player] = reached
	var samples: Array = []
	for row: Variant in entry.get("timeline", []):
		var pair: Array = row if row is Array else []
		if pair.size() != 2:
			return false
		samples.append([_int(pair[0]), _int(pair[1])])
	if not samples.is_empty():
		stats.timeline[player] = samples
	return true
