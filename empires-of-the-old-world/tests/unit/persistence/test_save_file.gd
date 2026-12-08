extends GutTest
## SaveFile, SaveHeader, SaveSlots and SaveMigrator (F10): the file layout,
## integrity checks, recovery from damaged files and the slot rotation.

const DIR: String = "user://test_save_file"

var _slots: SaveSlots


func before_each() -> void:
	_clear()
	_slots = SaveSlots.new(DIR)


func after_all() -> void:
	_clear()


func test_header_round_trips_and_rejects_bad_fields() -> void:
	var header: SaveHeader = _header()
	var copy: SaveHeader = SaveHeader.from_dict(_json(header.to_dict()))
	assert_not_null(copy)
	assert_eq(copy.to_dict(), header.to_dict())
	for broken: Dictionary in [{"kind": "other"}, {"mode": ""}, {"tick": -1}, {"map_size": [1]}, {"world_version": 0},
			{"saved_unix": "yesterday"}]:
		var data: Dictionary = header.to_dict()
		data.merge(broken, true)
		assert_null(SaveHeader.from_dict(data), "rejects %s" % str(broken))
	var campaign: Dictionary = header.to_dict()
	campaign["mode"] = "campaign"
	assert_null(SaveHeader.from_dict(campaign), "a campaign save names its mission")


func test_file_round_trips_header_and_payload() -> void:
	var payload: Dictionary = {"simulation": {"world": {"tick": 42, "xs": [1.5, -0.25, 1e-7, 0.1 + 0.2, 1.0 / 3.0]}},
		"session": {"zoom": 2}}
	var path: String = DIR.path_join("a.eows")
	assert_eq(SaveFile.write(path, _header(), payload), OK)
	var result: SaveFile.Result = SaveFile.read(path)
	assert_true(result.is_ok(), result.detail)
	assert_eq(result.schema, SaveFile.SCHEMA_VERSION)
	assert_eq(result.header.to_dict(), _header().to_dict())
	var loaded: Dictionary = result.payload
	assert_eq(loaded, payload, "types and doubles come back exactly (not through JSON)")
	var xs: Array = (result.payload["simulation"] as Dictionary)["world"]["xs"]
	var sum: float = xs[3]
	assert_eq(sum, 0.1 + 0.2, "bit-exact double")
	var only_header: SaveFile.Result = SaveFile.read_header(path)
	assert_true(only_header.is_ok())
	assert_eq(only_header.header.tick, 1200)
	assert_eq(only_header.payload, {}, "the header read does not decode the payload")
	assert_false(FileAccess.file_exists(path + ".tmp"), "no temporary file left behind")


func test_every_kind_of_damage_is_detected() -> void:
	var bytes: PackedByteArray = SaveFile.encode(_header(), {"simulation": {}, "session": {}})
	var flipped: PackedByteArray = bytes.duplicate()
	flipped[bytes.size() / 2] = flipped[bytes.size() / 2] ^ 0xFF
	var no_digest_header: PackedByteArray = bytes.duplicate()
	no_digest_header.encode_u32(8, 999999)
	var future: PackedByteArray = bytes.duplicate()
	future.encode_u32(4, SaveFile.SCHEMA_VERSION + 1)
	var cases: Dictionary = {
		"empty": [PackedByteArray(), SaveFile.Status.NOT_A_SAVE],
		"text file": ["{\"world\": 1}".to_utf8_buffer(), SaveFile.Status.NOT_A_SAVE],
		"truncated": [bytes.slice(0, bytes.size() - 40), SaveFile.Status.CORRUPTED],
		"one byte changed": [flipped, SaveFile.Status.CORRUPTED],
		"absurd header length": [no_digest_header, SaveFile.Status.CORRUPTED],
		"newer schema": [future, SaveFile.Status.NEWER_VERSION],
	}
	for case_name: String in cases.keys():
		var damaged: PackedByteArray = cases[case_name][0]
		var expected: SaveFile.Status = cases[case_name][1]
		var result: SaveFile.Result = SaveFile.decode(damaged)
		assert_eq(result.status, expected, "%s -> %s (%s)" % [case_name, SaveFile.status_name(result.status), result.detail])
		assert_eq(result.payload, {}, "%s yields no payload" % case_name)


func test_digest_protects_a_payload_that_is_not_a_dictionary() -> void:
	var header_bytes: PackedByteArray = JSON.stringify(_header().to_dict(), "", true).to_utf8_buffer()
	# Malformed variant bytes behind a valid digest need a forged SHA-256; they are
	# refused too, but the engine logs the decoding error, so only well-formed
	# values of the wrong kind are checked here (TESTING_STRATEGY: clean console).
	_assert_refused(header_bytes, var_to_bytes([1, 2, 3]), "an array")
	_assert_refused(header_bytes, var_to_bytes("text"), "a string")


func _assert_refused(header_bytes: PackedByteArray, junk: PackedByteArray, case_name: String) -> void:
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.put_data(SaveFile.MAGIC)
	buffer.put_u32(SaveFile.SCHEMA_VERSION)
	buffer.put_u32(header_bytes.size())
	buffer.put_data(header_bytes)
	var packed: PackedByteArray = junk.compress(FileAccess.COMPRESSION_ZSTD)
	buffer.put_u32(junk.size())
	buffer.put_u32(packed.size())
	buffer.put_data(packed)
	var bytes: PackedByteArray = buffer.data_array
	bytes.append_array(SaveFile.digest(bytes))
	var result: SaveFile.Result = SaveFile.decode(bytes)
	assert_eq(result.status, SaveFile.Status.CORRUPTED, "a well-signed file whose payload is %s is still refused" % case_name)


