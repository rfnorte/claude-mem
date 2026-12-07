class_name ModifierMath
extends RefCounted
## Pure application of ModifierDefs to defs (TECHNICAL_ARCHITECTURE §6.3).
## The base def is never changed: a modified copy is returned. For every
## (stat, entry) the value is (last set, else base) + sum of adds, then times the
## product of muls, so the result does not depend on the order bonuses were
## gained. Integer stats round to the nearest integer and never go below 0.


## True when `modifier` targets `def` (kind, ids or tags, exclusions).
static func targets(modifier: ModifierDef, kind: StringName, def_id: StringName, tags: Array[StringName]) -> bool:
	if modifier.kind != kind:
		return false
	for tag: StringName in modifier.exclude_tags:
		if tags.has(tag):
			return false
	if modifier.target_ids.is_empty() and modifier.target_tags.is_empty():
		return true
	if modifier.target_ids.has(def_id):
		return true
	for tag: StringName in modifier.target_tags:
		if tags.has(tag):
			return true
	return false


## The modifiers of `all` that target `def`, in their original order.
static func matching(all: Array[ModifierDef], kind: StringName, def: Resource) -> Array[ModifierDef]:
	var def_id: StringName = def.get(&"id")
	var tags: Array[StringName] = []
	var def_tags: Variant = def.get(&"tags")
	if def_tags is Array:
		var tag_list: Array = def_tags
		tags.assign(tag_list)
	var result: Array[ModifierDef] = []
	for modifier: ModifierDef in all:
		if targets(modifier, kind, def_id, tags):
			result.append(modifier)
	return result


## A copy of `def` with `modifiers` applied (the def itself when the list is empty).
static func apply(def: Resource, modifiers: Array[ModifierDef]) -> Resource:
	if modifiers.is_empty():
		return def
	var copy: Resource = def.duplicate(true)
	var groups: Dictionary[String, Array] = {}
	var order: Array[String] = []
	for modifier: ModifierDef in modifiers:
		var group_key: String = "%s|%s" % [modifier.stat, modifier.key]
		if not groups.has(group_key):
			groups[group_key] = []
			order.append(group_key)
		groups[group_key].append(modifier)
	for group_key: String in order:
		var group: Array[ModifierDef] = []
		group.assign(groups[group_key])
		_apply_group(copy, group)
	return copy


## Combined value of a group of modifiers on one base value.
static func combine(base: float, group: Array[ModifierDef]) -> float:
	var value: float = base
	var added: float = 0.0
	var factor: float = 1.0
	for modifier: ModifierDef in group:
		match modifier.op:
			ModifierDef.Op.SET:
				value = modifier.value
			ModifierDef.Op.ADD:
				added += modifier.value
			ModifierDef.Op.MUL:
				factor *= modifier.value
	return (value + added) * factor


## True when `stat` names a numeric or dictionary property of `def` (data validation).
static func is_valid_stat(def: Resource, stat: StringName) -> bool:
	var value: Variant = def.get(stat)
	return value is int or value is float or value is Dictionary


static func _apply_group(copy: Resource, group: Array[ModifierDef]) -> void:
	var stat: StringName = group[0].stat
	var key: StringName = group[0].key
	var current: Variant = copy.get(stat)
	if current is Dictionary:
		var original: Dictionary = current
		var table: Dictionary = original.duplicate()
		var as_int: bool = table.get_typed_value_builtin() == TYPE_INT
		var entries: Array = [key] if not key.is_empty() else table.keys()
		for entry: Variant in entries:
			if not table.has(entry) and _only_scales(group):
				continue  # scaling an entry that does not exist leaves it absent
			var base: float = table.get(entry, 0)
			table[entry] = _typed(combine(base, group), as_int)
		copy.set(stat, table)
	elif current is int or current is float:
		var base_value: float = current
		copy.set(stat, _typed(combine(base_value, group), current is int))


static func _only_scales(group: Array[ModifierDef]) -> bool:
	for modifier: ModifierDef in group:
		if modifier.op != ModifierDef.Op.MUL:
			return false
	return true


static func _typed(value: float, as_int: bool) -> Variant:
	if as_int:
		return maxi(roundi(value), 0)
	return maxf(value, 0.0)
