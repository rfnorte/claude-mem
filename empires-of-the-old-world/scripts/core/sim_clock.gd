class_name SimClock
extends RefCounted
## Fixed-step simulation clock (TECHNICAL_ARCHITECTURE §7.2, ADR-004).
## Real time is accumulated and converted into whole ticks; at most
## MAX_TICKS_PER_FRAME run per frame (no "spiral of death"). `alpha` is the
## fraction of the next tick already elapsed, used by views to interpolate.

const TICK_RATE: int = 20
const TICK_SECONDS: float = 1.0 / TICK_RATE
const MAX_TICKS_PER_FRAME: int = 4

## Game speed multiplier (1.0 = normal).
var speed: float = 1.0
var _accumulator: float = 0.0


## Adds `delta` real seconds; returns how many ticks must run now.
func advance(delta: float) -> int:
	_accumulator += maxf(delta, 0.0) * speed
	var ticks: int = mini(int(_accumulator / TICK_SECONDS), MAX_TICKS_PER_FRAME)
	_accumulator -= ticks * TICK_SECONDS
	# Drop the backlog that could not be processed instead of catching up forever.
	_accumulator = minf(_accumulator, TICK_SECONDS)
	return ticks


func get_alpha() -> float:
	return clampf(_accumulator / TICK_SECONDS, 0.0, 1.0)


func reset() -> void:
	_accumulator = 0.0
