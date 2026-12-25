class_name KiteAssembly
extends RefCounted
## A kite put together part by part before the launch, in order: the spine, the bow tied
## across it, the bridle tied where they cross, the flying line knotted to the bridle, and
## the tail last. A part goes on only after the one before it, and only the last one on can
## come off again. The launch needs every part, in order (launch_block). Each Flyer has one;
## the gear check takes it apart at the spot and the player puts it together again.
## A new one starts complete (restarts, the AI and autopilot runs skip the gear check).

const PARTS: Array[String] = ["spine", "bow", "bridle", "line", "tail"]
## How the messages name each part.
const NAMES := {"spine": "spine", "bow": "bow", "bridle": "bridle", "line": "flying line", "tail": "tail"}
## Why a part can't go on while this one is still missing (the order is wrong).
const FIRST := {
	"spine": "Wrong order: the spine goes on first. Everything else is tied to it.",
	"bow": "Wrong order: fit the bow first. It is tied across the spine.",
	"bridle": "Wrong order: tie the bridle first. The flying line is knotted to it.",
	"line": "Wrong order: tie the flying line first. The tail goes on last.",
}
const NO_BRIDLE := "No bridle: the kite can't fly without one. Tie the bridle on before the launch."
const OUT_OF_ORDER := "Wrong order: take the kite apart and fit spine, bow, bridle, flying line, then tail."

## The parts on the kite, in the order they went on.
var fitted: Array[String] = []


func _init(complete := true) -> void:
	if complete:
		fitted = PARTS.duplicate()


## Takes every part off (the gear check starts from here).
func clear() -> void:
	fitted.clear()


func has(part: String) -> bool:
	return fitted.has(part)


func is_complete() -> bool:
	return launch_block() == ""


## The first part not on yet ("" when every part is).
func next_part() -> String:
	for p in PARTS:
		if not has(p):
			return p
	return ""


## The part that came off last could come off now ("" when none is on).
func last_part() -> String:
	return fitted[fitted.size() - 1] if not fitted.is_empty() else ""


## Puts `part` on: "" when it goes on (or is already on), else why not.
func fit(part: String) -> String:
	if not PARTS.has(part):
		return "There is no %s on this kite." % part
	if has(part):
		return ""
	for p in PARTS.slice(0, PARTS.find(part)):
		if not has(p):
			return FIRST[p]
	fitted.append(part)
	return ""


## Takes `part` off: "" when it comes off (or wasn't on), else why not.
func remove(part: String) -> String:
	if not has(part):
		return ""
	var last := last_part()
	if part != last:
		return "Take the %s off first: it went on after the %s." % [NAMES[last], NAMES[part]]
	fitted.pop_back()
	return ""


## Why the kite can't be launched yet ("" when it can): the bridle missing, the parts on in
## the wrong order, or a part still missing.
func launch_block() -> String:
	if not has("bridle"):
		return NO_BRIDLE
	for i in fitted.size():
		if i >= PARTS.size() or fitted[i] != PARTS[i]:
			return OUT_OF_ORDER
	var missing := next_part()
	if missing != "":
		return "Not ready to launch: the %s isn't on yet." % NAMES[missing]
	return ""
