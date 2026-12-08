extends RefCounted
## Viking campaign (Harald Hardrada, c. 1015–1066). Chapter I: wounded after
## Stiklestad (1030), Harald crosses the forests to the Swedish border with
## Rögnvald Brusason, hidden for a time at a remote farm. Chapter II (F10): in
## Byzantine service in Sicily (c. 1040), Harald takes a walled town with the
## funeral ruse the sagas tell of him.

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
		B.chapter(&"chapter.viking.2", "CAMP_VIK_CH2", Vector2(0.72, 0.74), [mission_2()]),
		B.chapter(&"chapter.viking.3", "CAMP_VIK_CH3", Vector2(0.38, 0.16)),
		B.chapter(&"chapter.viking.4", "CAMP_VIK_CH4", Vector2(0.16, 0.56)),
	]
	return campaign


static func codex_entries() -> Array[CodexEntryDef]:
	return [B.codex(&"codex.viking.stiklestad", CIV, "CODEX_STIKLESTAD", FACT),
		B.codex(&"codex.viking.harald", CIV, "CODEX_HARALD", FACT),
		B.codex(&"codex.viking.miklagard", CIV, "CODEX_MIKLAGARD", FACT)]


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


# --- Chapter II: the funeral of Harald (Sicily, c. 1040) -----------------------------

