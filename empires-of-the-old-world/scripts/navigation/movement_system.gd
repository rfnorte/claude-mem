class_name MovementSystem
extends SimSystem
## Tick step 7: moves units along their paths cell by cell (NAVIGATION.md §5).
## A step claims the next cell before entering it and releases the previous
## cell at the midpoint, so two units never stand on, or walk into, the same
## cell. When the next cell is taken the unit, in this order:
##  1. swaps places with an idle unit (which then walks back to its cell);
##  2. swaps with a unit that wants its cell (head-on);
##  3. swaps with a waiting unit that has waited clearly less than itself (the
##     other keeps a valid path, one cell longer) - this breaks waiting chains;
##  4. waits; after REPATH_WAIT_TICKS it asks for a detour avoiding that cell;
##  5. after GIVE_UP_TICKS without moving: settles where it is when within
##     SETTLE_RADIUS of its destination, otherwise gives up (UnitStuck).
## Entities are processed in id order: the result is deterministic.

const REPATH_WAIT_TICKS: int = 8
const GIVE_UP_TICKS: int = 100
## A swap with a waiting unit needs this many more blocked ticks than the other (no ping-pong).
const SWAP_PRIORITY_MARGIN: int = 4
## Chebyshev distance to the destination within which a blocked unit settles instead of failing.
const SETTLE_RADIUS: int = 2
const EPSILON: float = 0.000001

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func tick(world: World) -> void:
	for entity: Entity in world.get_entities():
		_move(world, entity)


func _move(world: World, entity: Entity) -> void:
	var loco: Locomotion = entity.locomotion
	var time_left: float = SimClock.TICK_SECONDS
	var moved: bool = false
	while time_left > EPSILON:
		if loco.stepping:
			time_left = _advance_step(world, entity, time_left)
			moved = true
			continue
		if loco.status != Locomotion.Status.FOLLOWING and loco.status != Locomotion.Status.WAITING:
			break
		if loco.path.is_empty():
			navigator.arrive(world, entity)
			break
		if not _begin_step(world, entity):
			break
	if moved:
		loco.blocked_ticks = 0
	elif loco.status == Locomotion.Status.WAITING:
		loco.blocked_ticks += 1
		if loco.blocked_ticks >= GIVE_UP_TICKS:
			_resolve_blocked(world, entity)


## Moves towards step_to for up to `time_left` seconds; returns the unused time.
func _advance_step(world: World, entity: Entity, time_left: float) -> float:
	var loco: Locomotion = entity.locomotion
	var target: Vector2 = Entity.cell_centre(loco.step_to)
	var speed: float = entity.def.speed * (1.0 + entity.combat.boost_speed) / maxf(world.map.get_terrain(loco.step_to).move_cost, 0.1)
	var remaining: float = entity.position.distance_to(target)
	var reach: float = speed * time_left
	if reach >= remaining:
		entity.position = target
		loco.stepping = false
		world.occupancy.release_occupant(loco.step_from, entity.id)
		return time_left - remaining / speed
	entity.position += (target - entity.position) * (reach / remaining)
	var half_step: float = Entity.cell_centre(loco.step_from).distance_to(target) * 0.5
	if remaining - reach <= half_step:
		world.occupancy.release_occupant(loco.step_from, entity.id)
	return 0.0


## Tries to start the step to path[0]; false when the unit must wait or repath.
func _begin_step(world: World, entity: Entity) -> bool:
	var loco: Locomotion = entity.locomotion
	var from: Vector2i = entity.get_cell()
	var next: Vector2i = loco.path[0]
	if not _step_allowed(world.map, from, next):
		world.add_stat(&"repaths_static")
		navigator.request_path(entity)
		return false
	var occupant_id: int = world.occupancy.occupant(next)
	if occupant_id == UnitOccupancy.NONE or occupant_id == entity.id:
		_start_step(world, entity, next)
		return true
	var other: Entity = world.get_entity(occupant_id)
	if other != null and _try_swap(world, entity, other, from, next):
		return true
	_wait(world, entity, next, other != null and other.locomotion.stepping)
	return false


func _try_swap(world: World, entity: Entity, other: Entity, from: Vector2i, next: Vector2i) -> bool:
	var other_loco: Locomotion = other.locomotion
	if other_loco.stepping:
		return false
	if not other_loco.is_active():
		_start_step(world, entity, next)
		_push_aside(world, other, next, from)
		return true
	var wants_my_cell: bool = other_loco.status != Locomotion.Status.PATH_PENDING \
			and not other_loco.path.is_empty() and other_loco.path[0] == from
	if wants_my_cell:
		_start_step(world, entity, next)
		_start_step(world, other, from)
		world.add_stat(&"swaps")
		return true
	var waited_longer: bool = other_loco.status == Locomotion.Status.WAITING \
			and entity.locomotion.blocked_ticks > other_loco.blocked_ticks + SWAP_PRIORITY_MARGIN
	if waited_longer:
		other_loco.path.push_front(next)
		other_loco.path.push_front(from)
		_start_step(world, entity, next)
		_start_step(world, other, from)
		world.add_stat(&"priority_swaps")
		return true
	return false


func _resolve_blocked(world: World, entity: Entity) -> void:
	var offset: Vector2i = (entity.get_cell() - entity.locomotion.destination).abs()
	if maxi(offset.x, offset.y) <= SETTLE_RADIUS:
		world.add_stat(&"settled_near")
		navigator.arrive(world, entity)
	else:
		navigator.give_up(world, entity)


func _start_step(world: World, entity: Entity, next: Vector2i) -> void:
	var loco: Locomotion = entity.locomotion
	loco.path.pop_front()
	loco.stepping = true
	loco.step_from = entity.get_cell()
	loco.step_to = next
	loco.status = Locomotion.Status.FOLLOWING
	loco.wait_ticks = 0
	world.occupancy.set_occupant(next, entity.id)


## An idle unit steps from `home` into `to` to let another unit through, then
## walks back to `home` unless another unit is heading there.
func _push_aside(world: World, other: Entity, home: Vector2i, to: Vector2i) -> void:
	var loco: Locomotion = other.locomotion
	loco.stepping = true
	loco.step_from = home
	loco.step_to = to
	world.occupancy.set_occupant(to, other.id)
	world.add_stat(&"pushes")
	if world.occupancy.destination_owner(home) == UnitOccupancy.NONE:
		loco.destination = home
		world.occupancy.set_destination(home, other.id)
		loco.path = [home]
		loco.status = Locomotion.Status.FOLLOWING


## A blocker that is stepping is about to free (or settle on) the cell, so
## waiting for it does not count towards a detour.
func _wait(world: World, entity: Entity, next: Vector2i, blocker_moving: bool) -> void:
	var loco: Locomotion = entity.locomotion
	loco.status = Locomotion.Status.WAITING
	if blocker_moving:
		return
	loco.wait_ticks += 1
	if loco.wait_ticks >= REPATH_WAIT_TICKS:
		loco.wait_ticks = 0
		loco.avoid_cell = next
		loco.repaths += 1
		world.add_stat(&"repaths")
		navigator.request_path(entity)


## Adjacent, walkable, and a diagonal does not cut a blocked corner.
static func _step_allowed(map: WorldMap, from: Vector2i, next: Vector2i) -> bool:
	var delta: Vector2i = next - from
	if absi(delta.x) > 1 or absi(delta.y) > 1 or not map.is_walkable(next):
		return false
	if delta.x != 0 and delta.y != 0:
		return map.is_walkable(Vector2i(from.x + delta.x, from.y)) and map.is_walkable(Vector2i(from.x, from.y + delta.y))
	return true
