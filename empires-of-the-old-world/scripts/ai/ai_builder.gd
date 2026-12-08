class_name AIBuilder
extends RefCounted
## Spending plan of an AI (AI.md §5): each decision builds a wish list —
## houses, the next build-order step, the next age, drop-offs and farms,
## production buildings, technologies — ranks it by the strategic state, cuts
## it at profile.planning_depth and buys in order. A planning profile
## (saves_for_priority) stops at the first wish it cannot afford and keeps the
## money for it (ctx.shortfall steers gathering); a careless one buys whatever
## it can afford now. Placement: AIBasePlanner.

const TOWN_CENTER: StringName = &"building.town_center"
const HOUSE: StringName = &"building.house"
const FARM: StringName = &"building.farm"
const MILL: StringName = &"building.mill"
const DROPOFFS: Dictionary[StringName, StringName] = {
	&"wood": &"building.lumber_camp", &"gold": &"building.mining_camp", &"stone": &"building.mining_camp",
}
## Buildings tried, in order, to meet an age's building requirement.
const AGE_BUILDINGS: Array[StringName] = [&"building.mill", &"building.lumber_camp", &"building.mining_camp",
	&"building.barracks", &"building.blacksmith", &"building.archery_range", &"building.stable",
	&"building.siege_workshop"]
## Farms under construction at once (more when several farmers lack one).
const MAX_FARMS_BUILDING: int = 2
## Gatherers of a type sampled to judge the walk to their drop-off.
const DROPOFF_SAMPLE: int = 5
## Rings (cells) searched: near a resource, around mills/town centre for farms, around the base.
const NEAR_DISTANCE: int = 8
const FARM_DISTANCE: int = 10
const BASE_MIN_DISTANCE: int = 4
const BASE_MAX_DISTANCE: int = 16
## A building that found no room is not tried again for this long (s).
const NO_ROOM_SECONDS: float = 20.0

## Footprints placed by this decision (not yet in the world).
var _planned: Array[Rect2i] = []
## Building id -> match second until which it is not placed (no room found).
var _no_room_until: Dictionary[StringName, float] = {}


class Wish:
	var kind: BuildOrderStep.Kind
	var item: StringName
	var priority: int
	var reason: String
	var anchor: Vector2i = Locomotion.NO_CELL

	func _init(wish_kind: BuildOrderStep.Kind, wish_item: StringName, wish_priority: int, why: String) -> void:
		kind = wish_kind
		item = wish_item
		priority = wish_priority
		reason = why


func run(ctx: AIContext) -> void:
	var wishes: Array[Wish] = plan(ctx)
	_planned.clear()
	var reserved: Dictionary[StringName, bool] = {}
	for wish: Wish in wishes:
		var cost: Dictionary[StringName, int] = _cost(ctx, wish)
		if _touches(cost, reserved):
			continue  # would spend what a more important wish is saving
		if not ctx.can_afford(cost):
			if ctx.profile.saves_for_priority:
				ctx.add_shortfall(cost)
				for resource_type: StringName in cost:
					reserved[resource_type] = true
			continue
		if ctx.budget.can_spend():
			_buy(ctx, wish, cost)


## The ranked wish list, cut at the profile's planning depth.
func plan(ctx: AIContext) -> Array[Wish]:
	var wishes: Array[Wish] = []
	var at_war: bool = ctx.state in [AIStrategy.State.MILITARY_PREP, AIStrategy.State.ATTACK]
	_wish_house(ctx, wishes)
	if ctx.state == AIStrategy.State.DEFENSE:
		if not _has_production(ctx):
			_wish_production(ctx, wishes, true)  # a base under attack needs somewhere to train
	else:
		_wish_build_order(ctx, wishes)
		_wish_age(ctx, wishes)
		_wish_dropoffs(ctx, wishes)
		_wish_production(ctx, wishes, at_war)
		_wish_techs(ctx, wishes, ctx.profile.eco_techs, 40 if at_war else 65)
		_wish_techs(ctx, wishes, ctx.profile.military_techs, 55 if at_war else 30)
	wishes.sort_custom(func(a: Wish, b: Wish) -> bool: return a.priority > b.priority)
	if wishes.size() > ctx.profile.planning_depth:
		wishes.resize(ctx.profile.planning_depth)
	return wishes


