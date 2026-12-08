extends RefCounted
## Chinese campaign (Yue Fei, 1103–1142). Chapter I: as the Jin take Kaifeng
## (1127), Yue Fei's company covers the people fleeing south across the river
## (the evacuation is the game's invention, see the notes). Chapter II (F10):
## the Jin withdraw north in 1130; from Niutoushan, Yue Fei harries their rear
## and retakes Jiankang.

const B = preload("res://tools/campaigns/campaign_builder.gd")
const FACT: HistoryNoteDef.Status = HistoryNoteDef.Status.FACT
const LEGEND: HistoryNoteDef.Status = HistoryNoteDef.Status.LEGEND
const CREATIVE: HistoryNoteDef.Status = HistoryNoteDef.Status.CREATIVE
const CIV: StringName = &"civ.chinese"
const H = CharacterDef.Headgear
const D = CharacterDef.Beard


static func build() -> CampaignDef:
	var campaign: CampaignDef = B.campaign(&"campaign.chinese", CIV, 4, "CAMP_CHN", 1127, 0.78)
	campaign.map_labels = ["CAMP_CHN_MAP_KAIFENG", "CAMP_CHN_MAP_LINAN", "CAMP_CHN_MAP_YANGTZE", "CAMP_CHN_MAP_JIN"]
	campaign.map_label_positions = [Vector2(0.44, 0.34), Vector2(0.70, 0.74), Vector2(0.40, 0.62), Vector2(0.50, 0.10)]
	campaign.chapters = [
		B.chapter(&"chapter.chinese.1", "CAMP_CHN_CH1", Vector2(0.46, 0.40), [mission()]),
		B.chapter(&"chapter.chinese.2", "CAMP_CHN_CH2", Vector2(0.62, 0.66), [mission_2()]),
		B.chapter(&"chapter.chinese.3", "CAMP_CHN_CH3", Vector2(0.36, 0.28)),
		B.chapter(&"chapter.chinese.4", "CAMP_CHN_CH4", Vector2(0.72, 0.80)),
	]
	return campaign


static func codex_entries() -> Array[CodexEntryDef]:
	return [B.codex(&"codex.chinese.jingkang", CIV, "CODEX_JINGKANG", FACT),
		B.codex(&"codex.chinese.yue_fei", CIV, "CODEX_YUEFEI", FACT),
		B.codex(&"codex.chinese.huangtiandang", CIV, "CODEX_HUANGTIANDANG", FACT)]


