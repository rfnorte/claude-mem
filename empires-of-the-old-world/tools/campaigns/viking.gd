extends RefCounted
## Viking campaign (Harald Hardrada, c. 1015–1066). Chapter I is playable:
## wounded after Stiklestad (1030), Harald crosses the forests to the Swedish
## border with Rögnvald Brusason, hidden for a time at a remote farm.

const B = preload("res://tools/campaigns/campaign_builder.gd")
const FACT: HistoryNoteDef.Status = HistoryNoteDef.Status.FACT
const LEGEND: HistoryNoteDef.Status = HistoryNoteDef.Status.LEGEND
const CREATIVE: HistoryNoteDef.Status = HistoryNoteDef.Status.CREATIVE
const CIV: StringName = &"civ.viking"
const H = CharacterDef.Headgear
const D = CharacterDef.Beard


static func build() -> CampaignDef:
	var campaign: CampaignDef = B.campaign(&"campaign.viking", CIV, 2, "CAMP_VIK", 1030, 0.5)
	campaign.map_labels = ["CAMP_VIK_MAP_NORWAY", "CAMP_VIK_MAP_KYIV", "CAMP_VIK_MAP_MIKLAGARD", "CAMP_VIK_MAP_ENGLAND"]
	campaign.map_label_positions = [Vector2(0.30, 0.20), Vector2(0.66, 0.36), Vector2(0.70, 0.82), Vector2(0.10, 0.48)]
	campaign.chapters = [
		B.chapter(&"chapter.viking.1", "CAMP_VIK_CH1", Vector2(0.34, 0.30), [mission()]),
		B.chapter(&"chapter.viking.2", "CAMP_VIK_CH2", Vector2(0.72, 0.74)),
		B.chapter(&"chapter.viking.3", "CAMP_VIK_CH3", Vector2(0.38, 0.16)),
		B.chapter(&"chapter.viking.4", "CAMP_VIK_CH4", Vector2(0.16, 0.56)),
	]
	return campaign


static func codex_entries() -> Array[CodexEntryDef]:
	return [B.codex(&"codex.viking.stiklestad", CIV, "CODEX_STIKLESTAD", FACT),
		B.codex(&"codex.viking.harald", CIV, "CODEX_HARALD", FACT)]