func test_overwrite_keeps_a_backup_and_load_recovers_from_it() -> void:
	var slot: StringName = SaveSlots.manual_slot(3)
	assert_eq(_slots.write(slot, _header(), {"session": {"n": 1}}), OK)
	assert_eq(_slots.write(slot, _header(), {"session": {"n": 2}}), OK)
	var path: String = _slots.path_of(slot)
	assert_true(FileAccess.file_exists(path + ".bak"))
	_damage(path)
	var result: SaveFile.Result = _slots.read(slot)
	assert_true(result.is_ok(), "the backup is loaded")
	assert_true(result.recovered)
	var n: int = (result.payload["session"] as Dictionary)["n"]
	assert_eq(n, 1, "the previous save comes back")
	assert_true(FileAccess.file_exists(path + ".bad"), "the damaged file is set aside")
	assert_true(SaveFile.read(path).is_ok(), "the slot holds the recovered save again")


func test_damaged_slot_without_backup_is_set_aside_and_reported() -> void:
	var slot: StringName = SaveSlots.manual_slot(1)
	assert_eq(_slots.write(slot, _header(), {"session": {}}), OK)
	_damage(_slots.path_of(slot))
	var result: SaveFile.Result = _slots.read(slot)
	assert_eq(result.status, SaveFile.Status.CORRUPTED)
	assert_false(result.recovered)
	assert_eq(result.quarantined, _slots.path_of(slot) + ".bad")
	assert_false(_slots.exists(slot), "the slot is empty again")
	assert_eq(_slots.read(slot).status, SaveFile.Status.MISSING)


func test_newer_saves_are_listed_but_never_set_aside() -> void:
	var bytes: PackedByteArray = SaveFile.encode(_header(), {})
	bytes.encode_u32(4, SaveFile.SCHEMA_VERSION + 1)
	DirAccess.make_dir_recursive_absolute(DIR)
	var file: FileAccess = FileAccess.open(_slots.path_of(SaveSlots.QUICK_SLOT), FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	assert_eq(_slots.read(SaveSlots.QUICK_SLOT).status, SaveFile.Status.NEWER_VERSION)
	assert_true(_slots.exists(SaveSlots.QUICK_SLOT), "kept for the newer build that wrote it")


func test_slot_list_and_autosave_rotation() -> void:
	var listed: Dictionary[StringName, SaveFile.Result] = _slots.list()
	assert_eq(listed.size(), 1 + SaveSlots.AUTOSAVE_COUNT + SaveSlots.MANUAL_COUNT)
	assert_eq(listed[SaveSlots.manual_slot(10)].status, SaveFile.Status.MISSING)
	var written: Array[StringName] = []
	for round_index: int in range(SaveSlots.AUTOSAVE_COUNT + 2):
		var slot: StringName = _slots.next_autosave_slot()
		var header: SaveHeader = _header()
		header.kind = SaveHeader.Kind.AUTO
		header.saved_msec = 1000 + round_index
		assert_eq(_slots.write(slot, header, {}), OK)
		written.append(slot)
	assert_eq(written, [SaveSlots.auto_slot(1), SaveSlots.auto_slot(2), SaveSlots.auto_slot(3),
		SaveSlots.auto_slot(1), SaveSlots.auto_slot(2)], "fills the empty ones, then replaces the oldest")
	assert_false(SaveSlots.is_valid_slot(&"../escape"))
	assert_eq(_slots.write(&"slot_99", _header(), {}), ERR_INVALID_PARAMETER)
	_slots.delete(SaveSlots.auto_slot(1))
	assert_false(_slots.exists(SaveSlots.auto_slot(1)))


func test_migrator_refuses_unknown_schemas() -> void:
	assert_eq(SaveMigrator.upgrade({"a": 1}, SaveFile.SCHEMA_VERSION), {"a": 1}, "current schema passes unchanged")
	assert_eq(SaveMigrator.upgrade({"a": 1}, 0), {})
	assert_eq(SaveMigrator.upgrade({"a": 1}, SaveFile.SCHEMA_VERSION + 1), {})


func _header() -> SaveHeader:
	var header: SaveHeader = SaveHeader.new()
	header.kind = SaveHeader.Kind.MANUAL
	header.title = "Antes do ataque"
	header.saved_unix = 1796000000
	header.saved_msec = 1796000000123
	header.saved_local = "2026-12-08 10:13:20"
	header.player_civ = &"civ.byzantine"
	header.other_civs = [&"civ.viking"]
	header.map_id = &"continental"
	header.map_size = Vector2i(96, 96)
	header.map_seed = 7
	header.difficulty = &"normal"
	header.tick = 1200
	header.game_seconds = 60
	header.game_version = "0.1.0"
	header.world_version = World.SAVE_VERSION
	return header


func _damage(path: String) -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() - 50] = bytes[bytes.size() - 50] ^ 0x5A
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


static func _json(data: Dictionary) -> Dictionary:
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(data))
	return parsed


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for file_name: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file_name))
