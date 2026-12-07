class_name CombatOverlay
extends Node2D
## Combat read-out drawn above the units, in one _draw (COMBAT.md §9):
##  - hit-point bars of the selection and of whatever was hit in the last
##    BAR_SECONDS (units and buildings), framed in the owner's colour;
##  - missiles in flight, interpolated, on an arc (arrows as short strokes,
##    stones as round shot);
##  - for the selected own units, a red ring under each of their targets (and
##    a line to it while at most TARGET_LINES_MAX units are selected, so a big
##    army does not draw a fan of lines); for a selected own production
##    building, its rally point.
## Reads the World and the UnitLayer's feet positions; never changes anything.

const BAR_SECONDS: float = 3.0
const BAR_SIZE: Vector2 = Vector2(16.0, 2.0)
const BAR_LIFT: float = 40.0
const BAR_BACK: Color = Color(0.05, 0.05, 0.05, 0.85)
const HEALTHY: Color = Color("5ad04a")
const HURT: Color = Color("e0c030")
const CRITICAL: Color = Color("e04030")
## Height of the missiles' arc as a fraction of their flight (iso pixels).
const ARC: float = 0.18
const ARROW_PIXELS: float = 6.0
const ARROW_COLOUR: Color = Color("f0e6c8")
const ARROW_HEAD: Color = Color("3a2a1c")
const STONE_COLOUR: Color = Color("5a5650")
const STONE_RADIUS: float = 2.5
## Release height of a missile above the shooter's feet (pixels).
const SHOT_HEIGHT: float = 14.0
const TARGET_LINE: Color = Color(1.0, 0.3, 0.25, 0.45)
const TARGET_RING: Color = Color(1.0, 0.25, 0.2, 0.9)
const TARGET_RING_RADIUS: Vector2 = Vector2(13.0, 6.5)
const TARGET_LINES_MAX: int = 4
const RALLY_COLOUR: Color = Color(1.0, 0.85, 0.25, 0.9)

var _world: World = null
var _units: UnitLayer = null
var _player: int = 1
var _alpha: float = 1.0
var _selected: PackedInt32Array = PackedInt32Array()
var _selected_building: int = 0
## Entity id / building id -> seconds left showing its bar after a hit.
var _hit_units: Dictionary[int, float] = {}
var _hit_buildings: Dictionary[int, float] = {}
## Projectile id -> launch point (logical), for the arc.
var _launch: Dictionary[int, Vector2] = {}
## Whether the last _draw drew anything (one more redraw clears it).
var _drawn: bool = false


func bind_world(world: World, units: UnitLayer, player: int) -> void:
	unbind()
	_world = world
	_units = units
	_player = player
	_world.projectiles.projectile_added.connect(_on_projectile_added)
	_world.projectiles.projectile_removed.connect(_on_projectile_removed)
	for projectile: Projectile in _world.projectiles.get_all():
		_on_projectile_added(projectile)
	queue_redraw()


func unbind() -> void:
	if _world != null and _world.projectiles.projectile_added.is_connected(_on_projectile_added):
		_world.projectiles.projectile_added.disconnect(_on_projectile_added)
		_world.projectiles.projectile_removed.disconnect(_on_projectile_removed)
	_world = null
	_hit_units.clear()
	_hit_buildings.clear()
	_launch.clear()
	queue_redraw()


func set_selection(unit_ids: PackedInt32Array, building_id: int) -> void:
	_selected = unit_ids
	_selected_building = building_id
	queue_redraw()


## Per frame; redraws only while there is something to show (or to clear).
func refresh(alpha: float, delta: float) -> void:
	_alpha = clampf(alpha, 0.0, 1.0)
	if not _hit_units.is_empty():
		_tick_down(_hit_units, delta)
	if not _hit_buildings.is_empty():
		_tick_down(_hit_buildings, delta)
	if _drawn or _has_content():
		queue_redraw()


