class_name PlayerProgress
extends RefCounted
## Moves a player's existing state onto its effective defs after they were
## rebuilt (ADR-040): units take the new def (an upgraded unit becomes the new
## type, keeping the damage it had taken), buildings take theirs (hit points
## follow from the def), queued units become their latest upgrade.


static func repoint(world: World, player_id: int) -> void:
	var stats: PlayerStats = world.stats_of(player_id)
	for entity: Entity in world.get_entities():
		if entity.owner == player_id:
			_repoint_unit(entity, stats.unit(stats.current_unit(entity.def.id)))
	for building: Building in world.get_buildings():
		if building.owner != player_id:
			continue
		building.def = stats.building(building.def.id)
		for slot: int in building.queue.size():
			if world.unit_defs.has_id(building.queue[slot]):
				building.queue[slot] = stats.current_unit(building.queue[slot])


## The unit keeps the hit points it had lost: a +15 HP bonus heals 15.
static func _repoint_unit(entity: Entity, new_def: UnitDef) -> void:
	if new_def == null or new_def == entity.def or entity.hp <= 0:
		return
	var lost: int = entity.def.max_hp - entity.hp
	entity.def = new_def
	entity.hp = clampi(new_def.max_hp - lost, 1, new_def.max_hp)