func _wish_house(ctx: AIContext, wishes: Array[Wish]) -> void:
	var player: PlayerState = ctx.player()
	if player.population_cap >= ctx.world.rules.population_max or _unfinished(ctx, HOUSE) > 0:
		return
	if player.population_cap - player.population_used <= ctx.profile.house_margin:
		wishes.append(Wish.new(BuildOrderStep.Kind.BUILD, HOUSE, 100, "population %d/%d" % [
			player.population_used, player.population_cap]))


func _wish_build_order(ctx: AIContext, wishes: Array[Wish]) -> void:
	if ctx.profile.build_order == null:
		return
	for step: BuildOrderStep in ctx.profile.build_order.steps:
		if _step_done(ctx, step):
			continue
		if ctx.census.villagers.size() >= step.at_villagers and _possible(ctx, step.kind, step.item):
			wishes.append(Wish.new(step.kind, step.item, 90, "build order: %s" % step.describe()))
		return


func _wish_age(ctx: AIContext, wishes: Array[Wish]) -> void:
	var player: PlayerState = ctx.player()
	var threshold: int = ctx.profile.age_up_threshold(player.age)
	if threshold < 0 or ctx.census.villagers.size() < threshold:
		return
	var age_tech: StringName = next_age_tech(ctx)
	if age_tech == &"" or TechTree.tech_status(ctx.world, ctx.player_id, age_tech) == TechTree.QUEUED:
		return
	var priority: int = 95 if ctx.state == AIStrategy.State.EXPANSION else 60
	var status: StringName = TechTree.tech_status(ctx.world, ctx.player_id, age_tech)
	if status == TechTree.OK:
		wishes.append(Wish.new(BuildOrderStep.Kind.RESEARCH, age_tech, priority, "advance to age %d" % (player.age + 1)))
	elif status == TechTree.BUILDINGS:
		for building_id: StringName in AGE_BUILDINGS:
			var def: BuildingDef = ctx.world.building_def_for(ctx.player_id, building_id)
			if def != null and def.age == player.age and ctx.census.count_buildings(building_id) == 0 \
					and _possible(ctx, BuildOrderStep.Kind.BUILD, building_id):
				wishes.append(Wish.new(BuildOrderStep.Kind.BUILD, building_id, priority, "needed for the next age"))
				return


## Drop-offs near resources gathered far from one, and farms when food runs out.
func _wish_dropoffs(ctx: AIContext, wishes: Array[Wish]) -> void:
	if ctx.farms_wanted > 0 and _unfinished(ctx, FARM) < mini(ctx.farms_wanted, MAX_FARMS_BUILDING):
		var farm: Wish = Wish.new(BuildOrderStep.Kind.BUILD, FARM, 85, "%d farmers without food" % ctx.farms_wanted)
		wishes.append(farm)
	for resource_type: StringName in DROPOFFS:
		var building_id: StringName = DROPOFFS[resource_type]
		if _unfinished(ctx, building_id) > 0 or not _possible(ctx, BuildOrderStep.Kind.BUILD, building_id):
			continue
		var far_source: Vector2i = _far_source(ctx, resource_type)
		if far_source != Locomotion.NO_CELL:
			var wish: Wish = Wish.new(BuildOrderStep.Kind.BUILD, building_id, 80, "%s gathered far from a drop-off" % resource_type)
			wish.anchor = far_source
			wishes.append(wish)
			return


func _wish_production(ctx: AIContext, wishes: Array[Wish], at_war: bool) -> void:
	if not at_war and ctx.seconds() < ctx.profile.military_start_seconds:
		return
	var wanted: Dictionary[StringName, int] = {}
	for building_id: StringName in ctx.profile.production_buildings:
		wanted[building_id] = wanted.get(building_id, 0) + 1
		if ctx.census.count_buildings(building_id) < wanted[building_id] \
				and _possible(ctx, BuildOrderStep.Kind.BUILD, building_id):
			wishes.append(Wish.new(BuildOrderStep.Kind.BUILD, building_id, 70 if at_war else 45, "army production"))
			return


func _has_production(ctx: AIContext) -> bool:
	for building_id: StringName in ctx.profile.production_buildings:
		if ctx.census.count_buildings(building_id) > 0:
			return true
	return false


func _wish_techs(ctx: AIContext, wishes: Array[Wish], techs: Array[StringName], priority: int) -> void:
	for tech_id: StringName in techs:
		var status: StringName = TechTree.tech_status(ctx.world, ctx.player_id, tech_id)
		if status != TechTree.OK:
			continue
		if _research_building(ctx, tech_id) != null:
			wishes.append(Wish.new(BuildOrderStep.Kind.RESEARCH, tech_id, priority, "technology"))
			return
		var building_id: StringName = _researched_in(ctx, tech_id)
		if building_id != &"" and ctx.census.count_buildings(building_id) == 0 \
				and _possible(ctx, BuildOrderStep.Kind.BUILD, building_id):
			wishes.append(Wish.new(BuildOrderStep.Kind.BUILD, building_id, priority - 5, "to research %s" % tech_id))
			return


