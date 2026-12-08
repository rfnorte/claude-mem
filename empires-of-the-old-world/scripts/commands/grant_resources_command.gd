class_name GrantResourcesCommand
extends Command
## Scenario command (F9, campaign): adds `amount` of `resource` to the stock of
## `receiver` (a negative amount takes it away, never below zero). Issued by
## the mission (player 0).

const TYPE: StringName = &"grant_resources"

var receiver: int = 0
var resource: StringName = &""
var amount: int = 0


func _init(receiving_player: int = 0, resource_type: StringName = &"", quantity: int = 0) -> void:
	type = TYPE
	receiver = receiving_player
	resource = resource_type
	amount = quantity


func to_dict() -> Dictionary:
	var data: Dictionary = super.to_dict()
	data.merge({"receiver": receiver, "resource": String(resource), "amount": amount})
	return data


func load_dict(data: Dictionary) -> bool:
	if not super.load_dict(data):
		return false
	receiver = data.get("receiver", 0)
	resource = StringName(str(data.get("resource", "")))
	amount = data.get("amount", 0)
	return receiver > 0 and not resource.is_empty()
