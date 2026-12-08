class_name AICensus
extends RefCounted
## What an AI owns, counted once per decision (one pass over entities and
## buildings) and shared by its managers: villagers by task and resource,
## army, buildings by type (foundations included), queued units and
## technologies. Own assets only — knowing them is not cheating.

var villagers: Array[Entity] = []
var idle_villagers: Array[Entity] = []
## Gatherers per resource type and the entities themselves.
var gatherers: Dictionary[StringName, Array] = {}
var builders: int = 0
var army: Array[Entity] = []
var army_strength: float = 0.0
var buildings: Array[Building] = []
## Building id -> own buildings of that def (finished and foundations).
var by_def: Dictionary[StringName, Array] = {}
## Unfinished own buildings nobody is building.
var unattended: Array[Building] = []
## Unit/tech id -> count queued in own buildings.
var queued: Dictionary[StringName, int] = {}
## Unit id -> own living units (queued ones are in `queued`).
var units: Dictionary[StringName, int] = {}
var town_center: Building = null


func refresh(world: World, player_id: int) -> void:
	_clear()
	var building_workers: Dictionary[int, int] = {}
	for entity: Entity in world.get_entities():
		if entity.owner != player_id or entity.hp <= 0:
			continue
		units[entity.def.id] = units.get(entity.def.id, 0) + 1
		if entity.def.can_build:
			_count_villager(entity, building_workers)
		elif entity.def.tags.has(&"military"):
			army.append(entity)
			army_strength += AIKnowledge.unit_strength(entity.def, entity.hp)
	for building: Building in world.get_buildings():
		if building.owner != player_id:
			continue
		buildings.append(building)
		var list: Array = by_def.get(building.def.id, [])
		list.append(building)
		by_def[building.def.id] = list
		if not building.complete and not building_workers.has(building.id):
			unattended.append(building)
		if building.complete and building.def.id == &"building.town_center" and town_center == null:
			town_center = building
		for item: StringName in building.queue:
			queued[item] = queued.get(item, 0) + 1


func count_buildings(def_id: StringName) -> int:
	var list: Array = by_def.get(def_id, [])
	return list.size()


func finished(def_id: StringName) -> Array[Building]:
	var result: Array[Building] = []
	for building: Building in by_def.get(def_id, []):
		if building.complete:
			result.append(building)
	return result


func gatherer_count(resource_type: StringName) -> int:
	var list: Array = gatherers.get(resource_type, [])
	return list.size()


## Own units of `unit_id` alive or queued.
func unit_total(unit_id: StringName) -> int:
	return units.get(unit_id, 0) + queued.get(unit_id, 0)


## Takes up to `count` villagers nearest to `point` for a job: idle ones
## first, then gatherers (taken ones leave the idle list).
func take_workers(point: Vector2, count: int) -> PackedInt32Array:
	var pool: Array[Entity] = idle_villagers.duplicate()
	if pool.size() < count:
		for entity: Entity in villagers:
			if entity.work.task == Work.Task.GATHER:
				pool.append(entity)
	pool.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da: float = a.position.distance_squared_to(point)
		var db: float = b.position.distance_squared_to(point)
		return da < db or (da == db and a.id < b.id))
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in pool:
		if ids.size() >= count:
			break
		ids.append(entity.id)
		idle_villagers.erase(entity)
	return ids


## True when `point` is within `distance` cells of a finished own building
## (a unit there has nowhere closer to retreat to).
func near_building(point: Vector2, distance: float) -> bool:
	for building: Building in buildings:
		if not building.complete or building.def.id == &"building.farm":
			continue
		var rect: Rect2 = Rect2(building.rect()).grow(distance)
		if rect.has_point(point):
			return true
	return false


func base_centre() -> Vector2:
	if town_center != null:
		return town_center.centre()
	if not buildings.is_empty():
		return buildings[0].centre()
	return villagers[0].position if not villagers.is_empty() else Vector2.ZERO


func _count_villager(entity: Entity, building_workers: Dictionary[int, int]) -> void:
	villagers.append(entity)
	var work: Work = entity.work
	match work.task:
		Work.Task.GATHER, Work.Task.DEPOSIT:
			var resource_type: StringName = work.resource_type if work.resource_type != &"" else work.carry_type
			var list: Array = gatherers.get(resource_type, [])
			list.append(entity)
			gatherers[resource_type] = list
		Work.Task.BUILD:
			builders += 1
			building_workers[work.target_id] = building_workers.get(work.target_id, 0) + 1
		_:
			if entity.state == Entity.State.IDLE:
				idle_villagers.append(entity)


func _clear() -> void:
	villagers.clear()
	idle_villagers.clear()
	gatherers.clear()
	builders = 0
	army.clear()
	army_strength = 0.0
	buildings.clear()
	by_def.clear()
	unattended.clear()
	queued.clear()
	units.clear()
	town_center = null
