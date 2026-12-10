@tool
class_name SpoolCatalog
extends Resource
## Every spool in the kite shop, in shop order. The first one is the starter.

@export var spools: Array[SpoolType] = []


## The spool with this id, or the starter if there is none.
func find(id: String) -> SpoolType:
	for s in spools:
		if s.id == id:
			return s
	return starter()


func starter() -> SpoolType:
	return spools[0] if not spools.is_empty() else null
