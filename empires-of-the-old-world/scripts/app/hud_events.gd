class_name HudEvents
extends RefCounted
## Turns the simulation events of the local player into HUD feedback (F8):
## refused orders as a short message, research, ages, plunder and buildings as
## notifications with an icon (a new age also with a banner), minimap pings where it happened, and an "under
## attack" alert (at most one every ALERT_SECONDS) when the player's units or
## buildings take damage from someone else.

const ALERT_SECONDS: int = 10
## Events whose notification names what happened (EVENT_<type> with one %s).
const NAMED_EVENTS: Dictionary[StringName, StringName] = {
	&"tech_researched": &"book", &"age_reached": &"age", &"plundered": &"coins",
}
## Events notified as EVENT_<type>[_<reason>], with their icon.
const MESSAGE_EVENTS: Dictionary[StringName, StringName] = {
	&"building_completed": &"build", &"building_destroyed": &"flame", &"production_blocked": &"population",
}
const BAD_EVENTS: Array[StringName] = [&"building_destroyed", &"production_blocked"]

var player: int = 1
var alerts: int = 0
var _last_alert_tick: int = -1


func _init(local_player: int = 1) -> void:
	player = local_player


func present(hud: MatchHud, world: World, event: Dictionary) -> void:
	var type: StringName = event["type"]
	if type == &"unit_damaged" or type == &"building_damaged":
		_alert(hud, world, event)
		return
	if event_player(world, event) != player:
		return
	if type == &"command_rejected":
		hud.show_message(TranslationServer.translate("REJECT_" + str(event.get("reason", ""))))
	elif NAMED_EVENTS.has(type):
		var text: String = TranslationServer.translate("EVENT_" + String(type).to_upper()) % subject(world, event)
		var icon: StringName = NAMED_EVENTS[type]
		if type == &"tech_researched":
			icon = TechTexts.tech_icon(world.tech_def_for(player, StringName(str(event.get("tech", "")))))
		hud.notify(text, icon, UISkin.INK_GOLD)
		if type == &"age_reached":
			hud.banner.announce(TranslationServer.translate("BANNER_NEW_AGE"), subject(world, event), UIAtlas.icon(&"age"))
	elif MESSAGE_EVENTS.has(type):
		var reason: String = str(event.get("reason", ""))
		var key: String = "EVENT_" + String(type).to_upper() + ("_" + reason.to_upper() if not reason.is_empty() else "")
		hud.notify(TranslationServer.translate(key), MESSAGE_EVENTS[type], UISkin.INK_RED if BAD_EVENTS.has(type) else UISkin.INK_LIGHT)
		var cell: Vector2i = _event_cell(world, event)
		if cell.x >= 0:
			hud.minimap.ping(cell, UISkin.INK_RED if BAD_EVENTS.has(type) else UISkin.INK_GOLD)


## Player concerned by an event: its "player", else its "owner", else the
## owner of its building (production events), else the local player.
func event_player(world: World, event: Dictionary) -> int:
	if event.has("player"):
		var player_id: int = event["player"]
		return player_id
	if event.has("owner"):
		var owner_id: int = event["owner"]
		return owner_id
	var building_id: int = event.get("building", 0)
	var building: Building = world.get_building(building_id)
	return building.owner if building != null else player


## What a named event is about: the age, the loot or the technology.
func subject(world: World, event: Dictionary) -> String:
	if event["type"] == &"age_reached":
		var age: int = event["age"]
		return TechTexts.age_name(age)
	if event["type"] == &"plundered":
		var loot_data: Dictionary = event["loot"]
		var loot: Dictionary[StringName, int] = ResourceStock.amounts_from_dict(loot_data)
		return CommandPanel.cost_text(loot)
	return TechTexts.item_name(world, player, StringName(str(event.get("tech", ""))))


func _alert(hud: MatchHud, world: World, event: Dictionary) -> void:
	var cell: Vector2i = Vector2i(-1, -1)
	if event["type"] == &"unit_damaged":
		var unit_id: int = event.get("unit", 0)
		var unit: Entity = world.get_entity(unit_id)
		if unit == null or unit.owner != player:
			return
		cell = unit.get_cell()
	else:
		var target_id: int = event.get("building", 0)
		var building: Building = world.get_building(target_id)
		if building == null or building.owner != player:
			return
		cell = building.origin
	var attacker_id: int = event.get("attacker", 0)
	var attacker: Entity = world.get_entity(attacker_id)
	if attacker != null and attacker.owner == player:
		return
	if _last_alert_tick >= 0 and world.tick_count - _last_alert_tick < ALERT_SECONDS * SimClock.TICK_RATE:
		return
	_last_alert_tick = world.tick_count
	alerts += 1
	hud.notify(TranslationServer.translate("EVENT_UNDER_ATTACK"), &"sword", UISkin.INK_RED)
	hud.minimap.ping(cell, UISkin.INK_RED)


func _event_cell(world: World, event: Dictionary) -> Vector2i:
	var building_id: int = event.get("building", 0)
	var building: Building = world.get_building(building_id)
	if building != null:
		return building.origin
	var origin: Array = event.get("origin", [])
	if origin.size() == 2:
		var x: int = origin[0]
		var y: int = origin[1]
		return Vector2i(x, y)
	return Vector2i(-1, -1)
