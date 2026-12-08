class_name CombatResolver
extends RefCounted
## Resolves hits (COMBAT.md §2, §5, §7): direct strikes, projectiles in flight
## and area hits. Deaths and destructions are collected and processed at the
## end of the combat step, so every hit of a tick lands on a consistent world:
## a unit at 0 HP is ignored by later hits and removed once, in the same tick.

## A homing missile hits when its target is this close to where it lands.
const HIT_RADIUS: float = 0.75

var _dead_units: Array[int] = []
var _ruined_buildings: Array[int] = []
## Building id -> player whose hit brought it down (for plunder).
var _ruined_by: Dictionary[int, int] = {}


func strike_unit(world: World, attacker_def: UnitDef, attacker_id: int, attacker_owner: int, target: Entity,
		multiplier: float = 1.0, extra_melee: int = 0) -> void:
	if target.hp <= 0:
		return
	var amount: int = DamageCalculator.against_unit(attacker_def, target.def, multiplier, extra_melee)
	target.hp = maxi(target.hp - amount, 0)
	if attacker_id != 0 and TargetFinder.is_enemy(target.owner, attacker_owner):
		target.combat.last_attacker = attacker_id
	world.add_stat(&"damage_dealt", amount)
	world.push_event(&"unit_damaged", {"unit": target.id, "attacker": attacker_id, "amount": amount, "hp": target.hp})
	if target.hp == 0:
		_dead_units.append(target.id)


func strike_building(world: World, attacker_def: UnitDef, attacker_id: int, attacker_owner: int, building: Building,
		multiplier: float = 1.0, extra_melee: int = 0) -> void:
	if building.hp() <= 0:
		return
	var amount: int = DamageCalculator.against_building(attacker_def, building.def, multiplier, extra_melee)
	building.damage = mini(building.damage + amount, building.built_hp())
	world.add_stat(&"damage_dealt", amount)
	world.push_event(&"building_damaged", {"building": building.id, "attacker": attacker_id, "amount": amount,
		"hp": building.hp()})
	if building.hp() == 0:
		_ruined_buildings.append(building.id)
		_ruined_by[building.id] = attacker_owner


## Releases a missile from `attacker` at the target (exactly one of the two is not null).
func release(world: World, attacker: Entity, unit: Entity, building: Building) -> void:
	var aim: Vector2 = unit.position if unit != null else building.centre()
	var projectile: Projectile = world.projectiles.add(attacker.def, attacker.owner, attacker.position, aim)
	projectile.shooter = attacker.id
	projectile.target_unit = unit.id if unit != null else 0
	projectile.target_building = building.id if building != null else 0
	projectile.speed = attacker.def.projectile_speed * SimClock.TICK_SECONDS


## Moves every missile; those that arrive hit and leave the list.
func advance_projectiles(world: World, index: SpatialIndex) -> void:
	var landed: Array[Projectile] = []
	for projectile: Projectile in world.projectiles.get_all():
		projectile.previous_position = projectile.position
		var target: Entity = world.get_entity(projectile.target_unit) if projectile.target_unit != 0 else null
		if target != null and target.hp > 0 and not projectile.is_area():
			projectile.aim = target.position
		var to_aim: Vector2 = projectile.aim - projectile.position
		if to_aim.length() > projectile.speed:
			projectile.position += to_aim.normalized() * projectile.speed
			continue
		projectile.position = projectile.aim
		_land(world, index, projectile)
		landed.append(projectile)
	world.projectiles.remove_all(landed)


## Hits everything within the attacker's area radius of `centre`, own units
## included; damage falls off towards the edge (DamageCalculator.area_falloff).
func area_hit(world: World, index: SpatialIndex, attacker_def: UnitDef, attacker_id: int, attacker_owner: int,
		centre: Vector2) -> void:
	var radius: float = attacker_def.area_radius
	for bucket: Array in index.buckets_near(centre, radius):
		for unit: Entity in bucket:
			var distance: float = unit.position.distance_to(centre)
			if unit.hp > 0 and distance <= radius:
				strike_unit(world, attacker_def, attacker_id, attacker_owner, unit,
					DamageCalculator.area_falloff(distance, radius))
	for building: Building in world.get_buildings():
		var distance: float = TargetFinder.distance_to_building(centre, building)
		if distance <= radius:
			strike_building(world, attacker_def, attacker_id, attacker_owner, building,
				DamageCalculator.area_falloff(distance, radius))


## Removes the units and buildings destroyed this tick (in the order they fell).
func process_casualties(world: World) -> void:
	for unit_id: int in _dead_units:
		var entity: Entity = world.get_entity(unit_id)
		if entity != null:
			_kill(world, entity)
	for building_id: int in _ruined_buildings:
		var building: Building = world.get_building(building_id)
		if building == null:
			continue
		var destroyer: int = _ruined_by.get(building.id, 0)
		world.push_event(&"building_destroyed", {"building": building.id, "def": String(building.def.id),
			"owner": building.owner, "origin": [building.origin.x, building.origin.y], "destroyer": destroyer})
		world.add_stat(&"buildings_destroyed")
		_plunder(world, building, destroyer)
		world.remove_building(building.id)  # its production queue is lost with it
	_dead_units.clear()
	_ruined_buildings.clear()
	_ruined_by.clear()


## EffectDef PLUNDER: the destroyer gets back that share of the building's
## cost, rounded down (an enemy's building only; nothing if its stock is full).
func _plunder(world: World, building: Building, destroyer: int) -> void:
	var share: float = world.stats_of(destroyer).effect(EffectDef.Type.PLUNDER)
	var player: PlayerState = world.get_player(destroyer)
	if share <= 0.0 or player == null or not TargetFinder.is_enemy(building.owner, destroyer):
		return
	var loot: Dictionary[StringName, int] = {}
	for resource_type: StringName in building.def.cost:
		loot[resource_type] = floori(building.def.cost[resource_type] * share + 0.000001)
	if player.stock.add_all(loot):
		world.push_event(&"plundered", {"player": destroyer, "building": building.id,
			"loot": ResourceStock.amounts_to_dict(loot)})


func _land(world: World, index: SpatialIndex, projectile: Projectile) -> void:
	if projectile.is_area():
		area_hit(world, index, projectile.attacker_def, projectile.shooter, projectile.owner, projectile.aim)
		return
	if projectile.target_unit != 0:
		var target: Entity = world.get_entity(projectile.target_unit)
		if target != null and target.hp > 0 and target.position.distance_to(projectile.aim) <= HIT_RADIUS:
			strike_unit(world, projectile.attacker_def, projectile.shooter, projectile.owner, target)
		return
	var building: Building = world.get_building(projectile.target_building)
	if building != null:
		strike_building(world, projectile.attacker_def, projectile.shooter, projectile.owner, building)


## The unit leaves the world (its load is lost); a huntable animal leaves its carcass.
func _kill(world: World, entity: Entity) -> void:
	var cell: Vector2i = entity.get_cell()
	world.remove_entity(entity.id)
	var killer: Entity = world.get_entity(entity.combat.last_attacker)
	world.push_event(&"unit_died", {"unit": entity.id, "def": String(entity.def.id), "owner": entity.owner,
		"cell": [cell.x, cell.y], "position": [entity.position.x, entity.position.y],
		"killer": entity.combat.last_attacker, "killer_owner": killer.owner if killer != null else 0})
	world.add_stat(&"units_killed")
	if not entity.def.harvest_obstacle.is_empty():
		world.map.place_obstacle(entity.def.harvest_obstacle, cell)
