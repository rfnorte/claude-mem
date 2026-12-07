class_name UnitBehaviourSystem
extends SimSystem
## Tick step after Combat: derives each unit's visible state from its
## activity: a retreat first, then movement (chasing when it has a target),
## then the attack and the work order (gathering/building when at work).


func tick(world: World) -> void:
	for entity: Entity in world.get_entities():
		entity.state = state_of(entity)


static func state_of(entity: Entity) -> Entity.State:
	var loco: Locomotion = entity.locomotion
	var combat: Combat = entity.combat
	if combat.retreating:
		return Entity.State.RETREATING
	if loco.stepping or loco.status == Locomotion.Status.FOLLOWING:
		return Entity.State.CHASING if combat.has_target() else Entity.State.MOVING
	if loco.status == Locomotion.Status.WAITING or loco.status == Locomotion.Status.PATH_PENDING:
		return Entity.State.WAITING
	if combat.has_target():
		return Entity.State.ATTACKING
	var work: Work = entity.work
	if work.phase == Work.Phase.WORKING:
		if work.task == Work.Task.GATHER:
			return Entity.State.GATHERING
		if work.task == Work.Task.BUILD:
			return Entity.State.BUILDING
	return Entity.State.IDLE
