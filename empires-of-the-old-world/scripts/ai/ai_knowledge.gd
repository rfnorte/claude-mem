class_name AIKnowledge
extends RefCounted
## What one AI knows of the world (AI.md §3): only what its own units (sight
## of their def) and finished buildings (GameRules.building_sight) see now,
## plus memory — enemy buildings seen (until seen gone), the enemy army mix
## and strength seen, the explored sectors and the natural resource sites in
## them (each sector is catalogued once, when first explored). No omniscience: every query of an
## enemy goes through `refresh` (.claude/rules/ai.md).
## Cost: one pass over the entities and buildings per refresh; observers are
## bucketed in SECTOR-cell sectors so a target is only tested against the
## observers of the 3×3 sectors around it.

## Sector side in cells (≥ the longest sight, so 3×3 sectors cover it).
const SECTOR: int = 8
## Remembered enemy strength decays by this per refresh when nothing is seen.
const STRENGTH_DECAY: float = 0.98
const MIX_DECAY: float = 0.95

var player_id: int
## Enemy units seen by the last refresh (ids; check hp before use).
var visible_enemies: PackedInt32Array = PackedInt32Array()
## Huntable animals in sight (ids), by the last refresh.
var visible_animals: PackedInt32Array = PackedInt32Array()
## Enemies seen near an own building (threats to the base), by the last refresh.
var threats: PackedInt32Array = PackedInt32Array()
## Remembered enemy buildings: id -> {"def": StringName, "cell": Vector2i, "owner": int}.
var known_buildings: Dictionary[int, Dictionary] = {}
## Enemy army composition seen (unit id -> remembered count).
var enemy_mix: Dictionary[StringName, float] = {}
## Natural resource sites found while exploring: resource type -> map object ids.
var resource_sites: Dictionary[StringName, PackedInt32Array] = {}
## Estimated strength of the enemy army (see unit_strength).
var enemy_strength: float = 0.0
## Cell where an enemy was last seen (NO_CELL before the first sighting): the
## hunt for a beaten enemy's last villager starts there.
var last_enemy_cell: Vector2i = Locomotion.NO_CELL
## Strength of the enemies threatening the base.
var threat_strength: float = 0.0

var _sectors: Vector2i
var _world: World = null
var _catalogued: Dictionary[int, bool] = {}
## Obstacles placed after their sector was catalogued (carcasses): ids from here
## on are checked each refresh; those not seen yet wait in _unseen_sites.
var _next_site_id: int = 0
var _unseen_sites: PackedInt32Array = PackedInt32Array()
## After a load the explored sectors are catalogued again on the next refresh.
var _pending_catalogue: bool = false
var _explored: PackedByteArray = PackedByteArray()
## World tick at which each sector was last within sight (for the hunt).
var _seen_at: PackedInt32Array = PackedInt32Array()
var _now: int = 0
var _near_base: PackedByteArray = PackedByteArray()
## Sector index -> observers [x, y, sight², ...] (reused between refreshes).
var _observers: Dictionary[int, PackedFloat32Array] = {}


func _init(owner_id: int, map_size: Vector2i) -> void:
	player_id = owner_id
	_sectors = Vector2i(ceili(map_size.x / float(SECTOR)), ceili(map_size.y / float(SECTOR)))
	_explored.resize(_sectors.x * _sectors.y)
	_seen_at.resize(_sectors.x * _sectors.y)
	_seen_at.fill(-1)  # never seen: staler than anything seen at tick 0
	_near_base.resize(_sectors.x * _sectors.y)


## Military strength of one unit: √(hit points × damage per second). Linear in
## the number of units, so armies compare by sums.
static func unit_strength(def: UnitDef, hp: int = -1) -> float:
	if def == null or not def.tags.has(&"military"):
		return 0.0
	var dps: float = (def.attack_melee + def.attack_pierce + 1.0) / maxf(def.attack_cooldown, 0.1)
	return sqrt(maxf(hp if hp >= 0 else def.max_hp, 1.0) * dps)


