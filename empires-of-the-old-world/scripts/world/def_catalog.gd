class_name DefCatalog
extends RefCounted
## Ordered, indexed collection of defs (Resources with an `id`) loaded from a
## res:// directory. Order is by id, so indices are stable for a given data set;
## persisted state always stores ids, never indices.
## (Minimal precursor of the DataRegistry planned for F0.3.)

var _defs: Array[Resource] = []
var _index_by_id: Dictionary[StringName, int] = {}


## Loads every resource in `directory` (handles exported/remapped files).
static func load_directory(directory: String) -> DefCatalog:
	var defs: Array[Resource] = []
	for file_name: String in ResourceLoader.list_directory(directory):
		if file_name.ends_with("/"):
			continue
		var resource: Resource = ResourceLoader.load(directory.path_join(file_name))
		if resource != null:
			defs.append(resource)
	return from_defs(defs)


## Loads and merges several directories into one catalog (ids must stay unique).
static func load_directories(directories: PackedStringArray) -> DefCatalog:
	var defs: Array[Resource] = []
	for directory: String in directories:
		defs.append_array(load_directory(directory)._defs)
	return from_defs(defs)


static func from_defs(defs: Array[Resource]) -> DefCatalog:
	var catalog: DefCatalog = DefCatalog.new()
	var sorted: Array[Resource] = defs.duplicate()
	sorted.sort_custom(func(a: Resource, b: Resource) -> bool: return str(a.get(&"id")) < str(b.get(&"id")))
	for def: Resource in sorted:
		var def_id: StringName = def.get(&"id")
		assert(not def_id.is_empty(), "def without id: %s" % def.resource_path)
		assert(not catalog._index_by_id.has(def_id), "duplicate def id %s" % def_id)
		catalog._index_by_id[def_id] = catalog._defs.size()
		catalog._defs.append(def)
	return catalog


func size() -> int:
	return _defs.size()


func has_id(def_id: StringName) -> bool:
	return _index_by_id.has(def_id)


## Index of `def_id`, or -1.
func index_of(def_id: StringName) -> int:
	return _index_by_id.get(def_id, -1)


func get_at(index: int) -> Resource:
	return _defs[index] if index >= 0 and index < _defs.size() else null


func get_by_id(def_id: StringName) -> Resource:
	return get_at(index_of(def_id))


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for def: Resource in _defs:
		var def_id: StringName = def.get(&"id")
		result.append(def_id)
	return result
