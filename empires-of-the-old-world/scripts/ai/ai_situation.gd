class_name AISituation
extends RefCounted
## Snapshot of what the strategy decides on (AI.md §4), built by AIPlayer from
## its census and knowledge. Plain data so AIStrategy.decide stays a pure,
## testable function.

var seconds: float = 0.0
var state: int = 0
var state_seconds: float = 0.0
var villagers: int = 0
var villager_target: int = 0
var age: int = 1
## Age the AI was in when it entered EXPANSION (EXPANSION ends above it).
var expansion_age: int = 0
## True while the next age is being researched.
var aging_up: bool = false
## True for a while after an EXPANSION that never got the age research going.
var age_on_hold: bool = false
## Villagers needed for the next age (-1: the profile stops here).
var age_up_threshold: int = -1
var army_size: int = 0
var army_strength: float = 0.0
var enemy_strength: float = 0.0
var threat_count: int = 0
var threat_strength: float = 0.0
## Strength of the army not away on an attack.
var home_strength: float = 0.0
## Seconds since an enemy was last seen near the base.
var threat_free_seconds: float = 0.0
## State to go back to when a defence ends.
var resume_state: int = 0
## Units of the current attack still alive and how many it started with.
var attackers: int = 0
var attackers_sent: int = 0
## True when the AI knows an enemy building or has explored where one may be.
var has_target: bool = false
## Villagers lost since the last recovery decision.
var villagers_lost: int = 0
