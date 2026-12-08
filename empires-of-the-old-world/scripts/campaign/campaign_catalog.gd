class_name CampaignCatalog
extends RefCounted
## The campaigns of the game (data/campaigns/<name>/campaign.tres) in their
## list order, the Codex (data/codex) and lookups by mission.

const CAMPAIGN_DIR: String = "res://data/campaigns"
const CAMPAIGN_FILE: String = "campaign.tres"
const CODEX_DIR: String = "res://data/codex"

var campaigns: Array[CampaignDef] = []
var codex: DefCatalog


static func load_all(campaign_dir: String = CAMPAIGN_DIR, codex_dir: String = CODEX_DIR) -> CampaignCatalog:
	var catalog: CampaignCatalog = CampaignCatalog.new()
	for entry: String in ResourceLoader.list_directory(campaign_dir):
		if not entry.ends_with("/"):
			continue
		var path: String = campaign_dir.path_join(entry).path_join(CAMPAIGN_FILE)
		if ResourceLoader.exists(path):
			var campaign: CampaignDef = load(path) as CampaignDef
			if campaign != null:
				catalog.campaigns.append(campaign)
	catalog.campaigns.sort_custom(func(a: CampaignDef, b: CampaignDef) -> bool: return a.order < b.order)
	catalog.codex = DefCatalog.load_directory(codex_dir)
	return catalog


func get_campaign(campaign_id: StringName) -> CampaignDef:
	for campaign: CampaignDef in campaigns:
		if campaign.id == campaign_id:
			return campaign
	return null


func get_mission(mission_id: StringName) -> MissionDef:
	var campaign: CampaignDef = campaign_of(mission_id)
	if campaign == null:
		return null
	for mission: MissionDef in campaign.get_missions():
		if mission.id == mission_id:
			return mission
	return null


func campaign_of(mission_id: StringName) -> CampaignDef:
	for campaign: CampaignDef in campaigns:
		for mission: MissionDef in campaign.get_missions():
			if mission.id == mission_id:
				return campaign
	return null


## Every mission of every campaign, in list and play order.
func all_missions() -> Array[MissionDef]:
	var missions: Array[MissionDef] = []
	for campaign: CampaignDef in campaigns:
		missions.append_array(campaign.get_missions())
	return missions


func get_codex_entry(entry_id: StringName) -> CodexEntryDef:
	return codex.get_by_id(entry_id) as CodexEntryDef
