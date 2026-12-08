class_name AICommandBudget
extends RefCounted
## Actions per minute of an AI as a token bucket (AI.md §6): tokens refill at
## actions_per_minute / 60 per second up to `capacity`; each command spends one.
## The budget is what makes an easy AI slow to react, not hidden penalties.

var per_tick: float
var capacity: float
var tokens: float


func _init(actions_per_minute: int, tick_seconds: float) -> void:
	per_tick = actions_per_minute / 60.0 * tick_seconds
	capacity = maxf(3.0, actions_per_minute / 10.0)
	tokens = capacity


func refill() -> void:
	tokens = minf(capacity, tokens + per_tick)


func can_spend() -> bool:
	return tokens >= 1.0


## Spends one token; false (nothing spent) when the bucket is empty.
func spend() -> bool:
	if tokens < 1.0:
		return false
	tokens -= 1.0
	return true


func to_dict() -> Dictionary:
	return {"tokens": tokens}


func load_dict(data: Dictionary) -> void:
	var saved: float = data.get("tokens", capacity)
	tokens = clampf(saved, 0.0, capacity)
