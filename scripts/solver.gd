extends RefCounted
## Exact shortest-path solver for Foldmark.

const Rules = preload("res://scripts/rules.gd")

var _cache: Dictionary = {}


func _key(state: Array, holes: Array) -> String:
	return str(state) + "|" + str(holes)


func min_steps(state: Array, holes: Array) -> Dictionary:
	var key: String = _key(state, holes)
	if _cache.has(key):
		return _cache[key]
	if Rules.solved(state, holes):
		var base := {"steps": 0, "ways": 1}
		_cache[key] = base
		return base
	var best := -1
	var ways := 0
	for m in Rules.legal_moves(state):
		var nxt: Array = Rules.fold(state, String(m[0]), int(m[1]))
		if nxt.is_empty():
			continue
		var sub: Dictionary = min_steps(nxt, holes)
		if int(sub["steps"]) < 0:
			continue
		var cand: int = int(sub["steps"]) + 1
		if best < 0 or cand < best:
			best = cand
			ways = int(sub["ways"])
		elif cand == best:
			ways += int(sub["ways"])
	var res := {"steps": best, "ways": ways}
	_cache[key] = res
	return res


func best_move(state: Array, holes: Array) -> Array:
	if Rules.solved(state, holes):
		return []
	var root: Dictionary = min_steps(state, holes)
	if int(root["steps"]) < 0:
		return []
	for m in Rules.legal_moves(state):
		var nxt: Array = Rules.fold(state, String(m[0]), int(m[1]))
		if nxt.is_empty():
			continue
		var sub: Dictionary = min_steps(nxt, holes)
		if int(sub["steps"]) < 0:
			continue
		if int(sub["steps"]) + 1 == int(root["steps"]):
			return [String(m[0]), int(m[1])]
	return []


func clear_cache() -> void:
	_cache.clear()