class_name SaveListing
extends RefCounted
## The rows of the save/load screen (F10): one per slot, from the headers only
## (SaveSlots.list), already translated so the UI shows them as they are.
## Row keys: slot, label, filled, damaged, title, when, civs, map, mode, played.

## Slots offered when saving (the quick slot and autosaves are written by F5 and the clock).
static func save_slots() -> Array[StringName]:
	var slots: Array[StringName] = []
	for index: int in range(1, SaveSlots.MANUAL_COUNT + 1):
		slots.append(SaveSlots.manual_slot(index))
	return slots


## Rows for saving (manual slots) or loading (every slot), in the order of SaveSlots.all_slots.
static func rows(saves: SaveService, for_saving: bool, missions: CampaignCatalog) -> Array[Dictionary]:
	var listing: Dictionary[StringName, SaveFile.Result] = saves.slots.list()
	var wanted: Array[StringName] = save_slots() if for_saving else SaveSlots.all_slots()
	var result: Array[Dictionary] = []
	for slot: StringName in wanted:
		var entry: SaveFile.Result = listing.get(slot)
		result.append(row(slot, entry, missions))
	return result


static func row(slot: StringName, entry: SaveFile.Result, missions: CampaignCatalog) -> Dictionary:
	var data: Dictionary = {"slot": slot, "label": SaveService.slot_label(slot), "filled": false, "damaged": false,
		"title": "", "when": "", "civs": "", "map": "", "mode": "", "played": ""}
	if entry == null or entry.status == SaveFile.Status.MISSING:
		return data
	if entry.header == null or entry.status == SaveFile.Status.NEWER_VERSION:
		data["damaged"] = true
		data["title"] = _t("SAVE_ERROR_" + SaveFile.status_name(entry.status).to_upper().replace(" ", "_"))
		return data
	var header: SaveHeader = entry.header
	data["filled"] = true
	data["title"] = header.title if not header.title.is_empty() else data["label"]
	data["when"] = header.saved_local.replace("T", " ").left(16)
	data["civs"] = _civ_names(header)
	data["map"] = _map_name(header, missions)
	data["mode"] = _t("SAVE_MODE_CAMPAIGN" if header.mode == SaveHeader.Mode.CAMPAIGN else "SAVE_MODE_SKIRMISH")
	data["played"] = UIFormat.clock(header.game_seconds)
	return data


static func _civ_names(header: SaveHeader) -> String:
	var civs: DefCatalog = World.load_civ_defs()
	var names: PackedStringArray = [_civ_name(civs, header.player_civ)]
	for civ: StringName in header.other_civs:
		names.append(_civ_name(civs, civ))
	return (" " + _t("SAVE_VERSUS") + " ").join(names)


static func _civ_name(civs: DefCatalog, civ_id: StringName) -> String:
	var civ: CivilizationDef = civs.get_by_id(civ_id) as CivilizationDef
	return _t(civ.name_key) if civ != null else _t("SAVE_CIV_NONE")


static func _map_name(header: SaveHeader, missions: CampaignCatalog) -> String:
	if header.mode == SaveHeader.Mode.CAMPAIGN:
		var mission: MissionDef = missions.get_mission(header.mission_id) if missions != null else null
		return _t(mission.title_key) if mission != null else String(header.mission_id)
	return "%s %d×%d" % [_t("MAP_" + String(header.map_id).to_upper()), header.map_size.x, header.map_size.y]


static func _t(key: String) -> String:
	return TranslationServer.translate(key)
