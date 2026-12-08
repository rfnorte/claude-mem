class_name CodexEntryDef
extends Resource
## An article of the Codex (CAMPAIGN.md §5), unlocked by missions. Separates
## fact, tradition and the game's own inventions like the history notes.

@export var id: StringName = &""
@export var civ: StringName = &""
@export var status: HistoryNoteDef.Status = HistoryNoteDef.Status.FACT
@export var title_key: String = ""
@export var body_key: String = ""
@export var source_key: String = ""
