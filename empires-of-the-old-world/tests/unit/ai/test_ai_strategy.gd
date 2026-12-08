extends GutTest
## AIStrategy (AI.md §4): the six strategic states, their transitions and the
## hysteresis that keeps the AI from flip-flopping between decisions.

const State := AIStrategy.State

var _profile: AIProfileDef


func before_each() -> void:
	_profile = AIPlayer.load_profile(&"normal")


## A peaceful situation `seconds` into the match, in `state` for a long time.
func _situation(state: int, seconds: float = 300.0) -> AISituation:
	var situation: AISituation = AISituation.new()
	situation.seconds = seconds
	situation.state = state
	situation.state_seconds = 600.0
	situation.villagers = 10
	situation.villager_target = _profile.villager_target(1)
	situation.age_up_threshold = _profile.age_up_threshold(1)
	situation.threat_free_seconds = 600.0
	situation.has_target = true
	return situation


func _decide(situation: AISituation) -> AIStrategy.State:
	return AIStrategy.decide(situation, _profile, _profile.attack_strength_ratio).state


func test_development_holds_while_the_economy_grows() -> void:
	var decision: AIStrategy.Decision = AIStrategy.decide(_situation(State.DEVELOPMENT), _profile, 1.4)
	assert_eq(decision.state, State.DEVELOPMENT)
	assert_eq(decision.reason, "", "no change, no reason logged")


func test_enough_villagers_start_the_next_age() -> void:
	var situation: AISituation = _situation(State.DEVELOPMENT)
	situation.villagers = situation.age_up_threshold
	assert_eq(_decide(situation), State.EXPANSION)
	situation.aging_up = true
	assert_eq(_decide(situation), State.DEVELOPMENT, "already researching: no second order")


func test_expansion_is_held_until_the_age_is_reached_even_after_losses() -> void:
	var situation: AISituation = _situation(State.EXPANSION)
	situation.state_seconds = AIStrategy.EXPANSION_PATIENCE_SECONDS - 1.0
	situation.expansion_age = 1
	situation.villagers = 3
	assert_eq(_decide(situation), State.EXPANSION)
	situation.aging_up = true
	situation.state_seconds = AIStrategy.EXPANSION_PATIENCE_SECONDS * 3.0
	assert_eq(_decide(situation), State.EXPANSION, "a long age research keeps it")
	situation.age = 2
	assert_eq(_decide(situation), State.DEVELOPMENT)


## Regression (soak): Hard sat in EXPANSION at age 3 for 20+ minutes, saving for
## an age whose building requirement it never met, and never attacked.
func test_an_age_out_of_reach_puts_expansion_on_hold() -> void:
	var situation: AISituation = _situation(State.EXPANSION)
	situation.expansion_age = 1
	situation.villagers = situation.age_up_threshold
	situation.state_seconds = AIStrategy.EXPANSION_PATIENCE_SECONDS
	var decision: AIStrategy.Decision = AIStrategy.decide(situation, _profile, _profile.attack_strength_ratio)
	assert_eq(decision.state, State.MILITARY_PREP, "prepares for war instead of waiting")
	assert_string_contains(decision.reason, "on hold")
	situation.state = State.DEVELOPMENT
	situation.age_on_hold = true
	assert_ne(_decide(situation), State.EXPANSION, "does not go straight back while on hold")
	situation.age_on_hold = false
	assert_eq(_decide(situation), State.EXPANSION, "tries again once the hold is over")


func test_military_preparation_starts_with_a_ready_economy() -> void:
	var situation: AISituation = _situation(State.DEVELOPMENT, _profile.military_start_seconds)
	situation.age_up_threshold = -1
	situation.villagers = situation.villager_target
	assert_eq(_decide(situation), State.MILITARY_PREP)
	situation.seconds = _profile.military_start_seconds - 1.0
	assert_eq(_decide(situation), State.DEVELOPMENT, "not before military_start_seconds")


func test_a_stronger_enemy_army_starts_military_preparation_early() -> void:
	var situation: AISituation = _situation(State.DEVELOPMENT, _profile.military_start_seconds)
	situation.age_up_threshold = -1
	situation.villagers = 2
	situation.enemy_strength = 50.0
	assert_eq(_decide(situation), State.MILITARY_PREP)


