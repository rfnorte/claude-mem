class_name AIStrategy
extends RefCounted
## Strategic state machine of the AI (AI.md §4). `decide` is a pure function
## of the situation and the profile; AIPlayer calls it at most at 2 Hz and
## logs every change with its reason. Defence preempts every state; any other
## change waits for profile.state_min_seconds in the current state
## (hysteresis: no flip-flopping between two states).
##
##   DEVELOPMENT ──villagers ≥ age-up──► EXPANSION ──age reached──► DEVELOPMENT
##   DEVELOPMENT ──army time + economy──► MILITARY_PREP ──army ready──► ATTACK
##   ATTACK ──wiped out / losses / ──► RECOVERY ──rebuilt──► DEVELOPMENT
##   any ──threat near the base──► DEFENSE ──clear──► DEVELOPMENT | RECOVERY

enum State { DEVELOPMENT, EXPANSION, DEFENSE, MILITARY_PREP, ATTACK, RECOVERY }

const STATE_NAMES: PackedStringArray = ["development", "expansion", "defense", "military_prep", "attack", "recovery"]
## A threat weaker than this share of the army at home is handled without
## leaving the current state (the home army answers it).
const MINOR_THREAT_SHARE: float = 0.35
## Seconds without an enemy near the base before a defence ends.
const DEFENSE_CLEAR_SECONDS: float = 8.0
## An attack is recalled when the threat at home reaches this share of the army.
const RECALL_SHARE: float = 0.5
## Villagers lost during a defence that send the AI to recover afterwards.
const HEAVY_LOSSES: int = 3
## Share of the villager target to keep before preparing an army, and to reach again when recovering.
const ECONOMY_READY: float = 0.7
const ECONOMY_REBUILT: float = 0.8
## EXPANSION waits this long for the age research to start; past it the AI
## prepares for war and leaves the age alone for AGE_HOLD_SECONDS (an age out
## of reach — a missing building, a resource never gathered — must not freeze
## it at peace, saving for good: seen in the soak with Hard stuck at age 3).
const EXPANSION_PATIENCE_SECONDS: float = 240.0
const AGE_HOLD_SECONDS: float = 300.0


class Decision:
	var state: State
	## Empty when the state does not change.
	var reason: String

	func _init(next_state: State, why: String) -> void:
		state = next_state
		reason = why


static func state_name(state: int) -> String:
	return STATE_NAMES[clampi(state, 0, STATE_NAMES.size() - 1)]


## Next state for `situation`; `attack_ratio` is the profile's ratio after
## adaptation (raised by failed attacks).
static func decide(situation: AISituation, profile: AIProfileDef, attack_ratio: float) -> Decision:
	var current: State = situation.state as State
	# Enemy villagers working near the base are no threat to the economy (the
	# home army still chases them, AIMilitary.command): only soldiers count.
	var threatened: bool = situation.threat_strength > 0.0 \
		and situation.threat_strength >= situation.home_strength * MINOR_THREAT_SHARE
	if threatened and current != State.DEFENSE:
		if current != State.ATTACK or situation.threat_strength >= situation.army_strength * RECALL_SHARE:
			return Decision.new(State.DEFENSE, "%d enemies near the base (strength %.0f)" % [
				situation.threat_count, situation.threat_strength])
	if current == State.DEFENSE:
		if threatened or situation.threat_free_seconds < DEFENSE_CLEAR_SECONDS:
			return Decision.new(current, "")
		if situation.villagers_lost >= HEAVY_LOSSES:
			return Decision.new(State.RECOVERY, "threat cleared after losing %d villagers" % situation.villagers_lost)
		var resume: State = situation.resume_state as State
		if resume in [State.DEFENSE, State.ATTACK]:
			resume = State.MILITARY_PREP if resume == State.ATTACK else State.DEVELOPMENT
		return Decision.new(resume, "threat cleared")
	if situation.state_seconds < profile.state_min_seconds:
		return Decision.new(current, "")
	match current:
		State.ATTACK:
			return _from_attack(situation, profile)
		State.RECOVERY:
			if situation.state_seconds >= profile.recovery_seconds \
					and situation.villagers >= situation.villager_target * ECONOMY_REBUILT:
				return Decision.new(State.DEVELOPMENT, "economy rebuilt (%d villagers)" % situation.villagers)
			return Decision.new(current, "")
	return _from_peace(situation, profile, attack_ratio)


static func _from_attack(situation: AISituation, profile: AIProfileDef) -> Decision:
	if situation.attackers == 0:
		return Decision.new(State.RECOVERY, "attack wiped out (%d sent)" % situation.attackers_sent)
	var lost: float = 1.0 - situation.attackers / float(maxi(situation.attackers_sent, 1))
	if profile.retreat_loss_ratio > 0.0 and lost >= profile.retreat_loss_ratio:
		return Decision.new(State.RECOVERY, "retreat: lost %d%% of the attack" % roundi(lost * 100.0))
	if not situation.has_target:
		return Decision.new(State.MILITARY_PREP, "no enemy building left to attack")
	return Decision.new(State.ATTACK, "")


## DEVELOPMENT, EXPANSION and MILITARY_PREP.
static func _from_peace(situation: AISituation, profile: AIProfileDef, attack_ratio: float) -> Decision:
	var current: State = situation.state as State
	var army_ready: bool = situation.seconds >= profile.first_attack_seconds and situation.has_target \
		and situation.army_size >= profile.min_attack_size \
		and situation.army_strength >= situation.enemy_strength * attack_ratio
	if army_ready and current != State.EXPANSION:
		return Decision.new(State.ATTACK, "army %d (strength %.0f) vs enemy %.0f, ratio %.2f" % [
			situation.army_size, situation.army_strength, situation.enemy_strength, attack_ratio])
	# The next age comes before preparing for war (an army bought first would eat
	# the age's food for good); a rush is answered by DEFENSE, not by waiting.
	var age_ready: bool = situation.age_up_threshold >= 0 and situation.villagers >= situation.age_up_threshold
	if current == State.EXPANSION:  # held until the age is reached, even if villagers are lost meanwhile
		if situation.age > situation.expansion_age or situation.age_up_threshold < 0:
			return Decision.new(State.DEVELOPMENT, "age %d reached" % situation.age)
		if not situation.aging_up and situation.state_seconds >= EXPANSION_PATIENCE_SECONDS:
			return Decision.new(State.MILITARY_PREP, "age %d out of reach: on hold" % (situation.age + 1))
		return Decision.new(current, "")
	if age_ready and not situation.aging_up and not situation.age_on_hold:
		return Decision.new(State.EXPANSION, "%d villagers: next age" % situation.villagers)
	if current == State.DEVELOPMENT and situation.seconds >= profile.military_start_seconds:
		if situation.villagers >= situation.villager_target * ECONOMY_READY:
			return Decision.new(State.MILITARY_PREP, "economy ready (%d/%d villagers)" % [
				situation.villagers, situation.villager_target])
		if situation.enemy_strength > situation.army_strength:
			return Decision.new(State.MILITARY_PREP, "enemy army stronger (%.0f vs %.0f)" % [
				situation.enemy_strength, situation.army_strength])
	return Decision.new(current, "")
