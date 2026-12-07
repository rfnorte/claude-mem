class_name SimSystem
extends RefCounted
## Base of the systems run by World.tick() in a fixed order (TECHNICAL_ARCHITECTURE §7.3).
## Systems hold no per-entity nodes; they iterate the world's entities.


func tick(_world: World) -> void:
	pass
