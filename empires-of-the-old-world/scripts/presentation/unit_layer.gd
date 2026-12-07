class_name UnitLayer
extends Node
## Views of the World's units (ADR-022): one Sprite2D per unit inside the
## y-sorted entity container (so units and trees sort together), updated by a
## single refresh() per frame - no per-unit _process. Positions are
## interpolated between the last two ticks; facing (8 directions, 5 drawn + 3
## mirrored) and idle/walk animation come from the logical movement; units at
## work (gathering, building) face their target and play a slow work cycle.
## The atlas of each unit comes from its def's visual_id (UnitVisuals.ATLASES)
## and the team colour from TeamColours (shared material per owner).
## Combat feedback (F5, from the simulation events, handle_event): a short red
## flash when hit, a lunge towards the target during the attack windup, and the
## body of a dead unit stays fallen and fades for CORPSE_SECONDS.

## View state of one unit.
class UnitView:
	var sprite: Sprite2D
	var row: UnitVisuals.Row = UnitVisuals.Row.S
	var flipped: bool = false
	var phase: float = 0.0
	var flash: float = 0.0
	## True while the sprite carries a flash tint (reset once, then left alone).
	var tinted: bool = false
	## Lunge: seconds since the attack started, its windup and direction (pixels).
	var lunge: float = -1.0
	var lunge_windup: float = 0.0
	var lunge_direction: Vector2 = Vector2.ZERO


## A dead unit's sprite while it fades.
class Corpse:
	var sprite: Sprite2D
	var left: float = 0.0


const TEXTURE: Texture2D = preload("res://assets/placeholders/villager.png")
const WORK_FPS: float = 5.0
const FLASH_SECONDS: float = 0.15
const FLASH_COLOUR: Color = Color(1.0, 0.35, 0.3)
const LUNGE_PIXELS: float = 3.0
const LUNGE_RECOVERY: float = 0.15
const CORPSE_SECONDS: float = 3.0
const CORPSE_COLOUR: Color = Color(0.55, 0.5, 0.45)

var _world: World = null
var _container: Node2D = null
var _decals: GroundDecals = null
var _views: Dictionary[int, UnitView] = {}
## Interpolated feet positions (world pixels), shared with GroundDecals.
var _feet: Dictionary[int, Vector2] = {}
var _time: float = 0.0
var _textures: Dictionary[StringName, Texture2D] = {}
var _corpses: Array[Corpse] = []


func bind_world(world: World, container: Node2D, decals: GroundDecals) -> void:
	unbind()
	_world = world
	_container = container
	_decals = decals
	_world.entity_added.connect(_on_entity_added)
	_world.entity_removed.connect(_on_entity_removed)
	for entity: Entity in _world.get_entities():
		_on_entity_added(entity)
	_decals.set_feet_source(_feet)
	refresh(1.0, 0.0)


func unbind() -> void:
	if _world != null and _world.entity_added.is_connected(_on_entity_added):
		_world.entity_added.disconnect(_on_entity_added)
		_world.entity_removed.disconnect(_on_entity_removed)
	for view: UnitView in _views.values():
		if is_instance_valid(view.sprite):
			view.sprite.free()
	for corpse: Corpse in _corpses:
		if is_instance_valid(corpse.sprite):
			corpse.sprite.free()
	_views.clear()
	_corpses.clear()
	_feet.clear()
	_world = null


## Moves and animates every view. `alpha` = fraction of the current tick elapsed.
func refresh(alpha: float, delta: float) -> void:
	_time += delta
	if _world == null:
		return
	for entity: Entity in _world.get_entities():
		var view: UnitView = _views.get(entity.id)
		if view != null:
			_advance_feedback(view, delta)
			_update_view(entity, view, alpha)
	_fade_corpses(delta)
	_decals.advance(delta)


