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
		GatherCommand.TYPE:
			return GatherCommand.new()
		DepositCommand.TYPE:
			return DepositCommand.new()
		BuildCommand.TYPE:
			return BuildCommand.new()
		PlaceBuildingCommand.TYPE:
			return PlaceBuildingCommand.new()
		CancelBuildingCommand.TYPE:
			return CancelBuildingCommand.new()
		AttackCommand.TYPE:
			return AttackCommand.new()
		RetreatCommand.TYPE:
			return RetreatCommand.new()
		TrainUnitCommand.TYPE:
			return TrainUnitCommand.new()
		CancelTrainCommand.TYPE:
			return CancelTrainCommand.new()
		SetRallyPointCommand.TYPE:
			return SetRallyPointCommand.new()
		ResearchCommand.TYPE:
			return ResearchCommand.new()
		SpawnUnitsCommand.TYPE:
			return SpawnUnitsCommand.new()
		GrantResourcesCommand.TYPE:
			return GrantResourcesCommand.new()
		TransferUnitsCommand.TYPE:
			return TransferUnitsCommand.new()
	return null
