class_name WorldFeedback
extends RefCounted
## Turns the local player's simulation events into texts over the world (F8):
## "+10" with the resource icon where a villager delivers, the unit's name where
## it is trained, the building's name (green) when it is finished and the
## technology's name (gold) over the building that researched it. Only the local
## player's own events, so the opponent's economy stays hidden.

const TRAINED: Color = UISkin.INK_LIGHT
const FINISHED: Color = UISkin.INK_GREEN
const RESEARCHED: Color = UISkin.INK_GOLD

var player: int = 1


func _init(local_player: int = 1) -> void:
	player = local_player


func present(texts: FloatingTexts, world: World, event: Dictionary) -> void:
	var type: StringName = event["type"]
	if type != &"resources_deposited" and type != &"unit_trained" and type != &"building_completed" \
			and type != &"tech_researched":
		return
	var owner: int = event.get("player", 0)
	if owner != player:
		return
	match type:
		&"resources_deposited":
			var resource: StringName = StringName(str(event.get("resource", "")))
			var amount: int = event.get("amount", 0)
			var tint: Color = UISkin.RESOURCE_COLOURS.get(resource, TRAINED)
			_over_unit(texts, world, event, "+%d" % amount, tint, UIAtlas.icon(resource))
		&"unit_trained":
			var def_id: StringName = StringName(str(event.get("def", "")))
			_over_unit(texts, world, event, TechTexts.item_name(world, player, def_id), TRAINED, null)
		&"building_completed":
			var building: Building = world.get_building(_int(event.get("building", 0)))
			if building != null:
				_over_building(texts, building, TranslationServer.translate(building.def.name_key), FINISHED)
		&"tech_researched":
			var lab: Building = world.get_building(_int(event.get("building", 0)))
			var tech_id: StringName = StringName(str(event.get("tech", "")))
			if lab != null:
				_over_building(texts, lab, TechTexts.item_name(world, player, tech_id), RESEARCHED)


func _over_unit(texts: FloatingTexts, world: World, event: Dictionary, line: String, colour: Color,
		icon: Texture2D) -> void:
	var unit: Entity = world.get_entity(_int(event.get("unit", 0)))
	if unit != null:
		texts.spawn(IsoMath.logic_to_iso(unit.position), line, colour, icon)


func _over_building(texts: FloatingTexts, building: Building, line: String, colour: Color) -> void:
	texts.spawn(IsoMath.logic_to_iso(building.centre()), line, colour)


static func _int(value: Variant) -> int:
	return value if value is int else 0