## Id of the age technology after the player's current age ("" at the last age).
func next_age_tech(ctx: AIContext) -> StringName:
	var centre: Building = ctx.census.town_center
	if centre == null:
		return &""
	for tech_id: StringName in centre.def.researches:
		var def: AgeDef = ctx.world.tech_def_for(ctx.player_id, tech_id) as AgeDef
		if def != null and def.age_reached == ctx.player().age + 1:
			return tech_id
	return &""


# --- Buying ----------------------------------------------------------------------------------

func _buy(ctx: AIContext, wish: Wish, cost: Dictionary[StringName, int]) -> void:
	if wish.kind == BuildOrderStep.Kind.RESEARCH:
		var building: Building = _research_building(ctx, wish.item)
		if building != null:
			ctx.buy(ResearchCommand.new(ctx.player_id, building.id, wish.item), cost, "research %s (%s)" % [wish.item, wish.reason])
		return
	if wish.kind == BuildOrderStep.Kind.TRAIN:
		var trainer: Building = _trainer(ctx, wish.item)
		if trainer != null:
			ctx.buy(TrainUnitCommand.new(ctx.player_id, trainer.id, wish.item), cost, "train %s (%s)" % [wish.item, wish.reason])
		return
	if _no_room_until.get(wish.item, -1.0) > ctx.seconds():
		return
	var origin: Vector2i = _place(ctx, wish)
	if origin == Locomotion.NO_CELL:
		_no_room_until[wish.item] = ctx.seconds() + NO_ROOM_SECONDS
		ctx.note("no room for %s; retry in %ds" % [wish.item, roundi(NO_ROOM_SECONDS)])
		return
	var def: BuildingDef = ctx.world.building_def_for(ctx.player_id, wish.item)
	var centre: Vector2 = Vector2(origin) + Vector2(def.footprint) * 0.5
	var workers: PackedInt32Array = ctx.census.take_workers(centre, ctx.profile.builders_per_building)
	if ctx.buy(PlaceBuildingCommand.new(ctx.player_id, workers, wish.item, origin), cost,
			"place %s at %s (%s)" % [wish.item, origin, wish.reason]):
		_planned.append(Rect2i(origin, def.footprint))


## Origin for the wish's building: near its resource (drop-offs), around the
## mills then the town centre (farms), else around the town centre.
func _place(ctx: AIContext, wish: Wish) -> Vector2i:
	var base: Vector2i = Vector2i(ctx.census.base_centre().floor())
	if wish.anchor == Locomotion.NO_CELL:
		wish.anchor = _resource_anchor(ctx, wish.item)
	if wish.anchor != Locomotion.NO_CELL:
		return AIBasePlanner.find_origin(ctx.world, ctx.player_id, wish.item, wish.anchor, 1, NEAR_DISTANCE, _planned)
	if wish.item != FARM:
		return AIBasePlanner.find_origin(ctx.world, ctx.player_id, wish.item, base, BASE_MIN_DISTANCE, BASE_MAX_DISTANCE,
			_planned)
	var anchors: Array[Vector2i] = []
	for mill: Building in ctx.census.finished(MILL):
		anchors.append(Vector2i(mill.centre().floor()))
	anchors.append(base)
	for anchor: Vector2i in anchors:
		var origin: Vector2i = AIBasePlanner.find_origin(ctx.world, ctx.player_id, FARM, anchor, 1, FARM_DISTANCE, _planned)
		if origin != Locomotion.NO_CELL:
			return origin
	return Locomotion.NO_CELL


## For a drop-off: the known site of its resource nearest to the base.
func _resource_anchor(ctx: AIContext, building_id: StringName) -> Vector2i:
	var base: Vector2 = ctx.census.base_centre()
	for resource_type: StringName in DROPOFFS:
		if DROPOFFS[resource_type] != building_id:
			continue
		var best: Vector2i = Locomotion.NO_CELL
		var best_distance: float = INF
		var sites: PackedInt32Array = ctx.knowledge.resource_sites.get(resource_type, PackedInt32Array())
		for site: int in sites:
			var obstacle: MapObstacle = ctx.world.map.get_obstacle(site)
			if obstacle == null or ctx.world.resource_left(site) <= 0:
				continue
			var distance: float = Vector2(obstacle.origin).distance_squared_to(base)
			if distance < best_distance:
				best = obstacle.origin
				best_distance = distance
		if best != Locomotion.NO_CELL:
			return best
	return Locomotion.NO_CELL


