extends RefCounted
## Mongol campaign (Subutai, c. 1175–1248). Chapter I: sent by Chinggis Khan
## after the sons of the Merkit chief Toqto'a (from 1205), Subutai's riders
## strike their camps before they escape beyond the river. Chapter II (F10):
## the first war against the Jin (1211): Jebe and Subutai draw the garrison of
## the Juyong pass out with a feigned retreat and take the fort.

const B = preload("res://tools/campaigns/campaign_builder.gd")
const FACT: HistoryNoteDef.Status = HistoryNoteDef.Status.FACT
const LEGEND: HistoryNoteDef.Status = HistoryNoteDef.Status.LEGEND
const CREATIVE: HistoryNoteDef.Status = HistoryNoteDef.Status.CREATIVE
const CIV: StringName = &"civ.mongol"
const H = CharacterDef.Headgear
const D = CharacterDef.Beard


static func build() -> CampaignDef:
	var campaign: CampaignDef = B.campaign(&"campaign.mongol", CIV, 3, "CAMP_MON", 1205, 0.82)
	campaign.map_labels = ["CAMP_MON_MAP_STEPPE", "CAMP_MON_MAP_JIN", "CAMP_MON_MAP_KALKA", "CAMP_MON_MAP_HUNGARY"]
	campaign.map_label_positions = [Vector2(0.62, 0.26), Vector2(0.80, 0.52), Vector2(0.34, 0.40), Vector2(0.08, 0.30)]
	campaign.chapters = [
		B.chapter(&"chapter.mongol.1", "CAMP_MON_CH1", Vector2(0.66, 0.34), [mission()]),
		B.chapter(&"chapter.mongol.2", "CAMP_MON_CH2", Vector2(0.84, 0.60), [mission_2()]),
		B.chapter(&"chapter.mongol.3", "CAMP_MON_CH3", Vector2(0.38, 0.48)),
		B.chapter(&"chapter.mongol.4", "CAMP_MON_CH4", Vector2(0.12, 0.38)),
	]
	return campaign


static func codex_entries() -> Array[CodexEntryDef]:
	return [B.codex(&"codex.mongol.subutai", CIV, "CODEX_SUBUTAI", FACT),
		B.codex(&"codex.mongol.merkit", CIV, "CODEX_MERKIT", FACT),
		B.codex(&"codex.mongol.jin_war", CIV, "CODEX_JIN_WAR", FACT)]