static func mission_2() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.viking.2", "M_VIK2")
	m.map = B.map_def(&"map.viking.2", _map_2())
	m.players = [B.player(1, CIV, "M_VIK2_P1", &"none", 3, [150, 100, 0, 50]),
		B.player(2, &"civ.byzantine", "M_VIK2_P2", &"none", 3)]
	m.placements = [
		B.place(&"unit.ulfhednar", 1, Vector2i(14, 46), 1, &"harald"),
		B.place(&"unit.line_soldier", 1, Vector2i(16, 49), 1, &"halldor"),
		B.place(&"unit.line_soldier", 1, Vector2i(18, 44), 7),
		B.place(&"unit.archer", 1, Vector2i(12, 50), 5),
		B.place(&"unit.skald", 1, Vector2i(15, 52), 1, &"skald"),
		B.place(&"unit.militia", 1, Vector2i(22, 52), 4, &"procession"),
		B.place(&"building.town_center", 2, Vector2i(68, 16), 1, &"town"),
		B.place(&"building.barracks", 2, Vector2i(60, 10), 1, &"town"),
		B.place(&"building.house", 2, Vector2i(74, 10)), B.place(&"building.house", 2, Vector2i(76, 22)),
		B.place(&"building.house", 2, Vector2i(62, 24)),
		B.place(&"unit.spearman", 2, Vector2i(56, 26), 5, &"town_guard"),
		B.place(&"unit.archer", 2, Vector2i(66, 22), 4, &"town_guard"),
		B.place(&"unit.knight", 2, Vector2i(72, 28), 3, &"riders"),
	]
	m.areas = [B.area(&"camp", Rect2i(8, 40, 18, 16)), B.area(&"gate", Rect2i(52, 26, 8, 8)),
		B.area(&"town", Rect2i(56, 6, 26, 24))]
	m.start_area = &"camp"
	m.characters = [
		B.person(&"harald", "CHAR_HARALD", FACT, &"harald", {"headgear": H.HELMET, "beard": D.MOUSTACHE, "hair": Color("d8b060"),
			"skin": Color("d8a880"), "garment": Color("7a2a2a"), "trim": Color("e0c060")}),
		B.person(&"halldor", "CHAR_HALLDOR", FACT, &"halldor", {"headgear": H.HELMET, "beard": D.FULL, "hair": Color("5a3a20"),
			"skin": Color("d8ae8a"), "garment": Color("3a4a5a"), "trim": Color("a09070")}),
		B.person(&"maniakes", "CHAR_MANIAKES", FACT, &"", {"headgear": H.HELMET, "beard": D.LONG, "hair": Color("201410"),
			"skin": Color("c8986a"), "garment": Color("4e2266"), "trim": Color("e0b84a")}),
		B.person(&"captain", "CHAR_TOWN_CAPTAIN", CREATIVE, &"", {"headgear": H.HOOD, "beard": D.SHORT, "hair": Color("1a1410"),
			"skin": Color("b88a64"), "garment": Color("e0d8c0"), "trim": Color("3a6a4a")}),
	]
	m.objectives = [
		B.objective(&"take_town", true, "M_VIK2_OBJ_TOWN", [B.cond(&"tag_destroyed", &"town")], [B.cond(&"tag_destroyed", &"harald")]),
		B.objective(&"ruse", false, "M_VIK2_OBJ_RUSE", [B.cond(&"tag_in_area", &"procession", 1.0, &">=", &"gate")]),
		B.objective(&"skald_lives", false, "M_VIK2_OBJ_SKALD",
			[B.cond(&"objective_completed", &"take_town"), B.cond(&"tag_alive", &"skald")], [B.cond(&"tag_destroyed", &"skald")]),
	]
	m.triggers = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"history_event", &"varangians")]),
		B.trigger(&"ruse", [B.cond(&"objective_completed", &"ruse")], [
			B.act(&"show_dialogue", &"ruse"), B.act(&"history_event", &"funeral"),
			B.act(&"spawn_units", &"unit.veteran_guard", 6.0, 1, &"gate", &"coffin_guard"),
			B.act(&"focus_camera", &"", 0.0, 1, &"gate")]),
		B.trigger(&"sortie", [B.cond(&"time_elapsed", &"", 150.0)], [
			B.act(&"attack", &"", 0.0, 1, &"", &"riders"), B.act(&"show_dialogue", &"sortie")]),
		B.trigger(&"reinforcements", [B.cond(&"time_elapsed", &"", 240.0)], [
			B.act(&"spawn_units", &"unit.spearman", 4.0, 2, &"town", &"late_guard", "", true)]),
		B.trigger(&"walls", [B.cond(&"units_in_area", &"", 3.0, &">=", &"town")], [
			B.act(&"attack", &"", 0.0, 1, &"", &"town_guard"), B.act(&"attack", &"", 0.0, 1, &"", &"late_guard")]),
	]
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_VIK2_D_INTRO_1"], ["maniakes", "M_VIK2_D_INTRO_2"], ["harald", "M_VIK2_D_INTRO_3"],
			["halldor", "M_VIK2_D_INTRO_4"]]),
		B.dialogue(&"ruse", true, [["captain", "M_VIK2_D_RUSE_1"], ["harald", "M_VIK2_D_RUSE_2"]]),
		B.dialogue(&"sortie", false, [["captain", "M_VIK2_D_SORTIE"]]),
	]
	m.history = [B.note(&"varangians", "NOTE_VIK2_SERVICE", FACT), B.note(&"funeral", "NOTE_VIK2_FUNERAL", LEGEND),
		B.note(&"town", "NOTE_VIK2_TOWN", CREATIVE)]
	m.codex_unlocks = [&"codex.viking.miklagard"]
	return m


static func _map_2() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(96, 64), ".", 1040)
	c.scatter(0, 0, 96, 64, ",", 0.12)
	c.rect(0, 58, 96, 6, "~")
	c.rect(0, 55, 96, 3, ":")
	c.ellipse(Vector2(40, 14), Vector2(7, 5), "^")
	c.ellipse(Vector2(84, 46), Vector2(6, 5), "^")
	c.path(PackedVector2Array([Vector2(20, 48), Vector2(36, 40), Vector2(54, 30), Vector2(64, 20)]), ",", 2)
	c.scatter(26, 24, 18, 14, "T", 0.3)
	c.scatter(56, 36, 24, 16, "T", 0.25)
	c.scatter(0, 0, 24, 30, "T", 0.3)
	c.object(30, 50, "G", Vector2i(2, 2))
	c.object(86, 4, "S", Vector2i(2, 1))
	for y: int in range(4, 36):  # the town, its gate and the camp stay clear
		for x: int in range(50, 84):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
	for y: int in range(38, 55):
		for x: int in range(6, 28):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
	return c
