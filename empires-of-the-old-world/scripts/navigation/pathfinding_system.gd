class_name PathfindingSystem
extends SimSystem
## Tick step 6 (TECHNICAL_ARCHITECTURE §7.3): serves queued path requests within the budget.

var navigator: Navigator


func _init(nav: Navigator) -> void:
	navigator = nav


func tick(world: World) -> void:
	navigator.process_requests(world)