func refresh(world: World, defend_radius: float) -> void:
	_world = world
	_now = world.tick_count
	if _pending_catalogue:
		_pending_catalogue = false
		for index: int in _explored.size():
			if _explored[index] == 1:
				_catalogue(Vector2i(index % _sectors.x, index / _sectors.x))
	_collect_observers(world)
	_find_new_sites(world)
	_mark_base(world, defend_radius)
	visible_enemies.clear()
	visible_animals.clear()
	threats.clear()
	threat_strength = 0.0
	var seen_strength: float = 0.0
	var seen_mix: Dictionary[StringName, int] = {}
	for entity: Entity in world.get_entities():
		if entity.owner == player_id or entity.hp <= 0 or not sees(entity.position, 0.0):
			continue
		if entity.owner <= 0:
			if entity.def.tags.has(&"huntable"):
				visible_animals.append(entity.id)
			continue
		visible_enemies.append(entity.id)
		last_enemy_cell = Vector2i(entity.position.floor())
		var strength: float = unit_strength(entity.def, entity.hp)
		seen_strength += strength
		if strength > 0.0:
			seen_mix[entity.def.id] = seen_mix.get(entity.def.id, 0) + 1
		if _near_base[_sector_index(entity.position)] == 1:
			threats.append(entity.id)
			threat_strength += strength
	enemy_strength = maxf(seen_strength, enemy_strength * STRENGTH_DECAY)
	for unit_id: StringName in enemy_mix.keys():
		enemy_mix[unit_id] *= MIX_DECAY
	for unit_id: StringName in seen_mix:
		var remembered: float = enemy_mix.get(unit_id, 0.0)
		enemy_mix[unit_id] = maxf(remembered, seen_mix[unit_id])
	_refresh_buildings(world)


## True when a point is within the sight of an own unit or building (+ `slack`).
func sees(point: Vector2, slack: float) -> bool:
	var sector: Vector2i = _sector_of(point)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = sector + Vector2i(dx, dy)
			if cell.x < 0 or cell.y < 0 or cell.x >= _sectors.x or cell.y >= _sectors.y:
				continue
			var observers: PackedFloat32Array = _observers.get(cell.y * _sectors.x + cell.x, PackedFloat32Array())
			for index: int in range(0, observers.size(), 3):
				var reach: float = sqrt(observers[index + 2]) + slack
				if point.distance_squared_to(Vector2(observers[index], observers[index + 1])) <= reach * reach:
					return true
	return false


func is_explored(cell: Vector2i) -> bool:
	return _explored[_sector_index(Vector2(cell))] == 1


func explored_share() -> float:
	return _explored.count(1) / float(maxi(_explored.size(), 1))


## Centre cell of the unexplored sector nearest to `from` (NO_CELL when all are explored).
func nearest_unexplored(from: Vector2i) -> Vector2i:
	var best: Vector2i = Locomotion.NO_CELL
	var best_distance: int = 1 << 30
	for index: int in _explored.size():
		if _explored[index] == 1:
			continue
		var centre: Vector2i = Vector2i(index % _sectors.x, index / _sectors.x) * SECTOR + Vector2i(SECTOR / 2, SECTOR / 2)
		var distance: int = (centre - from).length_squared()
		if distance < best_distance:
			best = centre
			best_distance = distance
	return best


## Centre cell of the sector out of sight for longest (ties: nearest to `from`);
## where an army hunts once the whole map is explored and no building is known.
func stalest_sector(from: Vector2i) -> Vector2i:
	var best: Vector2i = Locomotion.NO_CELL
	var best_key: Vector2i = Vector2i(1 << 30, 1 << 30)
	for index: int in _seen_at.size():
		var centre: Vector2i = Vector2i(index % _sectors.x, index / _sectors.x) * SECTOR + Vector2i(SECTOR / 2, SECTOR / 2)
		var key: Vector2i = Vector2i(_seen_at[index], (centre - from).length_squared())
		if key.x < best_key.x or (key.x == best_key.x and key.y < best_key.y):
			best = centre
			best_key = key
	return best


## Remembered enemy building nearest to `from` (0 when none is known).
func nearest_known_building(from: Vector2) -> int:
	var best_id: int = 0
	var best_distance: float = INF
	for building_id: int in known_buildings:
		var cell: Vector2i = known_buildings[building_id]["cell"]
		var distance: float = Vector2(cell).distance_squared_to(from)
		if distance < best_distance or (distance == best_distance and building_id < best_id):
			best_id = building_id
			best_distance = distance
	return best_id


