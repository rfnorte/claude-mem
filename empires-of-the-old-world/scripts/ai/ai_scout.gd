class_name AIScout
extends RefCounted
## Exploration of an AI (AI.md §3): from profile.scout_delay on, it sends its
## fastest free soldier — or, early on, one villager — to the unexplored
## sectors, first where the map's symmetry puts the enemy start (the same
## guess a player makes), for at most TRIP_SECONDS; then waits
## profile.rescout_interval before the next trip. A profile that never scouts
## (scout_delay < 0) only has the guess.

## Longest scouting trip (s); a villager scout goes back to work afterwards.
const TRIP_SECONDS: float = 75.0
## Villagers the AI keeps working before it lends one to scouting.
const MIN_VILLAGERS: int = 6

var scout_id: int = 0
var trip_ends: float = 0.0
var next_trip: float = -1.0


func run(ctx: AIContext, military: AIMilitary) -> void:
	_update_guess(ctx, military)
	if ctx.profile.scout_delay < 0.0:
		return
	var now: float = ctx.seconds()
	if next_trip < 0.0:
		next_trip = ctx.profile.scout_delay
	var scout: Entity = ctx.world.get_entity(scout_id) if scout_id != 0 else null
	if scout != null and (scout.hp <= 0 or scout.owner != ctx.player_id):
		scout = null
	if scout_id != 0 and (scout == null or now >= trip_ends):
		_end_trip(ctx, scout)
		military.scout_id = 0
		return
	if scout == null:
		if now >= next_trip:
			_start_trip(ctx, military)
		return
	if scout.state == Entity.State.IDLE:
		_next_waypoint(ctx, scout, military)


func to_dict() -> Dictionary:
	return {"scout": scout_id, "ends": trip_ends, "next": next_trip}


func load_dict(data: Dictionary) -> void:
	scout_id = data.get("scout", 0)
	trip_ends = data.get("ends", 0.0)
	next_trip = data.get("next", -1.0)


# --- Internals -----------------------------------------------------------------------------

## Mirror of the own start through the map centre until something better is known.
func _update_guess(ctx: AIContext, military: AIMilitary) -> void:
	if not ctx.knowledge.known_buildings.is_empty():
		return
	var size: Vector2i = ctx.world.map.get_size()
	if military.enemy_guess == Locomotion.NO_CELL:
		var base: Vector2i = Vector2i(ctx.census.base_centre().floor())
		military.enemy_guess = size - Vector2i.ONE - base
		ctx.note("enemy expected around %s" % military.enemy_guess)
	elif ctx.knowledge.is_explored(military.enemy_guess):
		var next: Vector2i = ctx.knowledge.nearest_unexplored(military.enemy_guess)
		if next == Locomotion.NO_CELL and ctx.knowledge.sees(Vector2(military.enemy_guess), 0.0):
			next = _hunt(ctx, military.enemy_guess)
		if next != Locomotion.NO_CELL and next != military.enemy_guess:
			military.enemy_guess = next
			ctx.note("hunting the enemy around %s" % next)


## Map explored, nothing at the guess: where the enemy was last seen, else the
## sector out of sight for longest (a beaten enemy's villager rebuilds there).
func _hunt(ctx: AIContext, guess: Vector2i) -> Vector2i:
	var last: Vector2i = ctx.knowledge.last_enemy_cell
	if last != Locomotion.NO_CELL and not ctx.knowledge.sees(Vector2(last), 0.0):
		return last
	return ctx.knowledge.stalest_sector(guess)


func _start_trip(ctx: AIContext, military: AIMilitary) -> void:
	var scout: Entity = _fastest_free_soldier(ctx, military)
	if scout == null and ctx.census.villagers.size() >= MIN_VILLAGERS:
		var picked: PackedInt32Array = ctx.census.take_workers(ctx.census.base_centre(), 1)
		scout = ctx.world.get_entity(picked[0]) if not picked.is_empty() else null
	if scout == null:
		next_trip = ctx.seconds() + ctx.profile.rescout_interval * 0.25
		return
	scout_id = scout.id
	military.scout_id = scout.id
	trip_ends = ctx.seconds() + TRIP_SECONDS
	ctx.note("scouting with %s %d" % [scout.def.id, scout.id])
	_next_waypoint(ctx, scout, military)


func _next_waypoint(ctx: AIContext, scout: Entity, military: AIMilitary) -> void:
	var target: Vector2i = military.enemy_guess
	if target == Locomotion.NO_CELL or ctx.knowledge.is_explored(target):
		target = ctx.knowledge.nearest_unexplored(scout.get_cell())
	if target == Locomotion.NO_CELL:
		return
	ctx.issue(MoveCommand.new(ctx.player_id, PackedInt32Array([scout.id]), target, false))


func _end_trip(ctx: AIContext, scout: Entity) -> void:
	if scout != null:
		ctx.issue(RetreatCommand.new(ctx.player_id, PackedInt32Array([scout.id])), "scouting trip over")
	scout_id = 0
	next_trip = ctx.seconds() + ctx.profile.rescout_interval


func _fastest_free_soldier(ctx: AIContext, military: AIMilitary) -> Entity:
	var in_attack: Dictionary[int, bool] = {}
	for group: PackedInt32Array in military.groups:
		for unit_id: int in group:
			in_attack[unit_id] = true
	var best: Entity = null
	for entity: Entity in ctx.census.army:
		if not in_attack.has(entity.id) and entity.state == Entity.State.IDLE \
				and (best == null or entity.def.speed > best.def.speed):
			best = entity
	return best