func test_attack_needs_time_size_ratio_and_a_target() -> void:
	var situation: AISituation = _situation(State.MILITARY_PREP, _profile.first_attack_seconds)
	situation.army_size = _profile.min_attack_size
	situation.army_strength = 140.0
	situation.enemy_strength = 100.0
	assert_eq(_decide(situation), State.ATTACK)
	situation.army_strength = 120.0
	assert_eq(_decide(situation), State.MILITARY_PREP, "ratio below the profile's")
	situation.army_strength = 140.0
	situation.has_target = false
	assert_eq(_decide(situation), State.MILITARY_PREP, "nowhere to go")
	situation.has_target = true
	situation.army_size = _profile.min_attack_size - 1
	assert_eq(_decide(situation), State.MILITARY_PREP, "army too small")


func test_only_armed_threats_trigger_defence() -> void:
	var situation: AISituation = _situation(State.DEVELOPMENT)
	situation.threat_count = 4
	situation.threat_strength = 0.0  # villagers gathering near the base
	assert_eq(_decide(situation), State.DEVELOPMENT)
	situation.threat_strength = 10.0
	situation.home_strength = 100.0
	assert_eq(_decide(situation), State.DEVELOPMENT, "a minor raid is left to the home army")
	situation.threat_strength = 40.0
	assert_eq(_decide(situation), State.DEFENSE)


func test_defence_ends_only_after_a_quiet_spell() -> void:
	var situation: AISituation = _situation(State.DEFENSE)
	situation.resume_state = State.DEVELOPMENT
	situation.threat_free_seconds = AIStrategy.DEFENSE_CLEAR_SECONDS - 1.0
	assert_eq(_decide(situation), State.DEFENSE)
	situation.threat_free_seconds = AIStrategy.DEFENSE_CLEAR_SECONDS
	assert_eq(_decide(situation), State.DEVELOPMENT, "back to what it was doing")
	situation.resume_state = State.ATTACK
	assert_eq(_decide(situation), State.MILITARY_PREP, "an interrupted attack is prepared again")
	situation.villagers_lost = AIStrategy.HEAVY_LOSSES
	assert_eq(_decide(situation), State.RECOVERY)


func test_an_attack_is_recalled_only_by_a_serious_threat() -> void:
	var situation: AISituation = _situation(State.ATTACK)
	situation.attackers = 10
	situation.attackers_sent = 10
	situation.army_strength = 100.0
	situation.threat_strength = 30.0
	assert_eq(_decide(situation), State.ATTACK)
	situation.threat_strength = 60.0
	assert_eq(_decide(situation), State.DEFENSE)


func test_attack_losses_lead_to_recovery_and_back() -> void:
	var situation: AISituation = _situation(State.ATTACK)
	situation.attackers_sent = 10
	situation.attackers = 3
	assert_eq(_decide(situation), State.RECOVERY, "retreat after losing 70%")
	situation.attackers = 0
	assert_eq(_decide(situation), State.RECOVERY, "wiped out")
	situation.attackers = 9
	situation.has_target = false
	assert_eq(_decide(situation), State.MILITARY_PREP, "nothing left to attack")
	var recovery: AISituation = _situation(State.RECOVERY)
	recovery.villagers = 1
	assert_eq(_decide(recovery), State.RECOVERY)
	recovery.villagers = recovery.villager_target
	assert_eq(_decide(recovery), State.DEVELOPMENT)


func test_minimum_state_time_prevents_flip_flops() -> void:
	var situation: AISituation = _situation(State.MILITARY_PREP, _profile.first_attack_seconds)
	situation.state_seconds = _profile.state_min_seconds - 1.0
	situation.army_size = 50
	situation.army_strength = 1000.0
	assert_eq(_decide(situation), State.MILITARY_PREP)
	situation.state_seconds = _profile.state_min_seconds
	assert_eq(_decide(situation), State.ATTACK)


func test_state_names_cover_every_state() -> void:
	assert_eq(AIStrategy.STATE_NAMES.size(), State.size())
	assert_eq(AIStrategy.state_name(State.RECOVERY), "recovery")
	assert_eq(AIStrategy.state_name(99), "recovery", "clamped")
