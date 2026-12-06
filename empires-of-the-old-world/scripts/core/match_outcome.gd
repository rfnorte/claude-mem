class_name MatchOutcome
extends RefCounted
## Result of a finished match, shared by the game flow, UI and statistics.

enum Value { NONE, VICTORY, DEFEAT, SURRENDER }


## Translation key used by the UI to describe an outcome.
static func to_translation_key(outcome: Value) -> String:
	match outcome:
		Value.VICTORY:
			return "GAMEOVER_VICTORY"
		Value.DEFEAT:
			return "GAMEOVER_DEFEAT"
		Value.SURRENDER:
			return "GAMEOVER_SURRENDER"
		_:
			return ""


static func is_win(outcome: Value) -> bool:
	return outcome == Value.VICTORY