static func mission() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.chinese.1", "M_CHN1")
	m.map = B.map_def(&"map.chinese.1", _map())
	m.players = [B.player(1, CIV, "M_CHN1_P1", &"none", 3, [150, 100, 0, 50]),
		B.player(2, &"civ.mongol", "M_CHN1_P2", &"none", 3)]
	m.placements = [
		B.place(&"building.town_center", 1, Vector2i(32, 10), 1, &"kaifeng"),
		B.place(&"building.house", 1, Vector2i(27, 9)), B.place(&"building.house", 1, Vector2i(38, 9)),
		B.place(&"building.house", 1, Vector2i(27, 14)), B.place(&"building.barracks", 1, Vector2i(38, 14)),
		B.place(&"unit.villager", 1, Vector2i(33, 18), 4, &"refugees"),
		B.place(&"unit.knight", 1, Vector2i(35, 21), 1, &"yuefei"),
		B.place(&"unit.crossbowman", 1, Vector2i(30, 22), 7),
		B.place(&"unit.ji_halberdier", 1, Vector2i(37, 23), 5),
		B.place(&"building.siege_workshop", 2, Vector2i(60, 8), 1, &"jin_siege"),
		B.place(&"building.barracks", 2, Vector2i(64, 14)),
		B.place(&"unit.militia", 2, Vector2i(58, 13), 3, &"siege_guard"),
		B.place(&"unit.archer", 2, Vector2i(62, 18), 2, &"siege_guard"),
	]
	m.areas = [B.area(&"city", Rect2i(24, 6, 20, 20)), B.area(&"road", Rect2i(26, 30, 8, 8)),
		B.area(&"west_gate", Rect2i(0, 18, 4, 8)), B.area(&"north_gate", Rect2i(30, 0, 10, 3)),
		B.area(&"east_field", Rect2i(66, 34, 6, 8)), B.area(&"siege_camp", Rect2i(56, 6, 14, 16)),
		B.area(&"bridge", Rect2i(33, 50, 6, 4)), B.area(&"ferry", Rect2i(28, 60, 16, 10))]
	m.start_area = &"city"
	m.characters = [
		B.person(&"yuefei", "CHAR_YUEFEI", FACT, &"yuefei", {"headgear": H.WAR_CAP, "beard": D.SHORT,
			"hair": Color("161210"), "skin": Color("d8b08a"), "garment": Color("8a2a24"), "trim": Color("d0a848")}),
		B.person(&"zongze", "CHAR_ZONGZE", FACT, &"", {"headgear": H.SCHOLAR_CAP, "beard": D.LONG, "aged": true,
			"hair": Color("3a3028"), "skin": Color("d8b08a"), "garment": Color("2a4a3a"), "trim": Color("b8a070")}),
		B.person(&"jin_captain", "CHAR_JIN_CAPTAIN", CREATIVE, &"", {"headgear": H.FUR_HAT, "beard": D.MOUSTACHE,
			"hair": Color("201810"), "skin": Color("c8986a"), "garment": Color("4a4a5a"), "trim": Color("9a8a6a")}),
	]
	m.objectives = [
		B.objective(&"evacuate", true, "M_CHN1_OBJ_EVACUATE", [B.cond(&"trigger_fired", &"group4"),
			B.cond(&"tag_in_area", &"refugees", 14.0, &">=", &"ferry")], [B.cond(&"timer_expired", &"ferry")]),
		B.objective(&"yuefei_lives", true, "M_CHN1_OBJ_YUEFEI",
			[B.cond(&"objective_completed", &"evacuate"), B.cond(&"tag_alive", &"yuefei")], [B.cond(&"tag_destroyed", &"yuefei")]),
		B.objective(&"siege", false, "M_CHN1_OBJ_SIEGE", [B.cond(&"tag_destroyed", &"jin_siege")]),
		B.objective(&"all_safe", false, "M_CHN1_OBJ_ALL", [B.cond(&"objective_completed", &"evacuate"),
			B.cond(&"tag_alive", &"refugees", 16.0)]),
	]
	m.triggers = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"start_timer", &"ferry", 420.0, 1, &"", &"", "M_CHN1_TIMER"), B.act(&"history_event", &"jingkang")]),
		B.trigger(&"wave1", [B.cond(&"time_elapsed", &"", 45.0)], [
			B.act(&"spawn_units", &"unit.steppe_rider", 3.0, 2, &"north_gate", &"wave1", "", true),
			B.act(&"spawn_units", &"unit.light_cavalry", 2.0, 2, &"north_gate", &"wave1", "", true),
			B.act(&"show_dialogue", &"wave1")]),
		B.trigger(&"wave2", [B.cond(&"time_elapsed", &"", 110.0)], [
			B.act(&"spawn_units", &"unit.ram", 2.0, 2, &"siege_camp", &"wave2"),
			B.act(&"spawn_units", &"unit.militia", 4.0, 2, &"siege_camp", &"wave2", "", true)]),
		B.trigger(&"wave3", [B.cond(&"time_elapsed", &"", 170.0)], [
			B.act(&"spawn_units", &"unit.light_cavalry", 4.0, 2, &"east_field", &"wave3", "", true),
			B.act(&"show_dialogue", &"wave3")]),
		B.trigger(&"wave4", [B.cond(&"time_elapsed", &"", 230.0)], [
			B.act(&"spawn_units", &"unit.steppe_rider", 4.0, 2, &"north_gate", &"wave4", "", true),
			B.act(&"spawn_units", &"unit.militia", 3.0, 2, &"north_gate", &"wave4", "", true)]),
		B.trigger(&"crossing", [B.cond(&"tag_in_area", &"refugees", 1.0, &">=", &"ferry")], [
			B.act(&"show_dialogue", &"crossing"), B.act(&"history_event", &"tattoo")]),
	]
	for group: int in [2, 3, 4]:  # people fleeing the fallen capital reach the north gate
		m.triggers.append(B.trigger(StringName("group%d" % group), [B.cond(&"time_elapsed", &"", 30.0 + (group - 2) * 70.0)], [
			B.act(&"spawn_units", &"unit.villager", 4.0, 1, &"west_gate", &"refugees"), B.act(&"show_dialogue", &"refugees")]))
	for wave: StringName in [&"wave1", &"wave2", &"wave3", &"wave4"]:  # the spawned units exist from the next tick
		m.triggers.append(B.trigger(StringName("%s_attack" % wave), [B.cond(&"trigger_fired", wave)],
			[B.act(&"attack", &"", 0.0, 1, &"", wave)], 1.0))
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_CHN1_D_INTRO_1"], ["zongze", "M_CHN1_D_INTRO_2"], ["yuefei", "M_CHN1_D_INTRO_3"]]),
		B.dialogue(&"wave1", false, [["jin_captain", "M_CHN1_D_WAVE1"]]),
		B.dialogue(&"wave3", false, [["yuefei", "M_CHN1_D_WAVE3"]]),
		B.dialogue(&"refugees", false, [["zongze", "M_CHN1_D_REFUGEES"]]),
		B.dialogue(&"crossing", false, [["zongze", "M_CHN1_D_CROSSING_1"], ["yuefei", "M_CHN1_D_CROSSING_2"]]),
	]
	m.history = [B.note(&"jingkang", "NOTE_CHN1_JINGKANG", FACT), B.note(&"tattoo", "NOTE_CHN1_TATTOO", LEGEND),
		B.note(&"evacuation", "NOTE_CHN1_EVACUATION", CREATIVE)]
	m.codex_unlocks = [&"codex.chinese.jingkang", &"codex.chinese.yue_fei"]
	return m


