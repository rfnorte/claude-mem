class_name SaveFile
extends RefCounted
## The match save file (F10, TECHNICAL_ARCHITECTURE §11, ADR-066). Layout, little-endian:
##   "EOWS" | schema u32 | header length u32 | header (UTF-8 JSON) |
##   payload length u32 | compressed length u32 | payload (Zstd of a binary Variant) | SHA-256 (32 bytes)
## The payload holds only JSON-compatible values (save-system rules) but is
## stored as a binary Variant (var_to_bytes, never objects): Godot's JSON does
## not read doubles back exactly (about a third differ in the last bit, even with
## full precision), and a loaded match must go on bit for bit (ADR-066).
## The digest covers every byte before it, so a truncated, edited or partly
## written file is detected before anything is decoded. The header comes first
## and uncompressed: the slot list reads only that part. Written atomically
## (temporary file, then rename). Reading never raises: it returns a Result
## whose status says what was wrong.

enum Status { OK, MISSING, UNREADABLE, NOT_A_SAVE, CORRUPTED, NEWER_VERSION, INVALID }

const MAGIC: PackedByteArray = [0x45, 0x4F, 0x57, 0x53]  # "EOWS"
## Version of the file layout and of the payload envelope (SaveMigrator upgrades older ones).
const SCHEMA_VERSION: int = 1
const DIGEST_SIZE: int = 32
## Generous ceilings that reject absurd lengths before allocating (corrupted files).
const MAX_HEADER_BYTES: int = 64 * 1024
const MAX_PAYLOAD_BYTES: int = 256 * 1024 * 1024
const STATUS_NAMES: PackedStringArray = [
	"ok", "missing", "unreadable", "not a save", "corrupted", "newer version", "invalid",
]


class Result:
	extends RefCounted
	var status: Status = Status.OK
	var schema: int = 0
	var header: SaveHeader = null
	## The payload as written, upgraded to SCHEMA_VERSION (empty unless status is OK and it was read).
	var payload: Dictionary = {}
	var detail: String = ""
	## SaveSlots: the file was damaged and the previous copy (.bak) was loaded and restored instead.
	var recovered: bool = false
	## SaveSlots: where a damaged file was set aside ("" = none).
	var quarantined: String = ""

	func is_ok() -> bool:
		return status == Status.OK


## Writes `header` and `payload` to `path` (folders created); the previous file is replaced only on success.
static func write(path: String, header: SaveHeader, payload: Dictionary) -> Error:
	var err: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return err
	var bytes: PackedByteArray = encode(header, payload)
	var temp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.close()
	return DirAccess.rename_absolute(temp_path, path)


static func encode(header: SaveHeader, payload: Dictionary) -> PackedByteArray:
	var header_bytes: PackedByteArray = JSON.stringify(header.to_dict(), "", true).to_utf8_buffer()
	var payload_bytes: PackedByteArray = var_to_bytes(payload)
	var packed: PackedByteArray = payload_bytes.compress(FileAccess.COMPRESSION_ZSTD)
	var buffer: StreamPeerBuffer = StreamPeerBuffer.new()
	buffer.put_data(MAGIC)
	buffer.put_u32(SCHEMA_VERSION)
	buffer.put_u32(header_bytes.size())
	buffer.put_data(header_bytes)
	buffer.put_u32(payload_bytes.size())
	buffer.put_u32(packed.size())
	buffer.put_data(packed)
	var bytes: PackedByteArray = buffer.data_array
	bytes.append_array(digest(bytes))
	return bytes


## Only the header (fast; for the slot list). The file is not checked beyond the header.
static func read_header(path: String) -> Result:
	var result: Result = Result.new()
	if not FileAccess.file_exists(path):
		return _fail(result, Status.MISSING, path)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fail(result, Status.UNREADABLE, error_string(FileAccess.get_open_error()))
	var prefix: PackedByteArray = file.get_buffer(12)
	if not _read_prefix(result, prefix, file.get_length()):
		return result
	var header_size: int = prefix.decode_u32(8)
	_parse_header(result, file.get_buffer(header_size))
	return result


