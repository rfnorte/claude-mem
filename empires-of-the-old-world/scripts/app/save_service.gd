class_name SaveService
extends RefCounted
## Saving and loading of matches for the GameManager (F10, ADR-067): turns the
## running GameSession into a MatchSnapshot written to a SaveSlots slot, reads a
## slot back into a MatchSnapshot, and keeps the autosave clock (game time,
## Settings "autosave_minutes"; 0 = off). Every outcome is a SaveOutcome with
## the translation key of the message shown to the player.

const LOG_CATEGORY: StringName = &"saves"


## What a save or load did; `snapshot` is the loaded match (load only).
class SaveOutcome:
	extends RefCounted
	var ok: bool = false
	var slot: StringName = &""
	## Translation key of the message and its argument (slot name or detail).
	var message_key: String = ""
	var detail: String = ""
	var snapshot: MatchSnapshot = null
	## The file was damaged and a backup was used, or it was set aside as .bad.
	var recovered: bool = false
	var quarantined: bool = false


var slots: SaveSlots = SaveSlots.new()
## Game seconds of the session when the last autosave was made (or the match began).
var _autosave_mark: float = 0.0


func _init(dir: String = SaveSlots.DEFAULT_DIR) -> void:
	slots = SaveSlots.new(dir)


## A failed outcome for `slot` with the message `key`.
static func failure(slot: StringName, key: String) -> SaveOutcome:
	var outcome: SaveOutcome = SaveOutcome.new()
	outcome.slot = slot
	outcome.message_key = key
	return outcome


## Player-facing name of a slot: "Gravação rápida", "Automática 2", "Espaço 03".
static func slot_label(slot: StringName) -> String:
	var name: String = String(slot)
	if slot == SaveSlots.QUICK_SLOT:
		return TranslationServer.translate("SAVE_SLOT_QUICK")
	if name.begins_with("auto_"):
		return TranslationServer.translate("SAVE_SLOT_AUTO") % name.get_slice("_", 1)
	return TranslationServer.translate("SAVE_SLOT_MANUAL") % name.get_slice("_", 1)


## The translated message of `outcome` (`done_key` replaces the one of a success), with the slot
## name and the detail of a failure.
static func message(outcome: SaveOutcome, done_key: String = "") -> String:
	var key: String = done_key if outcome.ok and not done_key.is_empty() else outcome.message_key
	var text: String = TranslationServer.translate(key)
	if text.contains("%s"):
		text = text % slot_label(outcome.slot)
	if outcome.quarantined and not outcome.ok:
		text += " " + TranslationServer.translate("SAVE_SET_ASIDE")
	return text


## Why the session cannot be saved now ("" when it can): a key of the message.
static func blocker(session: GameSession) -> String:
	if session == null or session.simulation == null:
		return "SAVE_ERROR_NO_MATCH"
	if session.simulation.paused:  # a mission dialogue holds the simulation
		return "SAVE_ERROR_DIALOGUE"
	return ""


## Writes the session to `slot`; `title` names a manual save.
func save(session: GameSession, slot: StringName, title: String = "") -> SaveOutcome:
	var outcome: SaveOutcome = SaveOutcome.new()
	outcome.slot = slot
	outcome.message_key = blocker(session)
	if not outcome.message_key.is_empty():
		return outcome
	var snapshot: MatchSnapshot = SessionLoader.capture(session)
	var started: int = Time.get_ticks_usec()
	var header: SaveHeader = snapshot.make_header(SaveSlots.kind_of(slot), title)
	var err: Error = slots.write(slot, header, snapshot.to_payload())
	if err != OK:
		outcome.message_key = "SAVE_ERROR_WRITE"
		outcome.detail = error_string(err)
		Log.error(LOG_CATEGORY, "could not save %s: %s" % [slot, outcome.detail])
		return outcome
	outcome.ok = true
	outcome.message_key = "SAVE_DONE"
	Log.info(LOG_CATEGORY, "saved %s at tick %d in %.1f ms" % [slot, header.tick,
		(Time.get_ticks_usec() - started) / 1000.0])
	return outcome


## Reads `slot` into a match; a damaged file is set aside and its backup used when there is one.
func load_slot(slot: StringName, missions: CampaignCatalog) -> SaveOutcome:
	var outcome: SaveOutcome = SaveOutcome.new()
	outcome.slot = slot
	var started: int = Time.get_ticks_usec()
	var result: SaveFile.Result = slots.read(slot)
	outcome.recovered = result.recovered
	outcome.quarantined = not result.quarantined.is_empty()
	if not result.is_ok():
		outcome.message_key = "SAVE_ERROR_" + SaveFile.status_name(result.status).to_upper().replace(" ", "_")
		outcome.detail = result.detail
		Log.warning(LOG_CATEGORY, "could not load %s: %s %s" % [slot, SaveFile.status_name(result.status), result.detail])
		return outcome
	outcome.snapshot = MatchSnapshot.from_payload(result.payload, missions)
	if outcome.snapshot == null:
		outcome.message_key = "SAVE_ERROR_INVALID"
		Log.warning(LOG_CATEGORY, "save %s holds a match that does not load" % slot)
		return outcome
	outcome.ok = true
	outcome.message_key = "SAVE_RECOVERED" if result.recovered else "SAVE_LOADED"
	Log.info(LOG_CATEGORY, "loaded %s (tick %d) in %.1f ms" % [slot, result.header.tick,
		(Time.get_ticks_usec() - started) / 1000.0])
	return outcome


## Restarts the autosave clock (a match began or was loaded).
func reset_autosave(session: GameSession) -> void:
	_autosave_mark = session.elapsed_seconds if session != null else 0.0


## True when `minutes` of play have passed since the last autosave (minutes 0 = never).
func autosave_due(session: GameSession, minutes: int) -> bool:
	if minutes <= 0 or session == null:
		return false
	return session.elapsed_seconds - _autosave_mark >= minutes * 60.0


## Saves to the next autosave slot (the oldest of the rotation) and restarts the clock.
func autosave(session: GameSession) -> SaveOutcome:
	reset_autosave(session)
	return save(session, slots.next_autosave_slot())