static func mission() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.mongol.1", "M_MON1")
	m.map = B.map_def(&"map.mongol.1", _map())
	m.players = [B.player(1, CIV, "M_MON1_P1", &"none", 2, [200, 150, 0, 100]),
		B.player(2, CIV, "M_MON1_P2", &"none", 2)]
	m.placements = [
		B.place(&"building.ordu", 1, Vector2i(8, 38)),
		B.place(&"unit.villager", 1, Vector2i(12, 42), 3),
		B.place(&"unit.steppe_rider", 1, Vector2i(14, 36), 8),
		B.place(&"unit.knight", 1, Vector2i(15, 40), 4),
		B.place(&"unit.scout", 1, Vector2i(14, 44), 2),
		B.place(&"unit.light_cavalry", 1, Vector2i(12, 34), 1, &"subutai"),
		B.place(&"building.house", 2, Vector2i(38, 18), 1, &"camp_a"), B.place(&"building.house", 2, Vector2i(42, 21), 1, &"camp_a"),
		B.place(&"unit.archer", 2, Vector2i(40, 24), 3, &"guard_a"),
		B.place(&"building.house", 2, Vector2i(58, 46), 1, &"camp_b"), B.place(&"building.house", 2, Vector2i(62, 48), 1, &"camp_b"),
		B.place(&"building.house", 2, Vector2i(60, 42), 1, &"camp_b"),
		B.place(&"unit.militia", 2, Vector2i(56, 44), 3, &"guard_b"), B.place(&"unit.archer", 2, Vector2i(64, 45), 2, &"guard_b"),
		B.place(&"building.house", 2, Vector2i(80, 22), 1, &"camp_c"), B.place(&"building.house", 2, Vector2i(84, 26), 1, &"camp_c"),
		B.place(&"building.house", 2, Vector2i(80, 28), 1, &"camp_c"),
		B.place(&"unit.light_cavalry", 2, Vector2i(78, 25), 3, &"guard_c"), B.place(&"unit.archer", 2, Vector2i(82, 31), 2, &"guard_c"),
		B.place(&"unit.knight", 2, Vector2i(83, 24), 1, &"qudu"),
		B.place(&"unit.spearman", 2, Vector2i(52, 11), 3, &"pen_guard"),
	]
	m.areas = [B.area(&"ordu", Rect2i(4, 32, 14, 14)), B.area(&"pen", Rect2i(48, 6, 9, 8)),
		B.area(&"ford", Rect2i(84, 38, 6, 6)), B.area(&"camp_c", Rect2i(76, 20, 12, 12))]
	m.start_area = &"ordu"
	m.characters = [
		B.person(&"subutai", "CHAR_SUBUTAI", FACT, &"subutai", {"headgear": H.WAR_CAP, "beard": D.MOUSTACHE,
			"hair": Color("1a1410"), "skin": Color("c89a6a"), "garment": Color("3a5a7a"), "trim": Color("c8a050")}),
		B.person(&"chinggis", "CHAR_CHINGGIS", FACT, &"", {"headgear": H.FUR_HAT, "beard": D.LONG, "aged": true,
			"hair": Color("4a3020"), "skin": Color("c89a6a"), "garment": Color("6a4a8a"), "trim": Color("e0c060")}),
		B.person(&"qudu", "CHAR_QUDU", FACT, &"qudu", {"headgear": H.FUR_HAT, "beard": D.SHORT, "hair": Color("201810"),
			"skin": Color("c0905e"), "garment": Color("6a3a2a"), "trim": Color("a08050")}),
	]
	m.objectives = [
		B.objective(&"destroy_camps", true, "M_MON1_OBJ_CAMPS", [B.cond(&"tag_destroyed", &"camp_a"),
			B.cond(&"tag_destroyed", &"camp_b"), B.cond(&"tag_destroyed", &"camp_c")]),
		B.objective(&"swift", false, "M_MON1_OBJ_SWIFT", [B.cond(&"objective_completed", &"destroy_camps")],
			[B.cond(&"timer_expired", &"pursuit")]),
		B.objective(&"free_herders", false, "M_MON1_OBJ_HERDERS", [B.cond(&"tag_destroyed", &"pen_guard")]),
	]
	m.triggers = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"start_timer", &"pursuit", 480.0, 1, &"", &"", "M_MON1_TIMER"), B.act(&"history_event", &"iron_carts")]),
		B.trigger(&"raid", [B.cond(&"time_elapsed", &"", 120.0)], [
			B.act(&"spawn_units", &"unit.steppe_rider", 4.0, 2, &"ford", &"raid", "", true), B.act(&"show_dialogue", &"raid")]),
		B.trigger(&"raid_attack", [B.cond(&"trigger_fired", &"raid")], [B.act(&"attack", &"", 0.0, 1, &"", &"raid")], 1.0),
		B.trigger(&"herders", [B.cond(&"objective_completed", &"free_herders")], [
			B.act(&"spawn_units", &"unit.villager", 4.0, 1, &"pen", &"herders"), B.act(&"show_dialogue", &"herders"),
			B.act(&"give_resources", &"food", 200.0)]),
		B.trigger(&"camp_c_warned", [B.cond(&"tag_destroyed", &"camp_a")], [B.act(&"show_dialogue", &"qudu")]),
		B.trigger(&"swift_lost", [B.cond(&"objective_failed", &"swift")], [B.act(&"history_event", &"falcon")]),
	]
	m.dialogues = [
		B.dialogue(&"intro", true, [["chinggis", "M_MON1_D_INTRO_1"], ["chinggis", "M_MON1_D_INTRO_2"], ["subutai", "M_MON1_D_INTRO_3"]]),
		B.dialogue(&"raid", false, [["qudu", "M_MON1_D_RAID"]]),
		B.dialogue(&"qudu", false, [["qudu", "M_MON1_D_QUDU"], ["subutai", "M_MON1_D_SUBUTAI"]]),
		B.dialogue(&"herders", false, [["subutai", "M_MON1_D_HERDERS"]]),
	]
	m.history = [B.note(&"iron_carts", "NOTE_MON1_CARTS", FACT), B.note(&"falcon", "NOTE_MON1_FALCON", LEGEND),
		B.note(&"pursuit", "NOTE_MON1_PURSUIT", CREATIVE)]
	m.codex_unlocks = [&"codex.mongol.subutai", &"codex.mongol.merkit"]
	return m


