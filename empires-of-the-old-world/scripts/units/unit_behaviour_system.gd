class_name UnitBehaviourSystem
extends SimSystem
## Tick step 8: derives each unit's visible state from its activity. Today only
## movement exists; gathering, building and combat will plug in here as more
## states, without changing the navigation code.


func tick(world: World) -> void:
	for entity: Entity in world.get_entities():
		entity.state = state_of(entity)


static func state_of(entity: Entity) -> Entity.State:
	var loco: Locomotion = entity.locomotion
	if loco.stepping or loco.status == Locomotion.Status.FOLLOWING:
		return Entity.State.MOVING
	if loco.status == Locomotion.Status.WAITING or loco.status == Locomotion.Status.PATH_PENDING:
		return Entity.State.WAITING
	return Entity.State.IDLE
