class_name UnitBehaviourSystem
extends SimSystem
## Tick step 8: derives each unit's visible state from its activity: movement
## first, then the work order (gathering/building when at work). Combat will
## plug in here as more states, without changing the navigation code.


func tick(world: World) -> void:
	for entity: Entity in world.get_entities():
		entity.state = state_of(entity)


static func state_of(entity: Entity) -> Entity.State:
	var loco: Locomotion = entity.locomotion
	if loco.stepping or loco.status == Locomotion.Status.FOLLOWING:
		return Entity.State.MOVING
	if loco.status == Locomotion.Status.WAITING or loco.status == Locomotion.Status.PATH_PENDING:
		return Entity.State.WAITING
	var work: Work = entity.work
	if work.phase == Work.Phase.WORKING:
		if work.task == Work.Task.GATHER:
			return Entity.State.GATHERING
		if work.task == Work.Task.BUILD:
			return Entity.State.BUILDING
	return Entity.State.IDLE
