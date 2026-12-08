extends RefCounted
## Byzantine campaign (Basil II, 976–1025). Chapter I: Nicaea holds against
## the rebels of Bardas Skleros until Bardas Phokas arrives (978–979; the
## defence is the game's invention, see the history notes). Chapter II (F10):
## Basil crosses the Bosporus by night with the Varangians sent by Vladimir of
## Kyiv and falls on the rebel camp at Chrysopolis before dawn (988).

const B = preload("res://tools/campaigns/campaign_builder.gd")
const FACT: HistoryNoteDef.Status = HistoryNoteDef.Status.FACT
const LEGEND: HistoryNoteDef.Status = HistoryNoteDef.Status.LEGEND
const CREATIVE: HistoryNoteDef.Status = HistoryNoteDef.Status.CREATIVE
const CIV: StringName = &"civ.byzantine"
const H = CharacterDef.Headgear
const D = CharacterDef.Beard


static func build() -> CampaignDef:
	var campaign: CampaignDef = B.campaign(&"campaign.byzantine", CIV, 1, "CAMP_BYZ", 976, 0.58)
	campaign.map_labels = ["CAMP_BYZ_MAP_CONSTANTINOPLE", "CAMP_BYZ_MAP_ANATOLIA", "CAMP_BYZ_MAP_BULGARIA"]
	campaign.map_label_positions = [Vector2(0.36, 0.40), Vector2(0.62, 0.66), Vector2(0.28, 0.16)]
	campaign.chapters = [
		B.chapter(&"chapter.byzantine.1", "CAMP_BYZ_CH1", Vector2(0.48, 0.58), [mission()]),
		B.chapter(&"chapter.byzantine.2", "CAMP_BYZ_CH2", Vector2(0.62, 0.30), [mission_2()]),
		B.chapter(&"chapter.byzantine.3", "CAMP_BYZ_CH3", Vector2(0.24, 0.26)),
		B.chapter(&"chapter.byzantine.4", "CAMP_BYZ_CH4", Vector2(0.16, 0.12)),
	]
	return campaign


static func codex_entries() -> Array[CodexEntryDef]:
	return [B.codex(&"codex.byzantine.basil_ii", CIV, "CODEX_BASIL", FACT),
		B.codex(&"codex.byzantine.skleros_revolt", CIV, "CODEX_SKLEROS", FACT),
		B.codex(&"codex.byzantine.varangian_guard", CIV, "CODEX_VARANGIANS", FACT)]


