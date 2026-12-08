class_name SaveSlots
extends RefCounted
## The save folder (F10): 10 manual slots, one quick save and AUTOSAVE_COUNT
## autosaves in rotation, as SaveFile files in user://saves (or a test folder).
## Overwriting keeps the previous file as <slot>.bak. Loading a damaged file
## sets it aside as <slot>.bad and falls back to the .bak copy when that one is
## sound, so a crash while writing or a bad sector costs at most one save.
## Saves written by a newer build are left alone (they are not damaged).

const DEFAULT_DIR: String = "user://saves"
const EXTENSION: String = ".eows"
const MANUAL_COUNT: int = 10
const AUTOSAVE_COUNT: int = 3
const QUICK_SLOT: StringName = &"quick"
## Statuses that mean the file itself is broken (set aside on load).
const DAMAGED: Array[SaveFile.Status] = [
	SaveFile.Status.UNREADABLE, SaveFile.Status.NOT_A_SAVE, SaveFile.Status.CORRUPTED, SaveFile.Status.INVALID,
]

var directory: String = DEFAULT_DIR


func _init(save_dir: String = DEFAULT_DIR) -> void:
	directory = save_dir


## Every slot in display order: quick save, autosaves, manual slots.
static func all_slots() -> Array[StringName]:
	var slots: Array[StringName] = [QUICK_SLOT]
	for index: int in range(1, AUTOSAVE_COUNT + 1):
		slots.append(auto_slot(index))
	for index: int in range(1, MANUAL_COUNT + 1):
		slots.append(manual_slot(index))
	return slots


static func manual_slot(index: int) -> StringName:
	return StringName("slot_%02d" % index)


static func auto_slot(index: int) -> StringName:
	return StringName("auto_%d" % index)


static func is_valid_slot(slot: StringName) -> bool:
	return all_slots().has(slot)


static func kind_of(slot: StringName) -> SaveHeader.Kind:
	if slot == QUICK_SLOT:
		return SaveHeader.Kind.QUICK
	if String(slot).begins_with("auto_"):
		return SaveHeader.Kind.AUTO
	return SaveHeader.Kind.MANUAL


func path_of(slot: StringName) -> String:
	return directory.path_join(String(slot) + EXTENSION)


func exists(slot: StringName) -> bool:
	return FileAccess.file_exists(path_of(slot))


## Header of every slot (MISSING status for empty ones); reads only the headers.
func list() -> Dictionary[StringName, SaveFile.Result]:
	var entries: Dictionary[StringName, SaveFile.Result] = {}
	for slot: StringName in all_slots():
		entries[slot] = SaveFile.read_header(path_of(slot))
	return entries


func write(slot: StringName, header: SaveHeader, payload: Dictionary) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	var err: Error = DirAccess.make_dir_recursive_absolute(directory)
	if err != OK:
		return err
	var path: String = path_of(slot)
	if FileAccess.file_exists(path) and SaveFile.read_header(path).is_ok():
		DirAccess.copy_absolute(path, path + ".bak")
	return SaveFile.write(path, header, payload)


## The whole save of `slot`; a damaged file is set aside and its .bak copy used when sound.
func read(slot: StringName) -> SaveFile.Result:
	var path: String = path_of(slot)
	var result: SaveFile.Result = SaveFile.read(path)
	if not DAMAGED.has(result.status):
		return result
	var bad_path: String = path + ".bad"
	if FileAccess.file_exists(bad_path):
		DirAccess.remove_absolute(bad_path)
	DirAccess.rename_absolute(path, bad_path)
	var backup: SaveFile.Result = SaveFile.read(path + ".bak")
	if not backup.is_ok():
		result.quarantined = bad_path
		return result
	DirAccess.copy_absolute(path + ".bak", path)
	backup.recovered = true
	backup.quarantined = bad_path
	backup.detail = result.detail
	return backup


## Removes the slot, its backup and a set-aside damaged copy; the first error, or OK.
func delete(slot: StringName) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	var result: Error = OK
	for suffix: String in ["", ".bak", ".bad"]:
		if FileAccess.file_exists(path_of(slot) + suffix):
			var err: Error = DirAccess.remove_absolute(path_of(slot) + suffix)
			if result == OK:
				result = err
	return result


## The autosave to write next: an empty one, else the oldest (unreadable ones count as oldest).
func next_autosave_slot() -> StringName:
	var chosen: StringName = auto_slot(1)
	var oldest: int = 9223372036854775807
	for index: int in range(1, AUTOSAVE_COUNT + 1):
		var slot: StringName = auto_slot(index)
		var entry: SaveFile.Result = SaveFile.read_header(path_of(slot))
		if entry.status == SaveFile.Status.MISSING:
			return slot
		var written: int = entry.header.saved_msec if entry.header != null else -1
		if written < oldest:
			oldest = written
			chosen = slot
	return chosen
