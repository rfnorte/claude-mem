class_name VictorySystem
extends SimSystem
## Tick step 10 (TECHNICAL_ARCHITECTURE §7.3): Conquest (GDD §12). A player is
## eliminated when, having had something, it has no units and no relevant
## buildings left (fields and foundations not yet started do not count). When
## the players still in the match are reduced to one, the match ends.
## Checked once a second. The state is derived from the world (who has assets),
## so nothing new is saved: a player already out when a match is loaded is
## simply not in the match any more.
## Events: player_defeated {player}, match_ended {winner} (0 = nobody left).

const CHECK_INTERVAL: int = 20

## Players that had assets at some check and have not been eliminated.
var _in_match: Dictionary[int, bool] = {}
var _defeated: Dictionary[int, bool] = {}
var _ended: bool = false


func tick(world: World) -> void:
	if _ended or world.tick_count % CHECK_INTERVAL != 0:
		return
	var holding: Dictionary[int, bool] = assets_by_player(world)
	for player_id: int in holding:
		if not _defeated.has(player_id):
			_in_match[player_id] = true
	for player_id: int in _in_match.keys():
		if holding.has(player_id):
			continue
		_in_match.erase(player_id)
		_defeated[player_id] = true
		world.push_event(&"player_defeated", {"player": player_id})
		if _in_match.size() <= 1:
			_ended = true
			var winner: int = 0
			for remaining: int in _in_match:
				winner = remaining
			world.push_event(&"match_ended", {"winner": winner})
			return


func is_defeated(player_id: int) -> bool:
	return _defeated.has(player_id)


func has_ended() -> bool:
	return _ended


## Players (not nature) that own a unit or a relevant building.
static func assets_by_player(world: World) -> Dictionary[int, bool]:
	var holding: Dictionary[int, bool] = {}
	for entity: Entity in world.get_entities():
		if entity.owner > 0 and entity.hp > 0:
			holding[entity.owner] = true
	for building: Building in world.get_buildings():
		if building.owner > 0 and is_relevant(building):
			holding[building.owner] = true
	return holding


## Fields and foundations nobody has started do not keep a player alive.
static func is_relevant(building: Building) -> bool:
	if not building.def.resource_type.is_empty():
		return false
	return building.complete or building.progress > 0.0