func _has_content() -> bool:
	return _world != null and (not _hit_units.is_empty() or not _hit_buildings.is_empty() or not _selected.is_empty()
		or _selected_building != 0 or _world.projectiles.size() > 0)


func handle_event(event: Dictionary) -> void:
	var type: StringName = event.get("type", &"")
	if type == &"unit_damaged":
		var unit_id: int = event.get("unit", 0)
		_hit_units[unit_id] = BAR_SECONDS
	elif type == &"building_damaged":
		var building_id: int = event.get("building", 0)
		_hit_buildings[building_id] = BAR_SECONDS


## Units and buildings showing a bar right now (tests).
func bar_count() -> int:
	var count: int = 0
	for unit_id: int in _bar_units():
		count += int(_world.get_entity(unit_id) != null)
	for building_id: int in _bar_buildings():
		count += int(_world.get_building(building_id) != null)
	return count


static func bar_colour(fraction: float) -> Color:
	if fraction > 0.5:
		return HEALTHY
	return HURT if fraction > 0.25 else CRITICAL


## Screen point of a missile `position` on its flight from `launch` to `aim`:
## lifted by the release height plus an arc peaking halfway.
static func missile_point(launch: Vector2, aim: Vector2, at: Vector2) -> Vector2:
	var total: float = launch.distance_to(aim)
	var progress: float = 1.0 - at.distance_to(aim) / total if total > 0.001 else 1.0
	var flight_pixels: float = IsoMath.logic_to_iso(aim - launch).length()
	var lift: float = SHOT_HEIGHT * (1.0 - clampf(progress, 0.0, 1.0)) + sin(clampf(progress, 0.0, 1.0) * PI) * flight_pixels * ARC
	return IsoMath.logic_to_iso(at) - Vector2(0.0, lift)


func _draw() -> void:
	_drawn = _has_content()
	if not _drawn:
		return
	for building_id: int in _bar_buildings():
		_draw_building_bar(_world.get_building(building_id))
	for unit_id: int in _bar_units():
		_draw_unit_bar(_world.get_entity(unit_id))
	_draw_orders()
	for projectile: Projectile in _world.projectiles.get_all():
		_draw_projectile(projectile)


func _bar_units() -> Array[int]:
	var ids: Array[int] = Array(_hit_units.keys(), TYPE_INT, &"", null)
	for unit_id: int in _selected:
		if not _hit_units.has(unit_id):
			ids.append(unit_id)
	return ids


func _bar_buildings() -> Array[int]:
	var ids: Array[int] = Array(_hit_buildings.keys(), TYPE_INT, &"", null)
	if _selected_building != 0 and not _hit_buildings.has(_selected_building):
		ids.append(_selected_building)
	return ids


func _draw_unit_bar(entity: Entity) -> void:
	if entity == null:
		return
	var feet: Vector2 = _units.get_feet(entity.id)
	if feet == Vector2.INF:
		return
	_draw_bar(feet - Vector2(BAR_SIZE.x * 0.5, BAR_LIFT), BAR_SIZE.x, float(entity.hp) / entity.def.max_hp, entity.owner)


func _draw_building_bar(building: Building) -> void:
	if building == null or not BuildingVisuals.has_visual(building.def.id):
		return
	var top: Vector2 = IsoMath.footprint_corners(building.origin, building.def.footprint)[0]
	var width: float = 12.0 * (building.def.footprint.x + building.def.footprint.y)
	var lift: float = BuildingVisuals.height(building.def.id) + 6.0
	_draw_bar(top - Vector2(width * 0.5, lift), width, float(building.hp()) / building.def.max_hp, building.owner)


func _draw_bar(top_left: Vector2, width: float, fraction: float, team: int) -> void:
	var frame: Rect2 = Rect2(top_left.round() - Vector2.ONE, Vector2(width, BAR_SIZE.y) + Vector2(2.0, 2.0))
	draw_rect(frame, TeamColours.colour_of(team).darkened(0.3))
	draw_rect(Rect2(top_left.round(), Vector2(width, BAR_SIZE.y)), BAR_BACK)
	var filled: float = roundf(width * clampf(fraction, 0.0, 1.0))
	if filled > 0.0:
		draw_rect(Rect2(top_left.round(), Vector2(filled, BAR_SIZE.y)), bar_colour(fraction))


