class_name MissionDef
extends Resource
## A campaign mission, entirely data (CAMPAIGN.md §2): the map, the sides, what
## stands on the map at the start, named areas, the people, the goals, the
## triggers that tell the story, and the history behind it. Run by the
## Campaign module (MissionRunner); checked by MissionValidator.

@export var id: StringName = &""
@export var title_key: String = ""
@export var place_key: String = ""
@export var date_key: String = ""
@export var briefing_key: String = ""
## Text of the result screen after a victory (translation key).
@export var epilogue_key: String = ""
@export var map: MissionMapDef
@export var players: Array[MissionPlayerDef] = []
@export var placements: Array[MissionPlacementDef] = []
@export var areas: Array[MissionAreaDef] = []
## Area the camera starts on.
@export var start_area: StringName = &""
@export var characters: Array[CharacterDef] = []
@export var objectives: Array[ObjectiveDef] = []
@export var triggers: Array[TriggerDef] = []
@export var dialogues: Array[DialogueDef] = []
## What history says (briefing) and the cards events can show (by id).
@export var history: Array[HistoryNoteDef] = []
## Codex entries unlocked by a victory (more can be unlocked by actions).
@export var codex_unlocks: Array[StringName] = []
## Spawn counts of `scaled` actions are multiplied by this, per difficulty (easy, normal, hard).
@export var spawn_scale: PackedFloat32Array = [0.6, 1.0, 1.4]
## The mission is won when every primary objective is completed.
@export var win_on_primaries: bool = true
## The mission is lost when the player has no units or relevant buildings left.
@export var lose_on_elimination: bool = true


func get_area(area_id: StringName) -> MissionAreaDef:
	for area: MissionAreaDef in areas:
		if area.id == area_id:
			return area
	return null


func get_objective(objective_id: StringName) -> ObjectiveDef:
	for objective: ObjectiveDef in objectives:
		if objective.id == objective_id:
			return objective
	return null


func get_dialogue(dialogue_id: StringName) -> DialogueDef:
	for dialogue: DialogueDef in dialogues:
		if dialogue.id == dialogue_id:
			return dialogue
	return null


func get_character(character_id: StringName) -> CharacterDef:
	for character: CharacterDef in characters:
		if character.id == character_id:
			return character
	return null


func get_note(note_id: StringName) -> HistoryNoteDef:
	for note: HistoryNoteDef in history:
		if note.id == note_id:
			return note
	return null


func get_player(player_id: int) -> MissionPlayerDef:
	for player: MissionPlayerDef in players:
		if player.id == player_id:
			return player
	return null