static func _map() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(72, 72), ".", 1127)
	c.scatter(0, 0, 72, 72, ",", 0.08)
	c.path(PackedVector2Array([Vector2(0, 55), Vector2(20, 53), Vector2(40, 56), Vector2(60, 54), Vector2(71, 56)]), "~", 4)
	c.rect(33, 50, 6, 10, ",")
	c.path(PackedVector2Array([Vector2(35, 24), Vector2(36, 40), Vector2(36, 50)]), ",", 3)
	c.path(PackedVector2Array([Vector2(35, 0), Vector2(35, 8)]), ",", 3)
	c.ellipse(Vector2(12, 42), Vector2(5, 6), "^")
	c.path(PackedVector2Array([Vector2(0, 22), Vector2(24, 24), Vector2(34, 34), Vector2(36, 50)]), ",", 2)
	c.ellipse(Vector2(56, 38), Vector2(5, 4), "^")
	c.scatter(0, 30, 24, 20, "T", 0.2)
	c.scatter(44, 22, 28, 12, "T", 0.18)
	c.scatter(0, 60, 26, 12, "T", 0.35)
	c.scatter(48, 60, 24, 12, "T", 0.35)
	c.object(20, 16, "G", Vector2i(2, 2))
	c.object(46, 28, "S", Vector2i(2, 1))
	c.rect(24, 6, 20, 20, ".")
	c.rect(28, 60, 16, 10, ":")
	return c


# --- Chapter II: Niutoushan and Jiankang (1130) -------------------------------------

