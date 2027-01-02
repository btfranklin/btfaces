extends RefCounted
## Caller-owned LRU of immutable portrait meshes. Live portraits retain
## their own references and private material overrides across eviction.

var capacity: int:
	get: return _capacity
var hits := 0
var misses := 0
var _capacity: int
var _entries := {}


func _init(limit: int = 16) -> void:
	_capacity = maxi(1, limit)


func size() -> int:
	return _entries.size()


func clear() -> void:
	_entries.clear()


func evict_oldest() -> void:
	if not _entries.is_empty():
		_entries.erase(_entries.keys()[0])


func _find(key: String) -> Dictionary:
	if not _entries.has(key):
		misses += 1
		return {}
	var entry: Dictionary = _entries[key]
	_entries.erase(key)
	_entries[key] = entry
	hits += 1
	return entry


# A different resolution can still supply the fitted points, measurements
# and hair guides. Borrowing them does not count as a mesh hit or touch LRU.
func _anatomy(key: String) -> Dictionary:
	for level in 4:
		var entry: Dictionary = _entries.get(key + str(level), {})
		if entry:
			return entry
	return {}


func _store(key: String, entry: Dictionary) -> void:
	_entries.erase(key)
	if size() == _capacity:
		evict_oldest()
	_entries[key] = entry