func to_dict() -> Dictionary:
	var buildings: Array = []
	for building_id: int in known_buildings:
		var entry: Dictionary = known_buildings[building_id]
		var cell: Vector2i = entry["cell"]
		var def_id: StringName = entry["def"]
		buildings.append([building_id, String(def_id), cell.x, cell.y, entry["owner"]])
	var mix: Dictionary = {}
	for unit_id: StringName in enemy_mix:
		mix[String(unit_id)] = enemy_mix[unit_id]
	return {"explored": Marshalls.raw_to_base64(_explored), "buildings": buildings, "mix": mix,
		"strength": enemy_strength, "seen_at": Array(_seen_at), "last_enemy": [last_enemy_cell.x, last_enemy_cell.y],
		"sites": _sites_to_dict()}


## The resource catalogue in the order it was found (F10): which source the AI
## picks among equals depends on that order, and forgotten (depleted or blocked)
## sites must stay forgotten, so it is saved rather than rebuilt from `explored`.
func _sites_to_dict() -> Dictionary:
	var by_type: Dictionary = {}
	for resource_type: StringName in resource_sites:
		by_type[String(resource_type)] = Array(resource_sites[resource_type])
	var catalogued: Array = _catalogued.keys()
	catalogued.sort()
	return {"by_type": by_type, "catalogued": catalogued, "next": _next_site_id, "unseen": Array(_unseen_sites)}


func _load_sites(data: Dictionary) -> void:
	resource_sites.clear()
	var by_type: Dictionary = data.get("by_type", {})
	for key: Variant in by_type:
		var ids: Array = by_type[key]
		resource_sites[StringName(str(key))] = PackedInt32Array(ids)
	_catalogued.clear()
	for entry: Variant in data.get("catalogued", []):
		var object_id: int = entry
		_catalogued[object_id] = true
	_next_site_id = data.get("next", 0)
	var unseen: Array = data.get("unseen", [])
	_unseen_sites = PackedInt32Array(unseen)
	_pending_catalogue = false


func load_dict(data: Dictionary) -> void:
	var explored: PackedByteArray = Marshalls.base64_to_raw(str(data.get("explored", "")))
	if explored.size() == _explored.size():
		_explored = explored
		_pending_catalogue = true  # a save without the catalogue (before F10) rebuilds it
	var sites: Variant = data.get("sites")
	if sites is Dictionary:
		_load_sites(sites as Dictionary)
	known_buildings.clear()
	for entry: Variant in data.get("buildings", []):
		var row: Array = entry
		var building_id: int = row[0]
		var x: int = row[2]
		var y: int = row[3]
		var owner_id: int = row[4]
		known_buildings[building_id] = {"def": StringName(str(row[1])), "cell": Vector2i(x, y), "owner": owner_id}
	enemy_mix.clear()
	var mix: Dictionary = data.get("mix", {})
	for key: Variant in mix:
		var count: float = mix[key]
		enemy_mix[StringName(str(key))] = count
	enemy_strength = data.get("strength", 0.0)
	var seen_at: Array = data.get("seen_at", [])
	if seen_at.size() == _seen_at.size():
		for index: int in seen_at.size():
			var at: int = seen_at[index]
			_seen_at[index] = at
	var last: Array = data.get("last_enemy", [])
	if last.size() == 2:
		var x: int = last[0]
		var y: int = last[1]
		last_enemy_cell = Vector2i(x, y)


# --- Internals -----------------------------------------------------------------------------

func _collect_observers(world: World) -> void:
	_observers.clear()
	for entity: Entity in world.get_entities():
		if entity.owner == player_id and entity.hp > 0:
			_add_observer(entity.position, entity.def.sight)
	var sight: float = world.rules.building_sight
	for building: Building in world.get_buildings():
		if building.owner == player_id and building.complete:
			_add_observer(building.centre(), sight + building.def.footprint.x * 0.5)


