class_name LineBag
extends RefCounted
## Draws lines from a pool in a shuffled order: no line comes again until every one has been
## said, and a new round never starts with the line that ended the last.

var lines := PackedStringArray()
var _order: Array[int] = []
var _last := -1
var _rng := RandomNumberGenerator.new()


func _init(pool: PackedStringArray, seed_value := 0) -> void:
	lines = pool
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()


## The next line ("" for an empty pool).
func next() -> String:
	if lines.is_empty():
		return ""
	if _order.is_empty():
		for i in lines.size():
			_order.append(i)
		# Fisher-Yates with our own generator (seeded in tests).
		for i in range(_order.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var t := _order[i]
			_order[i] = _order[j]
			_order[j] = t
		if _order.size() > 1 and _order[0] == _last:
			_order.append(_order.pop_front())
	_last = _order.pop_front()
	return lines[_last]


## Lines still to come before the pool starts again.
func left() -> int:
	return _order.size()
