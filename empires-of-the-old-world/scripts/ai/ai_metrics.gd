class_name AIMetrics
extends RefCounted
## Match metrics of one AI (AI.md §8): what the soak test and the debug panel
## report. Diagnostics only: the AI never decides on them.

const COST_SAMPLES: int = 40000

## Age reached -> seconds of the match.
var age_seconds: Dictionary[int, float] = {}
var villagers_at_12: int = -1
var first_attack: float = -1.0
var attacks: int = 0
var failed_attacks: int = 0
var state_changes: int = 0
## Idle villagers counted at each decision (average = idle_total / idle_samples).
var idle_samples: int = 0
var idle_total: int = 0
## Wall-clock cost of the ticks the AI worked on (microseconds).
var usec_total: int = 0
var usec_max: int = 0
var updates: int = 0
## Cumulated cost per phase of the decision (µs; bench_ai), not saved.
var phase_usec: Dictionary[StringName, int] = {}
## Cost of each working update (µs), for percentiles; not saved.
var costs: PackedInt32Array = PackedInt32Array()


func record_cost(usec: int) -> void:
	usec_total += usec
	usec_max = maxi(usec_max, usec)
	updates += 1
	if costs.size() < COST_SAMPLES:
		costs.append(usec)


func record_phase(phase: StringName, usec: int) -> void:
	phase_usec[phase] = phase_usec.get(phase, 0) + usec


## Seconds the AI reached `age` at (-1 when it did not).
func age_time(age: int) -> float:
	return age_seconds[age] if age_seconds.has(age) else -1.0


func idle_average() -> float:
	return idle_total / float(maxi(idle_samples, 1))


func to_dict() -> Dictionary:
	var ages: Dictionary = {}
	for age: int in age_seconds:
		ages[str(age)] = age_seconds[age]
	return {"age_seconds": ages, "villagers_at_12": villagers_at_12, "first_attack": first_attack,
		"attacks": attacks, "failed_attacks": failed_attacks, "state_changes": state_changes,
		"idle_samples": idle_samples, "idle_total": idle_total, "usec_total": usec_total, "usec_max": usec_max,
		"updates": updates}


static func from_dict(data: Dictionary) -> AIMetrics:
	var metrics: AIMetrics = AIMetrics.new()
	var ages: Dictionary = data.get("age_seconds", {})
	for key: Variant in ages:
		var seconds: float = ages[key]
		metrics.age_seconds[str(key).to_int()] = seconds
	metrics.villagers_at_12 = data.get("villagers_at_12", -1)
	metrics.first_attack = data.get("first_attack", -1.0)
	metrics.attacks = data.get("attacks", 0)
	metrics.failed_attacks = data.get("failed_attacks", 0)
	metrics.state_changes = data.get("state_changes", 0)
	metrics.idle_samples = data.get("idle_samples", 0)
	metrics.idle_total = data.get("idle_total", 0)
	metrics.usec_total = data.get("usec_total", 0)
	metrics.usec_max = data.get("usec_max", 0)
	metrics.updates = data.get("updates", 0)
	return metrics
