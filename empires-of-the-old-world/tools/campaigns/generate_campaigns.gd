extends SceneTree
## Writes the campaign content (F9) from the sources in tools/campaigns:
## data/campaigns/<civ>/mission_<n>.tres and campaign.tres, the shared map
## legend and the Codex entries (data/codex). Deterministic (fixed sub-resource
## ids), so a re-run of unchanged sources changes no file
## (test_campaign_content.gd checks the output against data/). Usage:
##   godot --headless --path . -s res://tools/campaigns/generate_campaigns.gd [-- --out=<dir>]

const B = preload("res://tools/campaigns/campaign_builder.gd")
const SOURCES: Array[Script] = [
	preload("res://tools/campaigns/byzantine.gd"), preload("res://tools/campaigns/viking.gd"),
	preload("res://tools/campaigns/mongol.gd"), preload("res://tools/campaigns/chinese.gd"),
]
const DATA_DIR: String = "res://data"


func _initialize() -> void:
	var out: String = DATA_DIR
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	var failures: int = write_all(out)
	print("[campaigns] %s" % ("written to " + out if failures == 0 else "%d file(s) failed" % failures))
	quit(1 if failures > 0 else 0)


## Writes every file under `data_dir` (res://data, or a test folder); returns the number of failures.
static func write_all(data_dir: String) -> int:
	var failures: int = 0
	var legend: MapLegendDef = B.legend()
	failures += _save(legend, data_dir.path_join("campaigns/campaign_legend.tres"))
	for source: Script in SOURCES:
		var campaign: CampaignDef = source.call(&"build")
		var folder: String = data_dir.path_join("campaigns").path_join(String(campaign.civ).trim_prefix("civ."))
		var index: int = 0
		for mission: MissionDef in campaign.get_missions():
			index += 1
			mission.map.legend = legend
			failures += _save(mission, folder.path_join("mission_%d.tres" % index))
		failures += _save(campaign, folder.path_join("campaign.tres"))
		var entries: Array[CodexEntryDef] = source.call(&"codex_entries")
		for entry: CodexEntryDef in entries:
			failures += _save(entry, data_dir.path_join("codex").path_join(String(entry.id).trim_prefix("codex.") + ".tres"))
	return failures


static func _save(resource: Resource, path: String) -> int:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_number(resource, [0], {})
	resource.take_over_path(path)
	var err: Error = ResourceSaver.save(resource, path)
	if err != OK:
		push_error("could not save %s (%s)" % [path, error_string(err)])
		return 1
	return 0


## Gives every embedded sub-resource a fixed id in visiting order (stable files).
static func _number(resource: Resource, counter: Array, seen: Dictionary) -> void:
	for property: Dictionary in resource.get_property_list():
		if not (property["usage"] & PROPERTY_USAGE_STORAGE):
			continue
		var property_name: StringName = property["name"]
		var value: Variant = resource.get(property_name)
		var children: Array = value if value is Array else [value]
		for child: Variant in children:
			if child is Resource and not seen.has(child):
				var sub: Resource = child
				seen[sub] = true
				if sub.resource_path.is_empty() or sub.resource_path.contains("::"):
					counter[0] += 1
					sub.resource_scene_unique_id = "r%d" % counter[0]
				_number(sub, counter, seen)