## The whole file: digest, header, payload (upgraded to the current schema).
static func read(path: String) -> Result:
	var result: Result = Result.new()
	if not FileAccess.file_exists(path):
		return _fail(result, Status.MISSING, path)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() and FileAccess.get_open_error() != OK:
		return _fail(result, Status.UNREADABLE, error_string(FileAccess.get_open_error()))
	return decode(bytes)


static func decode(bytes: PackedByteArray) -> Result:
	var result: Result = Result.new()
	if not _read_prefix(result, bytes.slice(0, 12), bytes.size()):
		return result
	var body_size: int = bytes.size() - DIGEST_SIZE
	if bytes.slice(body_size) != digest(bytes.slice(0, body_size)):
		return _fail(result, Status.CORRUPTED, "checksum mismatch")
	var header_size: int = bytes.decode_u32(8)
	if not _parse_header(result, bytes.slice(12, 12 + header_size)):
		return result
	var offset: int = 12 + header_size
	if offset + 8 > body_size:
		return _fail(result, Status.CORRUPTED, "truncated payload")
	var raw_size: int = bytes.decode_u32(offset)
	var packed_size: int = bytes.decode_u32(offset + 4)
	if raw_size > MAX_PAYLOAD_BYTES or offset + 8 + packed_size != body_size:
		return _fail(result, Status.CORRUPTED, "payload sizes do not match the file")
	var raw: PackedByteArray = bytes.slice(offset + 8, body_size).decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != raw_size:
		return _fail(result, Status.CORRUPTED, "payload does not decompress")
	var parsed: Variant = raw.decode_var(0, false) if raw.decode_var_size(0, false) == raw_size else null
	if not parsed is Dictionary:
		return _fail(result, Status.CORRUPTED, "payload is not a dictionary")
	var upgraded: Dictionary = SaveMigrator.upgrade(parsed as Dictionary, result.schema)
	if upgraded.is_empty():
		return _fail(result, Status.INVALID, "payload of schema %d cannot be upgraded" % result.schema)
	result.payload = upgraded
	return result


static func digest(bytes: PackedByteArray) -> PackedByteArray:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


## Parsed JSON text, or null (quietly: a damaged file is an expected case, not an engine error).
static func parse_json(text: String) -> Variant:
	var json: JSON = JSON.new()
	return json.data if json.parse(text) == OK else null


static func status_name(status: Status) -> String:
	return STATUS_NAMES[status]


## Magic, schema and header length; `file_size` bounds the lengths read.
static func _read_prefix(result: Result, prefix: PackedByteArray, file_size: int) -> bool:
	if prefix.size() < 12 or prefix.slice(0, 4) != MAGIC:
		return _fail(result, Status.NOT_A_SAVE, "no save signature").is_ok()
	result.schema = prefix.decode_u32(4)
	if result.schema < 1:
		return _fail(result, Status.CORRUPTED, "schema %d" % result.schema).is_ok()
	if result.schema > SCHEMA_VERSION:
		return _fail(result, Status.NEWER_VERSION, "schema %d > %d" % [result.schema, SCHEMA_VERSION]).is_ok()
	var header_size: int = prefix.decode_u32(8)
	if header_size == 0 or header_size > MAX_HEADER_BYTES or 12 + header_size + DIGEST_SIZE > file_size:
		return _fail(result, Status.CORRUPTED, "header length %d" % header_size).is_ok()
	return true


static func _parse_header(result: Result, header_bytes: PackedByteArray) -> bool:
	var parsed: Variant = parse_json(header_bytes.get_string_from_utf8())
	var header: SaveHeader = SaveHeader.from_dict(parsed as Dictionary) if parsed is Dictionary else null
	if header == null:
		return _fail(result, Status.CORRUPTED, "unreadable header").is_ok()
	result.header = header
	return true


static func _fail(result: Result, status: Status, detail: String) -> Result:
	result.status = status
	result.detail = detail
	return result