static func mission() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.byzantine.1", "M_BYZ1")
	m.map = B.map_def(&"map.byzantine.1", _map())
	m.players = [B.player(1, CIV, "M_BYZ1_P1", &"none", 2, [200, 200, 0, 100]),
		B.player(2, CIV, "M_BYZ1_P2", &"follow", 2, [200, 200, 50, 100])]
	m.placements = [
		B.place(&"building.town_center", 1, Vector2i(19, 27), 1, &"nicaea"),
		B.place(&"building.house", 1, Vector2i(16, 22)), B.place(&"building.house", 1, Vector2i(24, 22)),
		B.place(&"building.barracks", 1, Vector2i(24, 33)),
		B.place(&"unit.villager", 1, Vector2i(18, 33), 6),
		B.place(&"unit.skutatos", 1, Vector2i(25, 29), 4, &"garrison"),
		B.place(&"unit.archer", 1, Vector2i(23, 25), 4, &"garrison"),
		B.place(&"unit.knight", 1, Vector2i(21, 25), 1, &"manuel"),
		B.place(&"building.town_center", 2, Vector2i(51, 26)),
		B.place(&"building.barracks", 2, Vector2i(45, 20), 1, &"rebel_camp"),
		B.place(&"building.archery_range", 2, Vector2i(45, 35), 1, &"rebel_camp"),
		B.place(&"building.house", 2, Vector2i(56, 21)), B.place(&"building.house", 2, Vector2i(56, 35)),
		B.place(&"unit.villager", 2, Vector2i(52, 32), 5),
		B.place(&"unit.spearman", 2, Vector2i(47, 29), 4, &"camp_guard"),
		B.place(&"unit.knight", 2, Vector2i(53, 24), 1, &"skleros"),
	]
	m.areas = [B.area(&"nicaea", Rect2i(15, 21, 14, 16)), B.area(&"east_road", Rect2i(58, 27, 5, 5)),
		B.area(&"west_road", Rect2i(15, 1, 6, 5)), B.area(&"rebel_camp", Rect2i(43, 18, 18, 22))]
	m.start_area = &"nicaea"
	m.characters = [
		B.person(&"basil", "CHAR_BASIL", FACT, &"", {"headgear": H.CROWN, "beard": D.SHORT, "hair": Color("2e2018"),
			"garment": Color("4e2266"), "trim": Color("e0b84a")}),
		B.person(&"manuel", "CHAR_MANUEL", FACT, &"manuel", {"headgear": H.HELMET, "beard": D.FULL, "hair": Color("3a2414"),
			"garment": Color("7a2030"), "trim": Color("c8a050")}),
		B.person(&"skleros", "CHAR_SKLEROS", FACT, &"skleros", {"headgear": H.HELMET, "beard": D.LONG, "aged": true,
			"hair": Color("4a3020"), "garment": Color("2a4a6a"), "trim": Color("b0b0b8")}),
		B.person(&"phokas", "CHAR_PHOKAS", FACT, &"", {"headgear": H.HELMET, "beard": D.FULL, "hair": Color("201410"),
			"garment": Color("6a5a20"), "trim": Color("d8c070"), "skin": Color("b88a64")}),
	]
	m.objectives = [
		B.objective(&"hold_nicaea", true, "M_BYZ1_OBJ_HOLD", [B.cond(&"timer_expired", &"relief")],
			[B.cond(&"tag_destroyed", &"nicaea")]),
		B.objective(&"break_rebels", true, "M_BYZ1_OBJ_BREAK", [B.cond(&"tag_destroyed", &"rebel_camp")], [], false),
		B.objective(&"archery", false, "M_BYZ1_OBJ_ARCHERY", [B.cond(&"count", &"building.archery_range")]),
		B.objective(&"manuel_lives", false, "M_BYZ1_OBJ_MANUEL",
			[B.cond(&"objective_completed", &"break_rebels"), B.cond(&"tag_alive", &"manuel")],
			[B.cond(&"tag_destroyed", &"manuel")]),
	]
	m.triggers = _triggers()
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_BYZ1_D_INTRO_1"], ["basil", "M_BYZ1_D_INTRO_2"], ["manuel", "M_BYZ1_D_INTRO_3"]]),
		B.dialogue(&"wave1", false, [["manuel", "M_BYZ1_D_WAVE1"]]),
		B.dialogue(&"wave3", false, [["skleros", "M_BYZ1_D_WAVE3"]]),
		B.dialogue(&"relief", true, [["phokas", "M_BYZ1_D_RELIEF_1"], ["manuel", "M_BYZ1_D_RELIEF_2"]]),
	]
	m.history = [B.note(&"revolt", "NOTE_BYZ1_REVOLT", FACT), B.note(&"single_combat", "NOTE_BYZ1_COMBAT", LEGEND),
		B.note(&"nicaea", "NOTE_BYZ1_NICAEA", CREATIVE)]
	m.codex_unlocks = [&"codex.byzantine.basil_ii", &"codex.byzantine.skleros_revolt"]
	return m


static func _triggers() -> Array[TriggerDef]:
	var list: Array[TriggerDef] = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"start_timer", &"relief", 300.0, 1, &"", &"", "M_BYZ1_TIMER")]),
		B.trigger(&"wave1", [B.cond(&"time_elapsed", &"", 60.0)], [
			B.act(&"spawn_units", &"unit.militia", 4.0, 2, &"east_road", &"wave1", "", true),
			B.act(&"show_dialogue", &"wave1")]),
		B.trigger(&"wave2", [B.cond(&"time_elapsed", &"", 150.0)], [
			B.act(&"spawn_units", &"unit.spearman", 4.0, 2, &"east_road", &"wave2", "", true),
			B.act(&"spawn_units", &"unit.archer", 3.0, 2, &"east_road", &"wave2", "", true)]),
		B.trigger(&"wave3", [B.cond(&"time_elapsed", &"", 240.0)], [
			B.act(&"spawn_units", &"unit.militia", 4.0, 2, &"east_road", &"wave3", "", true),
			B.act(&"spawn_units", &"unit.knight", 2.0, 2, &"east_road", &"wave3", "", true),
			B.act(&"spawn_units", &"unit.ram", 1.0, 2, &"east_road", &"wave3"),
			B.act(&"show_dialogue", &"wave3")]),
		B.trigger(&"relief", [B.cond(&"timer_expired", &"relief")], [
			B.act(&"complete_objective", &"hold_nicaea"), B.act(&"stop_timer", &"relief"),
			B.act(&"spawn_units", &"unit.knight", 6.0, 1, &"west_road", &"phokas"),
			B.act(&"spawn_units", &"unit.skutatos", 6.0, 1, &"west_road", &"phokas"),
			B.act(&"reveal_objective", &"break_rebels"), B.act(&"show_dialogue", &"relief"),
			B.act(&"focus_camera", &"", 0.0, 1, &"west_road"), B.act(&"history_event", &"single_combat")]),
	]
	for wave: StringName in [&"wave1", &"wave2", &"wave3"]:  # the spawned units exist from the next tick
		list.append(B.trigger(StringName("%s_attack" % wave), [B.cond(&"trigger_fired", wave)],
			[B.act(&"attack", &"", 0.0, 1, &"", wave)], 1.0))
	return list