func _cost(ctx: AIContext, wish: Wish) -> Dictionary[StringName, int]:
	match wish.kind:
		BuildOrderStep.Kind.RESEARCH:
			return ctx.tech_cost(wish.item)
		BuildOrderStep.Kind.TRAIN:
			return ctx.unit_cost(wish.item)
	return ctx.building_cost(wish.item)


static func _touches(cost: Dictionary[StringName, int], reserved: Dictionary[StringName, bool]) -> bool:
	for resource_type: StringName in cost:
		if reserved.has(resource_type):
			return true
	return false


# --- Queries ---------------------------------------------------------------------------------

func _step_done(ctx: AIContext, step: BuildOrderStep) -> bool:
	match step.kind:
		BuildOrderStep.Kind.TRAIN:
			return ctx.census.unit_total(step.item) >= step.count
		BuildOrderStep.Kind.RESEARCH:
			var status: StringName = TechTree.tech_status(ctx.world, ctx.player_id, step.item)
			return status in [TechTree.RESEARCHED, TechTree.QUEUED, TechTree.OTHER_CIV, TechTree.DISABLED, TechTree.UNKNOWN]
	return ctx.census.count_buildings(step.item) >= step.count \
		or TechTree.building_status(ctx.world, ctx.player_id, step.item) in [TechTree.OTHER_CIV, TechTree.DISABLED, TechTree.UNKNOWN]


## True when the item is open to the player now (age, civilization, tree).
func _possible(ctx: AIContext, kind: BuildOrderStep.Kind, item: StringName) -> bool:
	match kind:
		BuildOrderStep.Kind.RESEARCH:
			return TechTree.tech_status(ctx.world, ctx.player_id, item) in [TechTree.OK, TechTree.BUILDINGS]
		BuildOrderStep.Kind.TRAIN:
			return TechTree.unit_status(ctx.world, ctx.player_id, item) == TechTree.OK
	return TechTree.building_status(ctx.world, ctx.player_id, item) == TechTree.OK


func _unfinished(ctx: AIContext, building_id: StringName) -> int:
	var count: int = 0
	for building: Building in ctx.census.by_def.get(building_id, []):
		if not building.complete:
			count += 1
	return count


## Finished own building offering `tech_id` with the shortest queue (null when none).
func _research_building(ctx: AIContext, tech_id: StringName) -> Building:
	var best: Building = null
	for building: Building in ctx.census.buildings:
		if building.complete and building.def.researches.has(tech_id) and building.queue.size() < 2 \
				and (best == null or building.queue.size() < best.queue.size()):
			best = building
	return best


func _trainer(ctx: AIContext, unit_id: StringName) -> Building:
	for building: Building in ctx.census.buildings:
		if building.complete and building.def.trains.has(unit_id) and building.queue.size() < 2:
			return building
	return null


## Building def offering `tech_id` that the player may build (first in catalogue order).
func _researched_in(ctx: AIContext, tech_id: StringName) -> StringName:
	for building_id: StringName in AGE_BUILDINGS:
		var def: BuildingDef = ctx.world.building_def_for(ctx.player_id, building_id)
		if def != null and def.researches.has(tech_id):
			return building_id
	return &""


## Cell of a source of `resource_type` that own gatherers work far from any
## drop-off (NO_CELL when the walks are short enough).
func _far_source(ctx: AIContext, resource_type: StringName) -> Vector2i:
	var sampled: int = 0
	var far: Vector2i = Locomotion.NO_CELL
	for entity: Entity in ctx.census.gatherers.get(resource_type, []):
		var obstacle: MapObstacle = ctx.world.map.get_obstacle(entity.work.target_id)
		if obstacle == null or ctx.world.get_building(obstacle.id) != null:
			continue
		sampled += 1
		var point: Vector2 = Vector2(obstacle.origin) + Vector2(0.5, 0.5)
		var dropoff: Building = ResourceFinder.nearest_dropoff(ctx.world, ctx.player_id, resource_type, point)
		if dropoff == null or dropoff.centre().distance_to(point) > ctx.profile.dropoff_distance:
			far = obstacle.origin
		if sampled >= DROPOFF_SAMPLE:
			break
	return far
