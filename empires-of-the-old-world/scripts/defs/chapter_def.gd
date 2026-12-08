class_name ChapterDef
extends Resource
## A chapter of a campaign: a moment of the protagonist's life, its place on
## the campaign map and the mission(s) that play it. A chapter without a
## mission yet is shown on the map as in preparation.

@export var id: StringName = &""
@export var title_key: String = ""
@export var date_key: String = ""
@export var summary_key: String = ""
## Position of the chapter's marker on the campaign map (fractions of the map, 0..1).
@export var map_position: Vector2 = Vector2(0.5, 0.5)
@export var missions: Array[MissionDef] = []
