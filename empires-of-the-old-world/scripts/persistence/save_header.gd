class_name SaveHeader
extends RefCounted
## What a save slot shows without loading the match (F10, TECHNICAL_ARCHITECTURE §11):
## when it was written, the kind of save, the mode, the sides, the map or the
## mission, the difficulty and the time played, plus the versions that wrote it.
## Stored uncompressed at the start of the save file so the slot list reads it
## cheaply. Plain data; validated by from_dict.

enum Kind { MANUAL, QUICK, AUTO }
enum Mode { SKIRMISH, CAMPAIGN }

const KIND_NAMES: PackedStringArray = ["manual", "quick", "auto"]
const MODE_NAMES: PackedStringArray = ["skirmish", "campaign"]

var kind: Kind = Kind.MANUAL
var mode: Mode = Mode.SKIRMISH
## Name given by the player (manual saves); empty = none.
var title: String = ""
## Unix time (seconds, UTC) of the save and the same moment as local "YYYY-MM-DD HH:MM:SS".
var saved_unix: int = 0
var saved_local: String = ""
## Unix time in milliseconds: orders saves written within the same second (autosave rotation).
var saved_msec: int = 0
## Civilization ids of the human player and of the other sides (in player order).
var player_civ: StringName = &""
var other_civs: Array[StringName] = []
## Map: template id, size and seed (skirmish), or the mission id and its map id (campaign).
var map_id: StringName = &""
var map_size: Vector2i = Vector2i.ZERO
var map_seed: int = 0
var mission_id: StringName = &""
## AI level (skirmish: easy/normal/hard/none) or mission difficulty (easy/normal/hard).
var difficulty: StringName = &""
## Simulation tick and the game time it stands for (seconds).
var tick: int = 0
var game_seconds: int = 0
## Versions that wrote the file: the game build and the World format inside.
var game_version: String = ""
var world_version: int = 0


func to_dict() -> Dictionary:
	var others: Array = []
	for civ: StringName in other_civs:
		others.append(String(civ))
	return {
		"kind": KIND_NAMES[kind], "mode": MODE_NAMES[mode], "title": title,
		"saved_unix": saved_unix, "saved_local": saved_local, "saved_msec": saved_msec,
		"player_civ": String(player_civ), "other_civs": others,
		"map_id": String(map_id), "map_size": [map_size.x, map_size.y], "map_seed": map_seed,
		"mission_id": String(mission_id), "difficulty": String(difficulty),
		"tick": tick, "game_seconds": game_seconds,
		"game_version": game_version, "world_version": world_version,
	}


## Null when a field is missing or out of range.
static func from_dict(data: Dictionary) -> SaveHeader:
	var header: SaveHeader = SaveHeader.new()
	var kind_index: int = KIND_NAMES.find(str(data.get("kind", "")))
	var mode_index: int = MODE_NAMES.find(str(data.get("mode", "")))
	var size_list: Variant = data.get("map_size", [])
	var others: Variant = data.get("other_civs", [])
	if kind_index < 0 or mode_index < 0 or not size_list is Array or not others is Array:
		return null
	if (size_list as Array).size() != 2 or not _all_numbers([data.get("saved_unix"), data.get("map_seed"),
			data.get("tick"), data.get("game_seconds"), data.get("world_version")] + (size_list as Array)):
		return null
	header.kind = kind_index as Kind
	header.mode = mode_index as Mode
	header.title = str(data.get("title", ""))
	var saved_unix_value: int = data["saved_unix"]
	header.saved_unix = saved_unix_value
	header.saved_local = str(data.get("saved_local", ""))
	var msec_value: int = data.get("saved_msec", saved_unix_value * 1000)
	header.saved_msec = msec_value
	header.player_civ = StringName(str(data.get("player_civ", "")))
	for civ: Variant in others as Array:
		header.other_civs.append(StringName(str(civ)))
	header.map_id = StringName(str(data.get("map_id", "")))
	var width: int = (size_list as Array)[0]
	var height: int = (size_list as Array)[1]
	header.map_size = Vector2i(width, height)
	var seed_value: int = data["map_seed"]
	header.map_seed = seed_value
	header.mission_id = StringName(str(data.get("mission_id", "")))
	header.difficulty = StringName(str(data.get("difficulty", "")))
	var tick_value: int = data["tick"]
	var seconds_value: int = data["game_seconds"]
	header.tick = tick_value
	header.game_seconds = seconds_value
	header.game_version = str(data.get("game_version", ""))
	var world_version_value: int = data["world_version"]
	header.world_version = world_version_value
	if header.tick < 0 or header.game_seconds < 0 or header.world_version < 1:
		return null
	if header.mode == Mode.CAMPAIGN and header.mission_id.is_empty():
		return null
	return header


## Stamps the header with the current time (UTC seconds, milliseconds and local text).
func stamp_now() -> void:
	var now: float = Time.get_unix_time_from_system()
	saved_unix = int(now)
	saved_msec = int(now * 1000.0)
	saved_local = local_text(saved_unix)


## "2026-12-08 14:03:09" for `unix` seconds in the local time zone.
static func local_text(unix: int) -> String:
	var bias_minutes: int = Time.get_time_zone_from_system().get("bias", 0)
	var bias_seconds: int = bias_minutes * 60
	return Time.get_datetime_string_from_unix_time(unix + bias_seconds, true)


static func _all_numbers(values: Array) -> bool:
	for value: Variant in values:
		if not (value is int or value is float):
			return false
	return true
