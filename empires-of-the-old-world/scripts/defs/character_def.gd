class_name CharacterDef
extends Resource
## A person of a campaign (CAMPAIGN.md §2): who speaks in the dialogues, how
## the portrait looks (drawn from these fields, CharacterPortraitArt) and
## whether the person is historical. A hero on the map is a tagged unit:
## `unit_tag` names the tag of the mission that holds it.

enum Headgear { NONE, CROWN, HELMET, FUR_HAT, SCHOLAR_CAP, HOOD, WAR_CAP }
enum Beard { NONE, SHORT, FULL, LONG, MOUSTACHE }

@export var id: StringName = &""
@export var name_key: String = ""
## Rank or role in the story (translation key), e.g. "Emperor of the Romans".
@export var role_key: String = ""
## Historical status: a documented person, a figure of tradition, or invented.
@export var status: HistoryNoteDef.Status = HistoryNoteDef.Status.FACT
@export var bio_key: String = ""
## Tag of the unit that embodies the character on the map (empty: none).
@export var unit_tag: StringName = &""

@export_group("Portrait")
@export var skin: Color = Color("c89a74")
@export var hair: Color = Color("3a2a1e")
@export var beard: Beard = Beard.SHORT
@export var headgear: Headgear = Headgear.NONE
@export var garment: Color = Color("6e2430")
@export var trim: Color = Color("d8b25a")
## Older faces get lines and greyer hair.
@export var aged: bool = false
