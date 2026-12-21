@tool
class_name KiteCatalog
extends Resource
## Every kite in the kite shop, in display order (tuning/kites.tres). The first one is the
## starter kite and should need no XP.

@export var kites: Array[KiteType] = []


## The kite with this id, or the starter kite if there is none.
func find(id: String) -> KiteType:
	for k in kites:
		if k and k.id == id:
			return k
	return starter()


## The kites sold all year (no festival kites).
func regular() -> Array[KiteType]:
	return kites.filter(func(k: KiteType) -> bool: return k.festival == "")


func starter() -> KiteType:
	return kites[0] if not kites.is_empty() else null