func _draw_orders() -> void:
	var marked: Dictionary[Vector2, bool] = {}
	for unit_id: int in _selected:
		var entity: Entity = _world.get_entity(unit_id)
		if entity == null or entity.owner != _player or not entity.combat.has_target():
			continue
		var target: Vector2 = _target_point(entity.combat)
		var feet: Vector2 = _units.get_feet(unit_id)
		if target == Vector2.INF or feet == Vector2.INF:
			continue
		if _selected.size() <= TARGET_LINES_MAX:
			draw_line(feet - Vector2(0.0, 8.0), target - Vector2(0.0, 8.0), TARGET_LINE, 1.0)
		if not marked.has(target):
			marked[target] = true
			_draw_target_ring(target)
	var building: Building = _world.get_building(_selected_building)
	if building == null or building.owner != _player or building.rally == Locomotion.NO_CELL:
		return
	var flag: Vector2 = IsoMath.cell_to_iso(building.rally)
	draw_dashed_line(IsoMath.logic_to_iso(building.centre()), flag, RALLY_COLOUR, 1.0, 4.0)
	draw_line(flag, flag - Vector2(0.0, 16.0), Color("3a2a1c"), 1.0)
	draw_colored_polygon(PackedVector2Array([flag - Vector2(0.0, 16.0), flag + Vector2(8.0, -13.0),
		flag - Vector2(0.0, 10.0)]), TeamColours.colour_of(building.owner))


## Corner brackets of a 2:1 ellipse around the target's feet.
func _draw_target_ring(at: Vector2) -> void:
	var radius: Vector2 = TARGET_RING_RADIUS
	for side: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 4:
			var angle: float = (PI / 2.0) * (0.15 + 0.7 * step / 3.0)
			points.append(at + Vector2(cos(angle) * radius.x * side.x, sin(angle) * radius.y * side.y))
		draw_polyline(points, TARGET_RING, 1.5)


## Feet of the target (unit), or the centre of its footprint (building).
func _target_point(combat: Combat) -> Vector2:
	if combat.target_unit != 0:
		return _units.get_feet(combat.target_unit)
	var building: Building = _world.get_building(combat.target_building)
	return IsoMath.logic_to_iso(building.centre()) if building != null else Vector2.INF


func _draw_projectile(projectile: Projectile) -> void:
	var launch: Vector2 = _launch.get(projectile.id, projectile.previous_position)
	var now: Vector2 = projectile.previous_position.lerp(projectile.position, _alpha)
	var point: Vector2 = missile_point(launch, projectile.aim, now)
	if projectile.is_area():
		draw_circle(point, STONE_RADIUS, STONE_COLOUR)
		draw_circle(point - Vector2(0.5, 0.5), 1.0, STONE_COLOUR.lightened(0.3))
		return
	var step: Vector2 = (projectile.aim - now).limit_length(0.25)
	var ahead: Vector2 = missile_point(launch, projectile.aim, now + step)
	var direction: Vector2 = (ahead - point).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	draw_line(point - direction * ARROW_PIXELS * 0.5, point + direction * ARROW_PIXELS * 0.5, ARROW_COLOUR, 1.0)
	draw_rect(Rect2((point + direction * ARROW_PIXELS * 0.5).round() - Vector2(0.5, 0.5), Vector2(2.0, 2.0)), ARROW_HEAD)


func _on_projectile_added(projectile: Projectile) -> void:
	_launch[projectile.id] = projectile.position


func _on_projectile_removed(projectile: Projectile) -> void:
	_launch.erase(projectile.id)


static func _tick_down(timers: Dictionary[int, float], delta: float) -> void:
	for key: int in timers.keys():
		timers[key] -= delta
		if timers[key] <= 0.0:
			timers.erase(key)
