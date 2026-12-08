class_name DialogueLineDef
extends Resource
## One line of a dialogue: who says it (CharacterDef id; empty = narrator) and what.

@export var speaker: StringName = &""
@export var text_key: String = ""
