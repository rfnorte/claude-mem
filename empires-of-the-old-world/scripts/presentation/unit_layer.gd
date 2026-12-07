class_name UnitLayer
extends Node
## Views of the World's units (ADR-022): one Sprite2D per unit inside the
## y-sorted entity container (so units and trees sort together), updated by a
## single refresh() per frame - no per-unit _process. Positions are
## interpolated between the last two ticks; facing (8 directions, 5 drawn + 3
## mirrored) and idle/walk animation come from the logical movement; units at
## work (gathering, building) face their target and play a slow work cycle.
## The atlas of each unit comes from its def's visual_id (UnitVisuals.ATLASES).

## View state of one unit.
class UnitView:
	var sprite: Sprite2D
	var row: UnitVisuals.Row = UnitVisuals.Row.S
	var flipped: bool = false
	var phase: float = 0.0


const TEXTURE: Texture2D = preload("res://assets/placeholders/villager.png")
const WORK_FPS: float = 5.0

var _world: World = null
var _container: Node2D = null
var _decals: GroundDecals = null
var _views: Dictionary[int, UnitView] = {}
## Interpolated feet positions (world pixels), shared with GroundDecals.
var _feet: Dictionary[int, Vector2] = {}
var _time: float = 0.0
var _textures: Dictionary[StringName, Texture2D] = {}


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
	_views.clear()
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
			_update_view(entity, view, alpha)
	_decals.advance(delta)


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
	view.sprite.position = feet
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
	_container.add_child(view.sprite)
	_views[entity.id] = view
	_update_view(entity, view, 1.0)


func _on_entity_removed(entity: Entity) -> void:
	var view: UnitView = _views.get(entity.id)
	if view != null:
		view.sprite.queue_free()
		_views.erase(entity.id)
	_feet.erase(entity.id)
