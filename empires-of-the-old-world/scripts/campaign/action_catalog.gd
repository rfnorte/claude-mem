class_name ActionCatalog
extends RefCounted
## The closed catalogue of mission actions (CAMPAIGN.md §2.2). Actions that
## change the world submit Commands (scenario commands, or orders on behalf of
## the side that owns the tagged units); the others change the mission state
## or push events for the interface. A new kind is added here, with its
## references in FIELDS (checked by MissionValidator) and a unit test.

## kind -> what must resolve: "target" kinds as in ConditionCatalog, plus
## "dialogue", "note", "codex", "unit", "area", "tag", "player" and "text".
const FIELDS: Dictionary[StringName, PackedStringArray] = {
	&"show_dialogue": ["dialogue"],
	&"reveal_objective": ["objective"],
	&"complete_objective": ["objective"],
	&"fail_objective": ["objective"],
	&"spawn_units": ["unit", "area", "player"],
	&"give_resources": ["resource", "player"],
	&"transfer_units": ["tag"],
	&"attack": ["tag", "player"],
	&"move_units": ["tag", "area"],
	&"set_variable": ["variable"],
	&"add_variable": ["variable"],
	&"start_timer": ["timer", "text"],
	&"stop_timer": ["timer"],
	&"focus_camera": ["area"],
	&"history_event": ["note"],
	&"unlock_codex": ["codex"],
	&"enable_trigger": ["trigger"],
	&"disable_trigger": ["trigger"],
	&"victory": ["text"],
	&"defeat": ["text"],
}


static func is_known(kind: StringName) -> bool:
	return FIELDS.has(kind)


static func run(runner: MissionRunner, action: ActionDef) -> void:
	var state: MissionState = runner.state
	var world: World = runner.world
	match action.kind:
		&"show_dialogue":
			if not state.dialogues_seen.has(action.target):
				state.dialogues_seen.append(action.target)
			var dialogue: DialogueDef = runner.mission.get_dialogue(action.target)
			world.push_event(&"mission_dialogue", {"dialogue": String(action.target), "pause": dialogue != null and dialogue.pause})
		&"reveal_objective":
			if state.objective(action.target) == MissionState.Objective.HIDDEN:
				runner.set_objective(action.target, MissionState.Objective.ACTIVE)
		&"complete_objective":
			runner.set_objective(action.target, MissionState.Objective.COMPLETED)
		&"fail_objective":
			runner.set_objective(action.target, MissionState.Objective.FAILED)
		&"set_variable":
			state.variables[action.target] = action.value
		&"add_variable":
			state.variables[action.target] = state.variables.get(action.target, 0.0) + action.value
		&"enable_trigger", &"disable_trigger":
			state.enabled[action.target] = action.kind == &"enable_trigger"
		&"victory":
			runner.end(MissionState.Outcome.VICTORY, action.text_key)
		&"defeat":
			runner.end(MissionState.Outcome.DEFEAT, action.text_key)
		_:
			_run_world(runner, action)


## Actions on the world (commands) and on the presentation (events).
static func _run_world(runner: MissionRunner, action: ActionDef) -> void:
	var state: MissionState = runner.state
	var world: World = runner.world
	match action.kind:
		&"spawn_units":
			var count: int = runner.scaled_count(action.value) if action.scaled else maxi(roundi(action.value), 1)
			runner.submit.call(SpawnUnitsCommand.new(action.player, action.target, runner.area_cell(action.area), count, action.tag))
		&"give_resources":
			runner.submit.call(GrantResourcesCommand.new(action.player, action.target, roundi(action.value)))
		&"transfer_units":
			runner.submit.call(TransferUnitsCommand.new(action.tag, action.player))
		&"attack":
			_attack(runner, action)
		&"move_units":
			_move(runner, action)
		&"start_timer":
			var end_tick: int = world.tick_count + roundi(action.value * SimClock.TICK_RATE)
			state.timers[action.target] = [end_tick, action.text_key]
			world.push_event(&"mission_timer", {"timer": String(action.target), "end_tick": end_tick, "label": action.text_key})
		&"stop_timer":
			state.timers.erase(action.target)
			world.push_event(&"mission_timer", {"timer": String(action.target), "end_tick": -1, "label": ""})
		&"focus_camera":
			var cell: Vector2i = runner.area_cell(action.area)
			world.push_event(&"mission_camera", {"cell": [cell.x, cell.y]})
		&"history_event":
			world.push_event(&"mission_history", {"note": String(action.target)})
		&"unlock_codex":
			runner.unlock_codex(action.target)


## The tagged units (grouped by owner) attack the asset of `action.player`
## nearest to them; when it has nothing left they stay where they are.
static func _attack(runner: MissionRunner, action: ActionDef) -> void:
	var world: World = runner.world
	for owner: int in _by_owner(world, action.tag):
		var group: PackedInt32Array = _ids_of(world, action.tag, owner)
		var centre: Vector2 = _centre(world, group)
		var target_unit: Entity = null
		var best: float = INF
		for entity: Entity in world.get_entities():
			if entity.owner == action.player and entity.hp > 0 and entity.position.distance_squared_to(centre) < best:
				best = entity.position.distance_squared_to(centre)
				target_unit = entity
		var target_building: Building = null
		for building: Building in world.get_buildings():
			if building.owner == action.player and VictorySystem.is_relevant(building) \
					and building.centre().distance_squared_to(centre) < best:
				best = building.centre().distance_squared_to(centre)
				target_building = building
		if target_building != null:
			runner.submit.call(AttackCommand.new(owner, group, 0, target_building.id))
		elif target_unit != null:
			runner.submit.call(AttackCommand.new(owner, group, target_unit.id, 0))


static func _move(runner: MissionRunner, action: ActionDef) -> void:
	for owner: int in _by_owner(runner.world, action.tag):
		runner.submit.call(MoveCommand.new(owner, _ids_of(runner.world, action.tag, owner), runner.area_cell(action.area)))


static func _by_owner(world: World, tag: StringName) -> Array[int]:
	var owners: Array[int] = []
	for entity: Entity in world.tags.units(world, tag):
		if not owners.has(entity.owner):
			owners.append(entity.owner)
	return owners


static func _ids_of(world: World, tag: StringName, owner: int) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for entity: Entity in world.tags.units(world, tag):
		if entity.owner == owner:
			ids.append(entity.id)
	return ids


static func _centre(world: World, ids: PackedInt32Array) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for unit_id: int in ids:
		sum += world.get_entity(unit_id).position
	return sum / maxf(ids.size(), 1.0)