static func mission_2() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.chinese.2", "M_CHN2")
	m.map = B.map_def(&"map.chinese.2", _map_2())
	m.players = [B.player(1, CIV, "M_CHN2_P1", &"none", 3, [150, 150, 0, 100]),
		B.player(2, &"civ.mongol", "M_CHN2_P2", &"none", 3)]
	m.placements = [
		B.place(&"unit.knight", 1, Vector2i(16, 54), 1, &"yuefei"),
		B.place(&"unit.crossbowman", 1, Vector2i(18, 50), 8),
		B.place(&"unit.ji_halberdier", 1, Vector2i(20, 55), 6),
		B.place(&"unit.thunderclap_bomb", 1, Vector2i(12, 56), 2, &"bombs"),
		B.place(&"unit.militia", 1, Vector2i(22, 46), 4, &"black_clad"),
		B.place(&"building.barracks", 2, Vector2i(52, 14), 1, &"jin_camp"),
		B.place(&"building.siege_workshop", 2, Vector2i(60, 20), 1, &"jin_camp"),
		B.place(&"building.house", 2, Vector2i(58, 12)), B.place(&"building.house", 2, Vector2i(64, 14)),
		B.place(&"unit.militia", 2, Vector2i(54, 22), 5, &"camp_guard"),
		B.place(&"unit.archer", 2, Vector2i(56, 18), 4, &"camp_guard"),
		B.place(&"unit.knight", 2, Vector2i(62, 26), 1, &"wuzhu"),
	]
	m.areas = [B.area(&"niutoushan", Rect2i(8, 44, 18, 16)), B.area(&"camp", Rect2i(48, 8, 22, 22)),
		B.area(&"camp_road", Rect2i(43, 11, 4, 6)), B.area(&"west_road", Rect2i(22, 6, 6, 6)),
		B.area(&"ferry", Rect2i(4, 1, 10, 4)), B.area(&"east_hills", Rect2i(72, 36, 6, 6))]
	m.start_area = &"niutoushan"
	m.characters = [
		B.person(&"yuefei", "CHAR_YUEFEI", FACT, &"yuefei", {"headgear": H.WAR_CAP, "beard": D.SHORT,
			"hair": Color("161210"), "skin": Color("d8b08a"), "garment": Color("8a2a24"), "trim": Color("d0a848")}),
		B.person(&"han_shizhong", "CHAR_HAN_SHIZHONG", FACT, &"", {"headgear": H.HELMET, "beard": D.FULL, "aged": true,
			"hair": Color("2a2018"), "skin": Color("d0a880"), "garment": Color("2a3a6a"), "trim": Color("c8a050")}),
		B.person(&"wuzhu", "CHAR_WUZHU", FACT, &"wuzhu", {"headgear": H.FUR_HAT, "beard": D.MOUSTACHE, "hair": Color("201810"),
			"skin": Color("c8986a"), "garment": Color("4a4a5a"), "trim": Color("c0a060")}),
	]
	m.objectives = [
		B.objective(&"retake_jiankang", true, "M_CHN2_OBJ_JIANKANG", [B.cond(&"tag_destroyed", &"jin_camp")]),
		B.objective(&"yuefei_lives", true, "M_CHN2_OBJ_YUEFEI",
			[B.cond(&"objective_completed", &"retake_jiankang"), B.cond(&"tag_alive", &"yuefei")], [B.cond(&"tag_destroyed", &"yuefei")]),
		B.objective(&"night_raid", false, "M_CHN2_OBJ_RAID", [B.cond(&"tag_in_area", &"black_clad", 1.0, &">=", &"camp")]),
		B.objective(&"column", false, "M_CHN2_OBJ_COLUMN", [B.cond(&"tag_destroyed", &"column")],
			[B.cond(&"tag_in_area", &"column", 1.0, &">=", &"ferry")], false),
	]
	m.triggers = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"history_event", &"jiankang")]),
		B.trigger(&"raid", [B.cond(&"objective_completed", &"night_raid")], [B.act(&"show_dialogue", &"raid"),
			B.act(&"history_event", &"black_clothes"), B.act(&"move_units", &"", 0.0, 2, &"east_hills", &"camp_guard"),
			B.act(&"disable_trigger", &"camp_alert")]),
		B.trigger(&"column", [B.cond(&"time_elapsed", &"", 90.0)], [
			B.act(&"spawn_units", &"unit.militia", 6.0, 2, &"camp_road", &"column", "", true),
			B.act(&"reveal_objective", &"column"), B.act(&"show_dialogue", &"column"),
			B.act(&"focus_camera", &"", 0.0, 1, &"west_road")]),
		B.trigger(&"column_march", [B.cond(&"trigger_fired", &"column")], [
			B.act(&"move_units", &"", 0.0, 2, &"ferry", &"column")], 1.0),
		B.trigger(&"camp_alert", [B.cond(&"units_in_area", &"", 4.0, &">=", &"camp")], [
			B.act(&"attack", &"", 0.0, 1, &"", &"camp_guard"), B.act(&"attack", &"", 0.0, 1, &"", &"wuzhu")], 2.0),
	]
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_CHN2_D_INTRO_1"], ["han_shizhong", "M_CHN2_D_INTRO_2"], ["yuefei", "M_CHN2_D_INTRO_3"]]),
		B.dialogue(&"raid", false, [["wuzhu", "M_CHN2_D_RAID_1"], ["yuefei", "M_CHN2_D_RAID_2"]]),
		B.dialogue(&"column", false, [["yuefei", "M_CHN2_D_COLUMN"]]),
	]
	m.history = [B.note(&"jiankang", "NOTE_CHN2_JIANKANG", FACT), B.note(&"black_clothes", "NOTE_CHN2_BLACK", LEGEND),
		B.note(&"bombs", "NOTE_CHN2_BOMBS", CREATIVE)]
	m.codex_unlocks = [&"codex.chinese.huangtiandang"]
	return m


static func _map_2() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(80, 64), ".", 1130)
	c.scatter(0, 0, 80, 64, ",", 0.08)
	c.rect(0, 0, 80, 1, "~")
	c.path(PackedVector2Array([Vector2(0, 3), Vector2(30, 2), Vector2(52, 3), Vector2(79, 2)]), "~", 3)
	c.rect(4, 1, 10, 4, ":")
	c.ellipse(Vector2(8, 46), Vector2(5, 6), "^")
	c.ellipse(Vector2(26, 60), Vector2(6, 3), "^")
	c.path(PackedVector2Array([Vector2(20, 50), Vector2(34, 40), Vector2(48, 32), Vector2(56, 24)]), ",", 2)
	c.path(PackedVector2Array([Vector2(46, 14), Vector2(30, 9), Vector2(9, 4)]), ",", 2)
	c.scatter(10, 20, 26, 20, "T", 0.3)
	c.scatter(60, 34, 20, 30, "T", 0.25)
	c.scatter(26, 44, 14, 14, "T", 0.2)
	c.object(30, 30, "G", Vector2i(2, 2))
	c.object(70, 6, "S", Vector2i(2, 1))
	c.rect(48, 8, 22, 22, ".")
	c.rect(10, 46, 16, 14, ".")
	return c