static func mission() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.viking.1", "M_VIK1")
	m.map = B.map_def(&"map.viking.1", _map())
	m.players = [B.player(1, CIV, "M_VIK1_P1", &"none", 2), B.player(2, CIV, "M_VIK1_P2", &"none", 2)]
	m.placements = [
		B.place(&"unit.ulfhednar", 1, Vector2i(7, 31), 1, &"harald"),
		B.place(&"unit.veteran_guard", 1, Vector2i(8, 33), 1, &"rognvald"),
		B.place(&"unit.militia", 1, Vector2i(6, 33), 2),
		B.place(&"unit.spearman", 2, Vector2i(34, 22), 3, &"patrol_a"),
		B.place(&"unit.archer", 2, Vector2i(76, 18), 2, &"patrol_b"),
		B.place(&"unit.spearman", 2, Vector2i(80, 22), 2, &"patrol_b"),
		B.place(&"unit.spearman", 2, Vector2i(60, 46), 4, &"patrol_c"),
	]
	m.areas = [B.area(&"battlefield", Rect2i(1, 27, 10, 11)), B.area(&"farm", Rect2i(53, 7, 8, 7)),
		B.area(&"border", Rect2i(104, 12, 8, 40)), B.area(&"start", Rect2i(4, 28, 8, 8))]
	m.start_area = &"start"
	m.characters = [
		B.person(&"harald", "CHAR_HARALD", FACT, &"harald", {"beard": D.NONE, "hair": Color("d8b060"),
			"skin": Color("e0b896"), "garment": Color("2a4a7a"), "trim": Color("c8a050")}),
		B.person(&"rognvald", "CHAR_ROGNVALD", FACT, &"rognvald", {"headgear": H.HELMET, "beard": D.SHORT,
			"hair": Color("8a5a2a"), "skin": Color("d8ae8a"), "garment": Color("5a3a24"), "trim": Color("a08a5a")}),
		B.person(&"farmer", "CHAR_FARMER", LEGEND, &"", {"headgear": H.HOOD, "beard": D.FULL, "aged": true,
			"hair": Color("6a5a48"), "skin": Color("d0a07c"), "garment": Color("5a6a3a"), "trim": Color("7a6a4a")}),
		B.person(&"kalv", "CHAR_KALV", FACT, &"", {"headgear": H.HELMET, "beard": D.FULL, "hair": Color("3a2a1a"),
			"skin": Color("d8ae8a"), "garment": Color("6a2a2a"), "trim": Color("b0a080")}),
	]
	m.objectives = [
		B.objective(&"reach_border", true, "M_VIK1_OBJ_BORDER", [B.cond(&"tag_in_area", &"harald", 1.0, &">=", &"border")],
			[B.cond(&"tag_destroyed", &"harald")]),
		B.objective(&"find_farm", false, "M_VIK1_OBJ_FARM", [B.cond(&"tag_in_area", &"harald", 1.0, &">=", &"farm")]),
		B.objective(&"rognvald_lives", false, "M_VIK1_OBJ_ROGNVALD",
			[B.cond(&"objective_completed", &"reach_border"), B.cond(&"tag_alive", &"rognvald")],
			[B.cond(&"tag_destroyed", &"rognvald")]),
	]
	m.triggers = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"history_event", &"stiklestad")]),
		B.trigger(&"hunt_warning", [B.cond(&"time_elapsed", &"", 25.0)], [B.act(&"show_dialogue", &"hunt")]),
		B.trigger(&"hunt", [B.cond(&"time_elapsed", &"", 25.0)], [
			B.act(&"spawn_units", &"unit.scout", 2.0, 2, &"battlefield", &"pursuers", "", true),
			B.act(&"spawn_units", &"unit.militia", 3.0, 2, &"battlefield", &"pursuers", "", true)], 0.0, true, 60.0),
		B.trigger(&"hunt_attack", [B.cond(&"tag_alive", &"pursuers")], [
			B.act(&"attack", &"", 0.0, 1, &"", &"pursuers")], 1.0, true, 8.0),
		B.trigger(&"farm", [B.cond(&"objective_completed", &"find_farm")], [
			B.act(&"show_dialogue", &"farm"), B.act(&"history_event", &"poem"),
			B.act(&"spawn_units", &"unit.scout", 1.0, 1, &"farm", &"guide"),
			B.act(&"spawn_units", &"unit.militia", 2.0, 1, &"farm", &"farmhands")]),
	]
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_VIK1_D_INTRO_1"], ["rognvald", "M_VIK1_D_INTRO_2"], ["harald", "M_VIK1_D_INTRO_3"]]),
		B.dialogue(&"hunt", false, [["kalv", "M_VIK1_D_HUNT"]]),
		B.dialogue(&"farm", true, [["farmer", "M_VIK1_D_FARM_1"], ["harald", "M_VIK1_D_FARM_2"], ["farmer", "M_VIK1_D_FARM_3"]]),
	]
	m.history = [B.note(&"stiklestad", "NOTE_VIK1_STIKLESTAD", FACT), B.note(&"poem", "NOTE_VIK1_POEM", LEGEND),
		B.note(&"escape", "NOTE_VIK1_ESCAPE", CREATIVE)]
	m.codex_unlocks = [&"codex.viking.stiklestad", &"codex.viking.harald"]
	m.spawn_scale = [0.67, 1.0, 1.67]
	return m


static func _map() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(112, 64), "f", 1030)
	c.scatter(0, 0, 112, 64, "F", 0.55, "f")
	c.ellipse(Vector2(6, 32), Vector2(7, 8), ".")
	c.ellipse(Vector2(28, 54), Vector2(9, 5), "~")
	c.ellipse(Vector2(84, 5), Vector2(12, 4), "~")
	c.path(PackedVector2Array([Vector2(40, 36), Vector2(46, 28), Vector2(42, 18)]), "^", 3)
	c.path(PackedVector2Array([Vector2(88, 52), Vector2(92, 40), Vector2(88, 30)]), "^", 3)
	c.ellipse(Vector2(57, 10), Vector2(6, 4), ".")
	c.path(PackedVector2Array([Vector2(10, 32), Vector2(24, 28), Vector2(36, 20), Vector2(56, 11), Vector2(70, 14),
		Vector2(82, 20), Vector2(96, 26), Vector2(111, 28)]), "f", 3)
	c.path(PackedVector2Array([Vector2(10, 34), Vector2(30, 44), Vector2(58, 46), Vector2(76, 38), Vector2(96, 36),
		Vector2(111, 36)]), ",", 2)
	c.rect(104, 12, 8, 40, "f")
	c.scatter(104, 12, 8, 40, "F", 0.12, "f")
	c.object(54, 8, "r", Vector2i(1, 1))
	return c
