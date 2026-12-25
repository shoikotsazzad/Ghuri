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


## True for the spool that unlocks after every other one (it needs the most XP, more than any
## other spool: the brass ratchet).
func unlocks_last(s: SpoolType) -> bool:
	for o in spools:
		if o != s and o.xp_required >= s.xp_required:
			return false
	return s != null and spools.size() > 1


## The shop's plain note for the spool that unlocks last, or "" for the others.
func unlock_note(s: SpoolType, progression: ProgressionSettings) -> String:
	if not unlocks_last(s):
		return ""
	return "This spool unlocks last, after every other spool: at level %d (%s XP)." % [
		progression.level_for_xp(s.xp_required), _thousands(s.xp_required)]


static func _thousands(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return t + out
