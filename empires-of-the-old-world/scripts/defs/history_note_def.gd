class_name HistoryNoteDef
extends Resource
## A piece of history told by a mission (CAMPAIGN.md §4, HISTORICAL_REFERENCE §8):
## what happened, and how far the game follows it. Shown in the briefing and,
## when an action fires it, as a historical event card during the mission.

## How the text relates to history: documented fact, tradition or legend, or
## an invention of the game (compressed events, composite characters...).
enum Status { FACT, LEGEND, CREATIVE }

@export var id: StringName = &""
@export var status: Status = Status.FACT
## Heading of the card (translation key), e.g. "The revolt of Bardas Skleros".
@export var title_key: String = ""
## Year or period as shown (translation key), e.g. "976".
@export var date_key: String = ""
@export var text_key: String = ""
## Short reference to the sources of HISTORICAL_REFERENCE §9 (translation key; empty for CREATIVE).
@export var source_key: String = ""


## Translation key of the status badge.
static func status_key(value: Status) -> String:
	return ["HISTORY_FACT", "HISTORY_LEGEND", "HISTORY_CREATIVE"][value]
