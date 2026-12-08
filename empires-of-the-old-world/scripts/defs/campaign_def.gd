class_name CampaignDef
extends Resource
## A civilization's campaign (CAMPAIGN.md §2): its protagonist and chapters in
## order. Missions unlock one after the other (CampaignProgress).

@export var id: StringName = &""
@export var civ: StringName = &""
## Position in the campaign list (ascending).
@export var order: int = 0
@export var title_key: String = ""
@export var protagonist_key: String = ""
@export var date_key: String = ""
@export var intro_key: String = ""
## Seed of the campaign map drawing (coasts and relief, CampaignMapArt).
@export var map_seed: int = 1
## Share of land on the campaign map (0..1).
@export var map_land: float = 0.55
## Names written on the campaign map: label keys and their positions (fractions).
@export var map_labels: PackedStringArray = []
@export var map_label_positions: PackedVector2Array = []
@export var chapters: Array[ChapterDef] = []


## Missions in play order.
func get_missions() -> Array[MissionDef]:
	var missions: Array[MissionDef] = []
	for chapter: ChapterDef in chapters:
		missions.append_array(chapter.missions)
	return missions
