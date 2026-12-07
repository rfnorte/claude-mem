extends GutTest
## World: entities, reservations, events, persistence and state hash.

var _world: World
var _villager: UnitDef


func before_each() -> void:
	_world = World.new(WorldMap.create_default(Vector2i(20, 20)), World.load_unit_defs())
	_villager = _world.unit_defs.get_by_id(&"unit.villager") as UnitDef


func test_villager_def_matches_balance() -> void:
	assert_not_null(_villager)
	assert_eq(_villager.max_hp, 25)
	assert_almost_eq(_villager.speed, 1.8, 0.001)
	assert_true(_villager.tags.has(&"villager"))


func test_add_and_remove_units() -> void:
	watch_signals(_world)
	var a: Entity = _world.add_unit(_villager, 1, Vector2i(3, 4))
	var b: Entity = _world.add_unit(_villager, 2, Vector2i(5, 4))
	assert_eq([a.id, b.id], [1, 2])
	assert_signal_emit_count(_world, "entity_added", 2)
	assert_eq(a.get_cell(), Vector2i(3, 4))
	assert_eq(a.position, Vector2(3.5, 4.5))
	assert_eq(_world.occupancy.occupant(Vector2i(3, 4)), a.id)
	assert_true(_world.remove_entity(a.id))
	assert_false(_world.remove_entity(a.id))
	assert_eq(_world.occupancy.occupant(Vector2i(3, 4)), UnitOccupancy.NONE)
	assert_eq(_world.entity_count(), 1)
	assert_eq(_world.add_unit(_villager, 1, Vector2i(1, 1)).id, 3, "ids are never reused")


func test_events_are_drained_once() -> void:
	_world.push_event(&"ping", {"value": 3})
	var events: Array[Dictionary] = _world.drain_events()
	assert_eq(events.size(), 1)
	var event: Dictionary = events[0]
	var event_type: StringName = event["type"]
	var value: int = event["value"]
	assert_eq(event_type, &"ping")
	assert_eq(value, 3)
	assert_true(_world.drain_events().is_empty())


func test_round_trip_restores_state_and_reservations() -> void:
	var a: Entity = _world.add_unit(_villager, 1, Vector2i(2, 2))
	_world.add_unit(_villager, 1, Vector2i(9, 9))
	a.locomotion.status = Locomotion.Status.FOLLOWING
	a.locomotion.destination = Vector2i(6, 2)
	a.locomotion.path = [Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2)]
	a.locomotion.stepping = true
	a.locomotion.step_from = Vector2i(2, 2)
	a.locomotion.step_to = Vector2i(3, 2)
	a.locomotion.queued_targets = [Vector2i(1, 1)]
	a.position = Vector2(2.7, 2.5)
	_world.rebuild_occupancy()
	_world.tick_count = 42
	var json: String = JSON.stringify(_world.to_dict())
	var parsed: Dictionary = JSON.parse_string(json)
	var restored: World = World.from_dict(parsed, _world.map.terrains, _world.map.obstacle_defs, _world.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.state_hash(), _world.state_hash())
	assert_eq(restored.entity_count(), 2)
	assert_eq(restored.occupancy.occupant(Vector2i(2, 2)), a.id, "before the midpoint the from-cell is held")
	assert_eq(restored.occupancy.occupant(Vector2i(3, 2)), a.id)
	assert_eq(restored.occupancy.destination_owner(Vector2i(6, 2)), a.id)
	var loco: Locomotion = restored.get_entity(a.id).locomotion
	assert_eq(loco.path, a.locomotion.path)
	assert_eq(loco.queued_targets, [Vector2i(1, 1)])
	assert_eq(restored.add_unit(_villager, 1, Vector2i(0, 0)).id, 3)


func test_from_dict_rejects_invalid_data() -> void:
	assert_null(World.from_dict({}, _world.map.terrains, _world.map.obstacle_defs, _world.unit_defs))
	var data: Dictionary = _world.to_dict()
	data["entities"] = [{"id": 1, "def": "unit.unknown", "position": [1.5, 1.5]}]
	assert_null(World.from_dict(data, _world.map.terrains, _world.map.obstacle_defs, _world.unit_defs))


func test_state_hash_changes_with_positions() -> void:
	var a: Entity = _world.add_unit(_villager, 1, Vector2i(2, 2))
	var before: String = _world.state_hash()
	a.position += Vector2(0.1, 0.0)
	assert_ne(_world.state_hash(), before)