static func _map() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(96, 64), ".", 1205)
	c.scatter(0, 0, 96, 64, ",", 0.18)
	c.ellipse(Vector2(30, 56), Vector2(10, 5), ":")
	c.ellipse(Vector2(26, 8), Vector2(6, 4), "^")
	c.ellipse(Vector2(70, 32), Vector2(4, 6), "^")
	c.ellipse(Vector2(46, 34), Vector2(3, 3), "^")
	c.path(PackedVector2Array([Vector2(91, 0), Vector2(90, 20), Vector2(92, 40), Vector2(91, 63)]), "~", 3)
	c.rect(89, 38, 5, 5, ":")
	c.scatter(68, 2, 20, 14, "T", 0.35)
	c.scatter(0, 54, 18, 10, "T", 0.3)
	c.object(20, 46, "G", Vector2i(2, 2))
	c.object(22, 28, "S", Vector2i(2, 1))
	for y: int in range(30, 48):  # the ordu's ground stays clear
		for x: int in range(2, 22):
			c.put(x, y, "." if c.get_at(x, y) != "G" else "G")
	return c


# --- Chapter II: the Juyong pass (1211) ----------------------------------------------

static func mission_2() -> MissionDef:
	var m: MissionDef = B.mission(&"mission.mongol.2", "M_MON2")
	m.map = B.map_def(&"map.mongol.2", _map_2())
	m.players = [B.player(1, CIV, "M_MON2_P1", &"none", 3, [150, 100, 0, 100]),
		B.player(2, &"civ.chinese", "M_MON2_P2", &"none", 3)]
	m.placements = [
		B.place(&"unit.light_cavalry", 1, Vector2i(12, 30), 1, &"subutai"),
		B.place(&"unit.light_cavalry", 1, Vector2i(14, 34), 1, &"jebe"),
		B.place(&"unit.horse_archer", 1, Vector2i(16, 30), 8),
		B.place(&"unit.steppe_rider", 1, Vector2i(10, 36), 6),
		B.place(&"unit.knight", 1, Vector2i(12, 26), 5),
		B.place(&"unit.yam_courier", 1, Vector2i(8, 32), 1, &"courier"),
		B.place(&"unit.crossbowman", 2, Vector2i(48, 30), 5, &"garrison"),
		B.place(&"unit.ji_halberdier", 2, Vector2i(46, 34), 5, &"garrison"),
		B.place(&"building.barracks", 2, Vector2i(70, 28), 1, &"pass_fort"),
		B.place(&"building.archery_range", 2, Vector2i(70, 35), 1, &"pass_fort"),
		B.place(&"building.house", 2, Vector2i(76, 31)),
		B.place(&"unit.crossbowman", 2, Vector2i(66, 32), 4, &"fort_guard"),
		B.place(&"unit.spearman", 2, Vector2i(32, 50), 2, &"engineers_guard"),
	]
	m.areas = [B.area(&"steppe", Rect2i(4, 24, 16, 16)), B.area(&"pass_mouth", Rect2i(38, 26, 8, 12)),
		B.area(&"valley", Rect2i(14, 22, 20, 20)), B.area(&"workshop", Rect2i(28, 46, 10, 8)),
		B.area(&"fort", Rect2i(64, 24, 18, 18))]
	m.start_area = &"steppe"
	m.characters = [
		B.person(&"subutai", "CHAR_SUBUTAI", FACT, &"subutai", {"headgear": H.WAR_CAP, "beard": D.MOUSTACHE,
			"hair": Color("1a1410"), "skin": Color("c89a6a"), "garment": Color("3a5a7a"), "trim": Color("c8a050")}),
		B.person(&"jebe", "CHAR_JEBE", FACT, &"jebe", {"headgear": H.FUR_HAT, "beard": D.SHORT, "hair": Color("201810"),
			"skin": Color("c0905e"), "garment": Color("5a6a3a"), "trim": Color("d0b060")}),
		B.person(&"jin_commander", "CHAR_JIN_COMMANDER", CREATIVE, &"", {"headgear": H.HELMET, "beard": D.LONG,
			"hair": Color("161210"), "skin": Color("d8b08a"), "garment": Color("4a4a5a"), "trim": Color("b8a070")}),
	]
	m.objectives = [
		B.objective(&"take_pass", true, "M_MON2_OBJ_PASS", [B.cond(&"tag_destroyed", &"pass_fort")],
			[B.cond(&"tag_destroyed", &"subutai")]),
		B.objective(&"feint", false, "M_MON2_OBJ_FEINT", [B.cond(&"tag_in_area", &"garrison", 2.0, &">=", &"valley")]),
		B.objective(&"engineers", false, "M_MON2_OBJ_ENGINEERS", [B.cond(&"tag_destroyed", &"engineers_guard")]),
	]
	m.triggers = [
		B.trigger(&"intro", [B.cond(&"time_elapsed", &"", 0.0)], [B.act(&"show_dialogue", &"intro"),
			B.act(&"history_event", &"yehuling")]),
		B.trigger(&"sortie", [B.cond(&"units_in_area", &"", 1.0, &">=", &"pass_mouth")], [
			B.act(&"attack", &"", 0.0, 1, &"", &"garrison"), B.act(&"show_dialogue", &"sortie")]),
		B.trigger(&"pursuit", [B.cond(&"trigger_fired", &"sortie")], [B.act(&"attack", &"", 0.0, 1, &"", &"garrison")],
			4.0, true, 4.0),
		B.trigger(&"feint", [B.cond(&"objective_completed", &"feint")], [B.act(&"show_dialogue", &"feint"),
			B.act(&"history_event", &"feint"), B.act(&"spawn_units", &"unit.horse_archer", 4.0, 1, &"valley", &"reserve")]),
		B.trigger(&"engineers", [B.cond(&"objective_completed", &"engineers")], [
			B.act(&"spawn_units", &"unit.catapult", 2.0, 1, &"workshop", &"engineers"), B.act(&"show_dialogue", &"engineers")]),
		B.trigger(&"fort_alert", [B.cond(&"units_in_area", &"", 3.0, &">=", &"fort")], [
			B.act(&"attack", &"", 0.0, 1, &"", &"fort_guard")]),
	]
	m.dialogues = [
		B.dialogue(&"intro", true, [["", "M_MON2_D_INTRO_1"], ["jebe", "M_MON2_D_INTRO_2"], ["subutai", "M_MON2_D_INTRO_3"]]),
		B.dialogue(&"sortie", false, [["jin_commander", "M_MON2_D_SORTIE"]]),
		B.dialogue(&"feint", false, [["jebe", "M_MON2_D_FEINT"]]),
		B.dialogue(&"engineers", false, [["subutai", "M_MON2_D_ENGINEERS"]]),
	]
	m.history = [B.note(&"yehuling", "NOTE_MON2_YEHULING", FACT), B.note(&"feint", "NOTE_MON2_FEINT", LEGEND),
		B.note(&"subutai", "NOTE_MON2_SUBUTAI", CREATIVE)]
	m.codex_unlocks = [&"codex.mongol.jin_war"]
	return m


static func _map_2() -> B.Canvas:
	var c: B.Canvas = B.Canvas.new(Vector2i(88, 64), ".", 1211)
	c.scatter(0, 0, 30, 64, ",", 0.2)
	c.rect(34, 0, 32, 24, "^")
	c.rect(34, 42, 32, 22, "^")
	c.path(PackedVector2Array([Vector2(30, 32), Vector2(48, 31), Vector2(66, 33)]), ",", 3)
	c.rect(26, 44, 14, 12, ".")
	c.path(PackedVector2Array([Vector2(24, 40), Vector2(32, 48)]), ",", 2)
	c.scatter(66, 0, 22, 20, "T", 0.3)
	c.scatter(66, 46, 22, 18, "T", 0.3)
	c.scatter(30, 46, 8, 8, "T", 0.15)
	c.object(4, 6, "G", Vector2i(2, 2))
	c.object(84, 40, "S", Vector2i(2, 1))
	for y: int in range(22, 44):  # the fort's ground stays clear
		for x: int in range(62, 84):
			if c.get_at(x, y) == "T":
				c.put(x, y, ".")
	return c
