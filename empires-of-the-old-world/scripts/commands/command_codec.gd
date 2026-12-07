class_name CommandCodec
extends RefCounted
## Builds commands from their serialised form (replays, saves, network).


## Returns null for an unknown type or invalid data.
static func from_dict(data: Dictionary) -> Command:
	var command: Command = create(StringName(str(data.get("type", ""))))
	if command == null or not command.load_dict(data):
		return null
	return command


static func create(type: StringName) -> Command:
	match type:
		MoveCommand.TYPE:
			return MoveCommand.new()
		StopCommand.TYPE:
			return StopCommand.new()
	return null