## Combat feedback from a simulation event (GameSession forwards every event).
func handle_event(event: Dictionary) -> void:
	var type: StringName = event.get("type", &"")
	var unit_id: int = event.get("unit", 0)
	var view: UnitView = _views.get(unit_id)
	if view == null or _world == null:
		return
	if type == &"unit_damaged":
		view.flash = FLASH_SECONDS
	elif type == &"attack_started":
		var ticks: int = event.get("impact_ticks", 1)
		var target_unit: int = event.get("target_unit", 0)
		var target_building: int = event.get("target_building", 0)
		var entity: Entity = _world.get_entity(unit_id)
		var target: Vector2 = _target_position(target_unit, target_building)
		if entity == null or target == Vector2.INF:
			return
		view.lunge = 0.0
		view.lunge_windup = ticks * SimClock.TICK_SECONDS
		var pixels: float = LUNGE_PIXELS * (0.4 if entity.def.is_ranged() else 1.0)
		view.lunge_direction = IsoMath.logic_to_iso(target - entity.position).normalized() * pixels


func corpse_count() -> int:
	return _corpses.size()


func get_feet(unit_id: int) -> Vector2:
	return _feet.get(unit_id, Vector2.INF)


func view_count() -> int:
	return _views.size()


func get_sprite(unit_id: int) -> Sprite2D:
	var view: UnitView = _views.get(unit_id)
	return view.sprite if view != null else null


## Topmost unit whose clickable box contains `world_point` (the one drawn in
## front: largest feet y), or 0.
func pick(world_point: Vector2) -> int:
	var best_id: int = 0
	var best_y: float = -INF
	for unit_id: int in _feet:
		var feet: Vector2 = _feet[unit_id]
		if feet.y > best_y and UnitVisuals.pick_rect(feet).has_point(world_point):
			best_id = unit_id
			best_y = feet.y
	return best_id


## Units whose feet are inside `world_rect`, in ascending id order.
func units_in_rect(world_rect: Rect2) -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array()
	for unit_id: int in _feet:
		if world_rect.has_point(_feet[unit_id]):
			ids.append(unit_id)
	ids.sort()
	return ids


func _update_view(entity: Entity, view: UnitView, alpha: float) -> void:
	var feet: Vector2 = IsoMath.logic_to_iso(entity.previous_position.lerp(entity.position, clampf(alpha, 0.0, 1.0))).round()
	_feet[entity.id] = feet
	var motion: Vector2 = entity.position - entity.previous_position
	var walking: bool = motion.length_squared() > 0.000001
	if walking:
		var facing: Vector2i = UnitVisuals.facing_for(IsoMath.logic_to_iso(motion))
		view.row = facing.x as UnitVisuals.Row
		view.flipped = facing.y == 1
	var working: bool = not walking and (entity.state == Entity.State.GATHERING or entity.state == Entity.State.BUILDING)
	if working:
		_face_work_target(entity, view)
	var animation: UnitVisuals.Anim = UnitVisuals.Anim.WALK if walking or working else UnitVisuals.Anim.IDLE
	var frame: int = int((_time + view.phase) * (WORK_FPS if working else UnitVisuals.fps(animation)))
	view.sprite.region_rect = Rect2(UnitVisuals.frame_rect(view.row, animation, frame))
	view.sprite.flip_h = view.flipped
	view.sprite.position = feet + _lunge_offset(view) if view.lunge >= 0.0 else feet
	if view.flash > 0.0 or view.tinted:
		view.sprite.modulate = Color.WHITE.lerp(FLASH_COLOUR, view.flash / FLASH_SECONDS)
		view.tinted = view.flash > 0.0


func _advance_feedback(view: UnitView, delta: float) -> void:
	view.flash = maxf(view.flash - delta, 0.0)
	if view.lunge >= 0.0:
		view.lunge += delta
		if view.lunge > view.lunge_windup + LUNGE_RECOVERY:
			view.lunge = -1.0