static func _map() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(64, 64), ".", 976)
	c.ellipse(Vector2(4, 31), Vector2(11, 20), ":")
	c.ellipse(Vector2(3, 31), Vector2(10, 19), "~")
	c.path(PackedVector2Array([Vector2(23, 30), Vector2(40, 30), Vector2(63, 29)]), ",", 2)
	c.path(PackedVector2Array([Vector2(20, 27), Vector2(18, 12), Vector2(17, 0)]), ",", 2)
	c.ellipse(Vector2(35, 9), Vector2(4, 5), "^")
	c.ellipse(Vector2(36, 52), Vector2(3, 4), "^")
	c.scatter(12, 43, 30, 21, "T", 0.33)
	c.scatter(42, 0, 22, 15, "T", 0.4)
	c.scatter(0, 0, 14, 8, "T", 0.3)
	c.scatter(30, 40, 34, 24, "T", 0.12)
	c.object(27, 39, "G", Vector2i(2, 2))
	c.object(29, 20, "S", Vector2i(2, 1))
	c.object(55, 41, "G", Vector2i(2, 2))
	c.object(58, 17, "S", Vector2i(2, 1))
	c.object(40, 24, "B", Vector2i(2, 2), ",")
	for y: int in range(18, 41):  # keep the towns, the camp and the roads clear
		for x: int in range(14, 30):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
		for x: int in range(42, 62):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
	return c


# --- Chapter II: Chrysopolis (988) ---------------------------------------------------

static func mission_2() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.byzantine.2", "M_BYZ2")
	m.map = B.map_def(&"map.byzantine.2", _map_2())
	m.players = [B.player(1, CIV, "M_BYZ2_P1", &"none", 3, [100, 100, 0, 50]),
		B.player(2, CIV, "M_BYZ2_P2", &"none", 3)]
	m.placements = [
		B.place(&"unit.knight", 1, Vector2i(18, 42), 1, &"basil"),
		B.place(&"unit.veteran_guard", 1, Vector2i(20, 45), 8, &"varangians"),
		B.place(&"unit.toxotes", 1, Vector2i(16, 47), 4),
		B.place(&"unit.skutatos", 1, Vector2i(21, 40), 4),
		B.place(&"building.barracks", 2, Vector2i(54, 17), 1, &"rebel_camp"),
		B.place(&"building.archery_range", 2, Vector2i(62, 24), 1, &"rebel_camp"),
		B.place(&"building.house", 2, Vector2i(59, 13)), B.place(&"building.house", 2, Vector2i(66, 16)),
		B.place(&"building.house", 2, Vector2i(52, 26)),
		B.place(&"unit.spearman", 2, Vector2i(53, 22), 4, &"camp_guard"),
		B.place(&"unit.archer", 2, Vector2i(60, 20), 3, &"camp_guard"),
		B.place(&"unit.knight", 2, Vector2i(58, 21), 1, &"delphinas"),
		B.place(&"unit.militia", 2, Vector2i(33, 40), 3, &"pickets"),
	]
	m.areas = [B.area(&"landing", Rect2i(13, 36, 12, 14)), B.area(&"camp", Rect2i(48, 10, 24, 22)),
		B.area(&"north_road", Rect2i(70, 1, 6, 5))]
	m.start_area = &"landing"
	m.characters = [
		B.person(&"basil", "CHAR_BASIL", FACT, &"basil", {"headgear": H.CROWN, "beard": D.FULL, "hair": Color("2e2018"),
			"garment": Color("4e2266"), "trim": Color("e0b84a")}),
		B.person(&"varangian", "CHAR_VARANGIAN_CHIEF", CREATIVE, &"", {"headgear": H.HELMET, "beard": D.LONG,
			"hair": Color("c8a060"), "skin": Color("e0b896"), "garment": Color("7a2a2a"), "trim": Color("b0a080")}),
		B.person(&"delphinas", "CHAR_DELPHINAS", FACT, &"delphinas", {"headgear": H.HELMET, "beard": D.SHORT,
			"hair": Color("3a2414"), "garment": Color("2a4a6a"), "trim": Color("c8b070")}),
	]
	m.objectives = [
		B.objective(&"strike_camp", true, "M_BYZ2_OBJ_CAMP", [B.cond(&"tag_destroyed", &"rebel_camp")],
			[B.cond(&"timer_expired", &"dawn")]),
		B.objective(&"basil_lives", true, "M_BYZ2_OBJ_BASIL",
			[B.cond(&"objective_completed", &"strike_camp"), B.cond(&"tag_alive", &"basil")], [B.cond(&"tag_destroyed", &"basil")]),
		B.objective(&"pickets", false, "M_BYZ2_OBJ_PICKETS", [B.cond(&"tag_destroyed", &"pickets")]),
		B.objective(&"delphinas", false, "M_BYZ2_OBJ_DELPHINAS", [B.cond(&"tag_destroyed", &"delphinas")]),
	]
	m.triggers = _triggers_2()
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_BYZ2_D_INTRO_1"], ["basil", "M_BYZ2_D_INTRO_2"], ["varangian", "M_BYZ2_D_INTRO_3"]]),
		B.dialogue(&"boats", false, [["varangian", "M_BYZ2_D_BOATS"]]),
		B.dialogue(&"alarm", false, [["delphinas", "M_BYZ2_D_ALARM"]]),
		B.dialogue(&"delphinas", false, [["basil", "M_BYZ2_D_DELPHINAS"]]),
	]
	m.history = [B.note(&"varangians", "NOTE_BYZ2_VARANGIANS", FACT), B.note(&"abydos", "NOTE_BYZ2_ABYDOS", LEGEND),
		B.note(&"night", "NOTE_BYZ2_NIGHT", CREATIVE)]
	m.codex_unlocks = [&"codex.byzantine.varangian_guard"]
	return m


