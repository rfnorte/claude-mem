class_name SaveMigrator
extends RefCounted
## Upgrades the payload of an older save file, one schema at a time (F10,
## TECHNICAL_ARCHITECTURE §11): v(n) -> v(n+1) until SaveFile.SCHEMA_VERSION.
## The World inside the payload has its own version and is upgraded by
## WorldCodec when it is decoded; this chain covers the envelope around it
## (session, simulation queues, AI, mission). Schema 1 is the first, so the
## chain is still empty; every later change adds a step and a fixture of the
## previous schema in tests/fixtures/saves/.

## The payload upgraded from `schema` to the current one; {} when it cannot be.
static func upgrade(payload: Dictionary, schema: int) -> Dictionary:
	if schema < 1 or schema > SaveFile.SCHEMA_VERSION:
		return {}
	var current: Dictionary = payload
	for version: int in range(schema, SaveFile.SCHEMA_VERSION):
		current = step(version, current)
		if current.is_empty():
			return {}
	return current


## One upgrade: the payload of schema `from_version` as schema from_version + 1 ({} = no such step).
## New schemas add an arm here (e.g. 1: return _v1_to_v2(payload)).
static func step(from_version: int, _payload: Dictionary) -> Dictionary:
	match from_version:
		_:
			return {}