## Leans in during the windup (full at the impact), then back.
static func _lunge_offset(view: UnitView) -> Vector2:
	if view.lunge < 0.0:
		return Vector2.ZERO
	var weight: float = view.lunge / maxf(view.lunge_windup, 0.001) if view.lunge <= view.lunge_windup \
		else 1.0 - (view.lunge - view.lunge_windup) / LUNGE_RECOVERY
	return (view.lunge_direction * clampf(weight, 0.0, 1.0)).round()


func _target_position(target_unit: int, target_building: int) -> Vector2:
	var unit: Entity = _world.get_entity(target_unit) if target_unit != 0 else null
	if unit != null:
		return unit.position
	var building: Building = _world.get_building(target_building) if target_building != 0 else null
	return building.centre() if building != null else Vector2.INF


func _fade_corpses(delta: float) -> void:
	var index: int = _corpses.size() - 1
	while index >= 0:
		var corpse: Corpse = _corpses[index]
		corpse.left -= delta
		if corpse.left <= 0.0:
			corpse.sprite.queue_free()
			_corpses.remove_at(index)
		else:
			corpse.sprite.modulate.a = minf(corpse.left / (CORPSE_SECONDS * 0.5), 1.0)
		index -= 1


func _face_work_target(entity: Entity, view: UnitView) -> void:
	var target: MapObstacle = _world.map.get_obstacle(entity.work.target_id)
	if target == null:
		return
	var centre: Vector2 = Vector2(target.origin) + Vector2(target.def.footprint) * 0.5
	var direction: Vector2 = centre - entity.position
	if direction.length_squared() < 0.01:
		return
	var facing: Vector2i = UnitVisuals.facing_for(IsoMath.logic_to_iso(direction))
	view.row = facing.x as UnitVisuals.Row
	view.flipped = facing.y == 1


func _texture_for(def: UnitDef) -> Texture2D:
	if def.visual_id == &"villager" or def.visual_id.is_empty():
		return TEXTURE
	if not _textures.has(def.visual_id):
		_textures[def.visual_id] = load(UnitVisuals.atlas_path(def.visual_id)) as Texture2D
	return _textures[def.visual_id]


func _on_entity_added(entity: Entity) -> void:
	var view: UnitView = UnitView.new()
	view.phase = fmod(entity.id * 0.37, 1.0)
	view.sprite = Sprite2D.new()
	view.sprite.name = "unit_%d" % entity.id
	view.sprite.texture = _texture_for(entity.def)
	view.sprite.centered = false
	view.sprite.region_enabled = true
	view.sprite.offset = -Vector2(UnitVisuals.FEET)
	view.sprite.material = TeamColours.material_for(entity.owner)
	_container.add_child(view.sprite)
	_views[entity.id] = view
	_update_view(entity, view, 1.0)


func _on_entity_removed(entity: Entity) -> void:
	var view: UnitView = _views.get(entity.id)
	if view != null:
		_views.erase(entity.id)
		if entity.hp <= 0 and entity.def.harvest_obstacle.is_empty():
			_leave_corpse(view)
		else:
			view.sprite.queue_free()
	_feet.erase(entity.id)


## The fallen body: lying on its side, darker, not pickable, fading out.
func _leave_corpse(view: UnitView) -> void:
	var corpse: Corpse = Corpse.new()
	corpse.sprite = view.sprite
	corpse.left = CORPSE_SECONDS
	corpse.sprite.name = "corpse_%s" % corpse.sprite.name
	corpse.sprite.rotation = -PI / 2.0 if view.flipped else PI / 2.0
	corpse.sprite.offset = -Vector2(UnitVisuals.FEET.x, UnitVisuals.FEET.y - 4)
	corpse.sprite.modulate = CORPSE_COLOUR
	corpse.sprite.region_rect = Rect2(UnitVisuals.frame_rect(view.row, UnitVisuals.Anim.IDLE, 0))
	_corpses.append(corpse)