static func _triggers_2() -> Array[TriggerDef]:
	return [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"start_timer", &"dawn", 480.0, 1, &"", &"", "M_BYZ2_TIMER"), B.act(&"history_event", &"varangians")]),
		B.trigger(&"boats", [B.cond(&"time_elapsed", &"", 45.0)], [
			B.act(&"spawn_units", &"unit.veteran_guard", 6.0, 1, &"landing", &"varangians"), B.act(&"show_dialogue", &"boats")]),
		B.trigger(&"alarm", [B.cond(&"time_elapsed", &"", 120.0), B.cond(&"tag_alive", &"pickets")], [
			B.act(&"spawn_units", &"unit.knight", 3.0, 2, &"north_road", &"alarm", "", true), B.act(&"show_dialogue", &"alarm")]),
		B.trigger(&"alarm_attack", [B.cond(&"trigger_fired", &"alarm")], [B.act(&"attack", &"", 0.0, 1, &"", &"alarm")], 1.0),
		B.trigger(&"camp_roused", [B.cond(&"units_in_area", &"", 3.0, &">=", &"camp")], [
			B.act(&"attack", &"", 0.0, 1, &"", &"camp_guard"), B.act(&"attack", &"", 0.0, 1, &"", &"delphinas")]),
		B.trigger(&"delphinas_falls", [B.cond(&"objective_completed", &"delphinas")], [
			B.act(&"show_dialogue", &"delphinas"), B.act(&"history_event", &"abydos")]),
	]


static func _map_2() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(80, 64), ".", 988)
	c.rect(0, 0, 11, 64, "~")
	c.rect(11, 0, 3, 64, ":")
	c.path(PackedVector2Array([Vector2(18, 44), Vector2(40, 36), Vector2(58, 22), Vector2(72, 3)]), ",", 2)
	c.ellipse(Vector2(34, 10), Vector2(5, 4), "^")
	c.ellipse(Vector2(42, 55), Vector2(4, 3), "^")
	c.scatter(24, 14, 22, 20, "T", 0.25)
	c.scatter(56, 40, 24, 24, "T", 0.3)
	c.scatter(14, 54, 20, 10, "T", 0.3)
	c.object(70, 50, "G", Vector2i(2, 2))
	c.object(30, 52, "S", Vector2i(2, 1))
	for y: int in range(34, 52):  # the beach and the camp stay clear
		for x: int in range(14, 27):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
	for y: int in range(8, 34):
		for x: int in range(46, 74):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
	return c