func _add_observer(point: Vector2, sight: float) -> void:
	var index: int = _sector_index(point)
	var observers: PackedFloat32Array = _observers.get(index, PackedFloat32Array())
	observers.append_array([point.x, point.y, sight * sight])
	_observers[index] = observers
	var reach: int = ceili(sight / SECTOR)
	var sector: Vector2i = _sector_of(point)
	for dy: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			var cell: Vector2i = sector + Vector2i(dx, dy)
			if cell.x >= 0 and cell.y >= 0 and cell.x < _sectors.x and cell.y < _sectors.y \
					and dx * dx + dy * dy <= reach * reach:
				var sector_index: int = cell.y * _sectors.x + cell.x
				_seen_at[sector_index] = _now
				if _explored[sector_index] == 0:
					_explored[sector_index] = 1
					_catalogue(cell)


## Picks up resource obstacles placed since the last refresh (a carcass left
## by a hunt) once they are in sight; the ones not seen yet are kept waiting.
func _find_new_sites(world: World) -> void:
	if _next_site_id == 0:
		_next_site_id = world.map.next_obstacle_id()
	for object_id: int in range(_next_site_id, world.map.next_obstacle_id()):
		_unseen_sites.append(object_id)
	_next_site_id = world.map.next_obstacle_id()
	var index: int = _unseen_sites.size() - 1
	while index >= 0:
		var obstacle: MapObstacle = world.map.get_obstacle(_unseen_sites[index])
		if obstacle == null or not obstacle.def.is_resource() or _catalogued.has(obstacle.id):
			_unseen_sites.remove_at(index)
		elif sees(Vector2(obstacle.origin) + Vector2(0.5, 0.5), 0.0):
			_add_site(obstacle)
			_unseen_sites.remove_at(index)
		index -= 1


## Adds the natural resource sites of a newly explored sector.
func _catalogue(sector: Vector2i) -> void:
	var origin: Vector2i = sector * SECTOR
	for y: int in range(origin.y, origin.y + SECTOR):
		for x: int in range(origin.x, origin.x + SECTOR):
			var cell: Vector2i = Vector2i(x, y)
			var obstacle: MapObstacle = _world.map.get_obstacle_at(cell) if _world.map.in_bounds(cell) else null
			if obstacle == null or _catalogued.has(obstacle.id) or not obstacle.def.is_resource() \
					or _world.get_building(obstacle.id) != null:
				continue
			_add_site(obstacle)


func _add_site(obstacle: MapObstacle) -> void:
	_catalogued[obstacle.id] = true
	var sites: PackedInt32Array = resource_sites.get(obstacle.def.resource_type, PackedInt32Array())
	sites.append(obstacle.id)
	resource_sites[obstacle.def.resource_type] = sites


## Forgets a depleted site.
func forget_site(resource_type: StringName, object_id: int) -> void:
	var sites: PackedInt32Array = resource_sites.get(resource_type, PackedInt32Array())
	var index: int = sites.find(object_id)
	if index >= 0:
		sites.remove_at(index)
		resource_sites[resource_type] = sites


func _mark_base(world: World, radius: float) -> void:
	_near_base.fill(0)
	var reach: int = ceili(radius / SECTOR)
	for building: Building in world.get_buildings():
		if building.owner != player_id:
			continue
		var sector: Vector2i = _sector_of(building.centre())
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				var cell: Vector2i = sector + Vector2i(dx, dy)
				if cell.x >= 0 and cell.y >= 0 and cell.x < _sectors.x and cell.y < _sectors.y:
					_near_base[cell.y * _sectors.x + cell.x] = 1


## Remembers enemy buildings in sight and forgets the ones seen gone.
func _refresh_buildings(world: World) -> void:
	for building: Building in world.get_buildings():
		if building.owner <= 0 or building.owner == player_id or building.def.is_resource():
			continue
		if sees(building.centre(), building.def.footprint.x * 0.5):
			known_buildings[building.id] = {"def": building.def.id, "cell": building.origin, "owner": building.owner}
	for building_id: int in known_buildings.keys():
		var cell: Vector2i = known_buildings[building_id]["cell"]
		if world.get_building(building_id) == null and sees(Vector2(cell) + Vector2(0.5, 0.5), 0.0):
			known_buildings.erase(building_id)


func _sector_of(point: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(point.x / SECTOR), 0, _sectors.x - 1), clampi(floori(point.y / SECTOR), 0, _sectors.y - 1))


func _sector_index(point: Vector2) -> int:
	var sector: Vector2i = _sector_of(point)
	return sector.y * _sectors.x + sector.x
