class_name Command
extends RefCounted
## A player (or AI) intention that changes the world (ADR-005). Commands are
## plain data: serialisable for replays and, later, lockstep networking.
## Concrete commands set `type` and add their own fields.

var type: StringName = &""
## Player who issued the command; handlers only act on that player's entities.
var player: int = 0


func to_dict() -> Dictionary:
	return {"type": String(type), "player": player}


## Restores the fields of `data` written by to_dict(); false when invalid.
func load_dict(data: Dictionary) -> bool:
	var player_value: int = data.get("player", -1)
	player = player_value
	return player >= 0
