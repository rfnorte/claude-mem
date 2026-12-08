class_name WorldCodec
extends RefCounted
## Save format of the World (TECHNICAL_ARCHITECTURE §11): JSON-compatible
## dictionaries, def ids as strings, entities by id. Loading order matters
## since v4 (F6): players first, so their effective defs exist before the
## units, buildings and missiles that use them are restored.


static func encode(world: World) -> Dictionary:
	var entity_list: Array[Dictionary] = []
	for entity: Entity in world.get_entities():
		entity_list.append(entity.to_dict())
	var data: Dictionary = {
		"version": World.SAVE_VERSION, "tick": world.tick_count, "next_entity_id": world.get_next_entity_id(),
		"map": world.map.to_dict(), "entities": entity_list,
	}
	data.merge(economy_dict(world))
	data["projectiles"] = world.projectiles.to_dict()
	data["match_stats"] = world.match_stats.to_dict()
	data["tags"] = world.tags.to_dict()
	return data


## Null when the data is invalid (unknown defs, inconsistent references, out-of-range values).
static func decode(data: Dictionary, terrains: DefCatalog, obstacles: DefCatalog, unit_catalog: DefCatalog) -> World:
	var version: int = data.get("version", 0)
	var map_data: Dictionary = data.get("map", {})
	var world_map: WorldMap = WorldMap.from_dict(map_data, terrains, obstacles)
	if version < 1 or version > World.SAVE_VERSION or world_map == null:
		return null
	var world: World = World.new(world_map, unit_catalog)
	world.tick_count = data.get("tick", 0)
	if not _load_players(world, data, version) or not _load_entities(world, data):
		return null
	if not _load_buildings(world, data) or not _load_resources(world, data):
		return null
	var projectile_data: Dictionary = data.get("projectiles", {})
	if not world.projectiles.load_dict(projectile_data, unit_catalog):
		return null
	for projectile: Projectile in world.projectiles.get_all():
		projectile.attacker_def = world.unit_def_for(projectile.owner, projectile.attacker_def.id)
	var stats_data: Dictionary = data.get("match_stats", {})  # v4 and older: none, counting starts on load
	var restored_stats: MatchStats = MatchStats.from_dict(stats_data)
	if restored_stats == null:
		return null
	world.match_stats = restored_stats
	var tag_data: Dictionary = data.get("tags", {})  # v5 and older: no tags
	var restored_tags: EntityTags = EntityTags.from_dict(tag_data)
	if restored_tags == null:
		return null
	world.tags = restored_tags
	var next_id: int = data.get("next_entity_id", 1)
	world.finish_restore(next_id)
	return world


## Players, buildings and harvested sources (v2+ part of the save), in id order.
static func economy_dict(world: World) -> Dictionary:
	var player_ids: Array[int] = world.players.keys()
	player_ids.sort()
	var player_list: Array[Dictionary] = []
	for player_id: int in player_ids:
		player_list.append(world.players[player_id].to_dict())
	var building_list: Array[Dictionary] = []
	for building: Building in world.get_buildings():
		building_list.append(building.to_dict())
	var harvested: Dictionary[int, int] = world.harvested_sources()
	var source_ids: Array[int] = harvested.keys()
	source_ids.sort()
	var resources: Array = []
	for source_id: int in source_ids:
		resources.append([source_id, harvested[source_id]])
	return {"players": player_list, "buildings": building_list, "resources": resources}


## Players with a known civilization and techs; their effective defs are built here.
## Saves older than v4 come from builds without ages, where the whole roster
## could be trained: their players continue in the last age (no civilization,
## nothing researched), so nothing they could do before is taken away.
static func _load_players(world: World, data: Dictionary, version: int) -> bool:
	for entry: Variant in data.get("players", []):
		var player_data: Dictionary = entry
		var player: PlayerState = PlayerState.from_dict(player_data)
		if player == null or world.players.has(player.id):
			return false
		if not player.civ.is_empty() and not world.civ_defs.has_id(player.civ):
			return false
		for tech_id: StringName in player.researched:
			if not world.tech_defs.has_id(tech_id):
				return false
		if version < 4:
			player.age = PlayerState.LAST_AGE
		player.stock.limit = world.rules.stock_limit
		world.players[player.id] = player
		world.refresh_player(player.id)
	return true


static func _load_entities(world: World, data: Dictionary) -> bool:
	for entry: Variant in data.get("entities", []):
		var entity_data: Dictionary = entry
		var entity: Entity = Entity.from_dict(entity_data, world.unit_defs)
		if entity == null or world.has_entity(entity.id):
			return false
		entity.def = world.unit_def_for(entity.owner, entity.def.id)
		if entity.hp > entity.def.max_hp:
			return false
		world.restore_entity(entity)
	return true


## Buildings on their map objects, with the owner's defs, valid damage and queues.
static func _load_buildings(world: World, data: Dictionary) -> bool:
	for entry: Variant in data.get("buildings", []):
		var building_data: Dictionary = entry
		var building: Building = Building.from_dict(building_data, world.map.obstacle_defs)
		var obstacle: MapObstacle = world.map.get_obstacle(building.id) if building != null else null
		if obstacle == null or obstacle.def.id != building.def.id or obstacle.origin != building.origin:
			return false
		building.def = world.building_def_for(building.owner, building.def.id)
		if building.damage >= building.built_hp():
			return false
		for item_id: StringName in building.queue:
			if not queue_item_valid(world, building, item_id):
				return false
		if building.paid.is_empty():
			for item_id: StringName in building.queue:  # older saves: the cost of the def
				building.paid.append(queued_cost(world, building.owner, item_id))
		if building.paid.size() != building.queue.size():
			return false
		world.restore_building(building)
	return true


static func _load_resources(world: World, data: Dictionary) -> bool:
	for entry: Variant in data.get("resources", []):
		var pair: Array = entry
		var source_id: int = pair[0] if pair.size() == 2 else 0
		var left: int = pair[1] if pair.size() == 2 else 0
		var source: ObstacleDef = world.source_def(source_id)
		if source == null or not source.is_resource() or left <= 0 or left > source.resource_amount:
			return false
		world.restore_resource_left(source_id, left)
	return true


## Cost of a queue item (unit or technology) for `owner`.
static func queued_cost(world: World, owner: int, item_id: StringName) -> Dictionary[StringName, int]:
	if world.tech_defs.has_id(item_id):
		return world.tech_def_for(owner, item_id).cost
	return world.unit_def_for(owner, item_id).cost


## A queued unit of one of the building's lines, or a technology it researches.
static func queue_item_valid(world: World, building: Building, item_id: StringName) -> bool:
	if building.def.researches.has(item_id):
		return world.tech_defs.has_id(item_id)
	var unit_def: UnitDef = world.unit_defs.get_by_id(item_id) as UnitDef
	return unit_def != null and building.def.trains.has(unit_def.line_id())
