extends GutTest
## AICommandBudget (AI.md §6): the actions-per-minute token bucket that sets
## how fast a difficulty can act.


func test_bucket_refills_at_the_profile_rate() -> void:
	var budget: AICommandBudget = AICommandBudget.new(60, SimClock.TICK_SECONDS)
	while budget.spend():
		pass
	assert_false(budget.can_spend())
	for _i: int in roundi(1.0 / SimClock.TICK_SECONDS):
		budget.refill()
	assert_true(budget.can_spend(), "one action per second at 60 APM")
	assert_true(budget.spend())
	assert_false(budget.spend(), "nothing spent from an empty bucket")


func test_capacity_limits_bursts() -> void:
	var budget: AICommandBudget = AICommandBudget.new(90, SimClock.TICK_SECONDS)
	for _i: int in 10000:
		budget.refill()
	assert_eq(budget.tokens, budget.capacity)
	assert_eq(budget.capacity, 9.0)
	assert_eq(AICommandBudget.new(20, SimClock.TICK_SECONDS).capacity, 3.0, "at least three")


func test_round_trip_and_clamping() -> void:
	var budget: AICommandBudget = AICommandBudget.new(45, SimClock.TICK_SECONDS)
	budget.spend()
	budget.spend()
	var restored: AICommandBudget = AICommandBudget.new(45, SimClock.TICK_SECONDS)
	restored.load_dict(budget.to_dict())
	assert_eq(restored.tokens, budget.tokens)
	restored.load_dict({"tokens": 1000.0})
	assert_eq(restored.tokens, restored.capacity)
