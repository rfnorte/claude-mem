extends GutTest
## The shipped campaign content (F9, CAMPAIGN.md §6): every campaign validates
## with its texts translated in both languages, every civilization has a
## campaign with playable first and second chapters (F10), every text the campaigns show is
## drawable by the pixel font, history notes cover fact, legend and invention,
## and the generator reproduces data/ (same content; written elsewhere, only
## the paths and the path-derived ids of the cross-file references differ).

const LOCALES: Array[String] = ["pt_PT", "en"]
const TRANSLATIONS: Array[String] = ["res://localization/ui.%s.translation", "res://localization/campaign.%s.translation"]
const CAMPAIGN_CSV: String = "res://localization/campaign.csv"
const PLAYABLE_CIVS: Array[StringName] = [&"civ.byzantine", &"civ.viking", &"civ.mongol", &"civ.chinese"]
const Generator = preload("res://tools/campaigns/generate_campaigns.gd")

var _catalog: CampaignCatalog
var _messages: Dictionary[String, Array] = {}


func before_all() -> void:
	_catalog = CampaignCatalog.load_all()
	for locale: String in LOCALES:
		var list: Array[Translation] = []
		for pattern: String in TRANSLATIONS:
			list.append(load(pattern % locale) as Translation)
		_messages[locale] = list


func test_every_campaign_validates_with_texts_in_both_languages() -> void:
	var validator: MissionValidator = MissionValidator.new(_catalog.codex, _has_text)
	assert_eq(_catalog.campaigns.size(), 4)
	for campaign: CampaignDef in _catalog.campaigns:
		assert_eq(validator.validate_campaign(campaign), PackedStringArray(), String(campaign.id))


func test_each_civilization_has_a_campaign_with_four_chapters_and_two_playable() -> void:
	var civs: Array[StringName] = []
	for campaign: CampaignDef in _catalog.campaigns:
		civs.append(campaign.civ)
		assert_eq(campaign.chapters.size(), 4, String(campaign.id))
		assert_false(campaign.chapters[0].missions.is_empty(), "%s: chapter I is playable" % campaign.id)
		assert_false(campaign.chapters[1].missions.is_empty(), "%s: chapter II is playable" % campaign.id)
		for mission: MissionDef in campaign.get_missions():
			assert_eq(mission.players[0].civ, campaign.civ, "%s: played with its civilization" % mission.id)
	civs.sort()
	var expected: Array[StringName] = PLAYABLE_CIVS.duplicate()
	expected.sort()
	assert_eq(civs, expected)


func test_chapter_ii_opens_once_chapter_i_is_won() -> void:
	for campaign: CampaignDef in _catalog.campaigns:
		var first: MissionDef = campaign.chapters[0].missions[0]
		var second: MissionDef = campaign.chapters[1].missions[0]
		var progress: CampaignProgress = CampaignProgress.new()
		assert_eq(progress.status(campaign, second.id), CampaignProgress.Status.LOCKED, String(second.id))
		var won: MissionResult = MissionResult.new()
		won.mission_id = first.id
		won.victory = true
		progress.record(won)
		assert_eq(progress.status(campaign, second.id), CampaignProgress.Status.AVAILABLE, String(second.id))
		assert_eq(progress.next_mission(campaign), second)


func test_each_mission_separates_fact_legend_and_invention() -> void:
	for mission: MissionDef in _catalog.all_missions():
		var statuses: Array[int] = []
		for note: HistoryNoteDef in mission.history:
			statuses.append(note.status)
			assert_false(note.source_key.is_empty(), "%s/%s has sources" % [mission.id, note.id])
		for status: int in [HistoryNoteDef.Status.FACT, HistoryNoteDef.Status.LEGEND, HistoryNoteDef.Status.CREATIVE]:
			assert_has(statuses, status, "%s: a note with status %d" % [mission.id, status])


func test_codex_entries_are_translated_and_unlocked_by_a_mission() -> void:
	var unlocked: Array[StringName] = []
	for mission: MissionDef in _catalog.all_missions():
		unlocked.append_array(mission.codex_unlocks)
	assert_eq(_catalog.codex.size(), 12)
	for entry_id: StringName in _catalog.codex.ids():
		var entry: CodexEntryDef = _catalog.codex.get_by_id(entry_id)
		assert_has(unlocked, entry.id)
		for key: String in [entry.title_key, entry.body_key, entry.source_key]:
			assert_true(_has_text(key), "%s: %s translated" % [entry.id, key])


func test_campaign_texts_use_only_glyphs_of_the_pixel_font() -> void:
	var font: Font = load(UISkin.FONT_PATH)
	var missing: Dictionary[String, String] = {}
	var file: FileAccess = FileAccess.open(CAMPAIGN_CSV, FileAccess.READ)
	file.get_csv_line()  # header: keys, then one column per locale
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		for column: int in range(1, row.size()):
			var text: String = row[column].c_unescape()
			for index: int in text.length():
				if text[index] != "\n" and not font.has_char(text.unicode_at(index)):
					missing[text[index]] = row[0]
	assert_eq(missing, {} as Dictionary[String, String])


func test_generator_reproduces_the_shipped_files() -> void:
	var out: String = "user://test_campaign_content"
	_remove(out)
	assert_eq(Generator.write_all(out), 0)
	var files: PackedStringArray = _files(out)
	assert_gt(files.size(), 12)
	var ids: RegEx = RegEx.create_from_string("\\b[0-9]+_[a-z0-9]{5}\\b")
	for relative: String in files:
		var generated: String = FileAccess.get_file_as_string(out.path_join(relative)).replace(out, "res://data")
		var shipped: String = FileAccess.get_file_as_string("res://data".path_join(relative))
		assert_eq(ids.sub(generated, "id", true).md5_text(), ids.sub(shipped, "id", true).md5_text(), relative)
	_remove(out)


func _has_text(key: String) -> bool:
	for locale: String in LOCALES:
		var found: bool = false
		for translation: Translation in _messages[locale]:
			found = found or not String(translation.get_message(key)).is_empty()
		if not found:
			return false
	return true


## Relative paths of every file under `root`.
func _files(root: String, prefix: String = "") -> PackedStringArray:
	var found: PackedStringArray = []
	var folder: String = root.path_join(prefix)
	for file_name: String in DirAccess.get_files_at(folder):
		found.append(prefix.path_join(file_name))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(root, prefix.path_join(sub)))
	return found


func _remove(root: String) -> void:
	if not DirAccess.dir_exists_absolute(root):
		return
	for relative: String in _files(root):
		DirAccess.remove_absolute(root.path_join(relative))
	for sub: String in DirAccess.get_directories_at(root):
		_remove(root.path_join(sub))
	DirAccess.remove_absolute(root)
