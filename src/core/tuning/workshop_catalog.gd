@tool
class_name WorkshopCatalog
extends Resource
## The kite workshop's choices (tuning/workshop.tres): frame builds and tails, plus paper
## colours taken from the approved colourways of the shop's kites. A build is a Dictionary
## {"frame": id, "paper": kite id or "", "tail": id}, saved under the profile's "workshop"
## key. `apply()` turns a shop kite and a build into the kite that flies.
##
## Every kite starts from the same baseline: its own values. The parts change them by
## percent, and each part that changes anything has one strength and one weakness of the
## same size, so no build beats another on all three values (docs/workshop-balance.md).

## The build with nothing changed.
const STANDARD := {"frame": "", "paper": "", "tail": ""}

## Frame builds of the Classic shape. The first is the standard frame (no change).
@export var frames: Array[WorkshopPart] = []
## Tails. The first is the standard paper flap (no change).
@export var tails: Array[WorkshopPart] = []

@export_group("Shop card")
## How far one percent moves a stat bar on the shop's preview (bars run 0..1).
@export_range(0.0, 0.1, 0.001) var card_stat_per_pct := 0.02


## The frame with this id, else the standard frame.
func frame(id: String) -> WorkshopPart:
	return _find(frames, id)


## The tail with this id, else the paper flap.
func tail(id: String) -> WorkshopPart:
	return _find(tails, id)


## The paper choices after the kite's own colours: every regular kite's colourway, named after
## its kite. A colourway opens with its kite.
func papers(kites: KiteCatalog) -> Array[KiteType]:
	return kites.regular()


## Whether this paper may be used at this XP ("" is the kite's own colours: always).
func paper_open(id: String, kites: KiteCatalog, xp: int) -> bool:
	if id == "":
		return true
	for k in papers(kites):
		if k.id == id:
			return k.is_unlocked(xp)
	return false


## The build with anything unknown or locked put back to standard.
func clean(build: Dictionary, kites: KiteCatalog, xp: int) -> Dictionary:
	var out := STANDARD.duplicate()
	var f := String(build.get("frame", ""))
	var t := String(build.get("tail", ""))
	var p := String(build.get("paper", ""))
	out["frame"] = frame(f).id if frame(f) else ""
	out["tail"] = tail(t).id if tail(t) else ""
	out["paper"] = p if paper_open(p, kites, xp) else ""
	return out


## The handling change of a build, percent: (weight, wind response, cut strength).
func effect(build: Dictionary) -> Vector3i:
	var e := Vector3i.ZERO
	var f := frame(String(build.get("frame", "")))
	var t := tail(String(build.get("tail", "")))
	if f:
		e += f.effect()
	if t:
		e += t.effect()
	return e


## An effect turned so that up is always better: lighter, quicker, sharper.
static func goodness(e: Vector3i) -> Vector3i:
	return Vector3i(-e.x, e.y, e.z)


## True when the build changes nothing (standard frame and flap, the kite's own paper).
func is_standard(build: Dictionary, kites: KiteCatalog, xp: int) -> bool:
	var b := clean(build, kites, xp)
	return (frames.is_empty() or b["frame"] == frames[0].id) \
		and (tails.is_empty() or b["tail"] == tails[0].id) and b["paper"] == ""


## The kite that flies: `base` with the build on it. A standard build gives `base` itself.
## Otherwise a copy, with its own copy of the flight values: mass and inertia scale with the
## weight change, lift and steering with the wind response, and `cut_scale` (which multiplies
## the line's manja sharpness) with the cut strength. The id stays the shop kite's.
func apply(base: KiteType, build: Dictionary, kites: KiteCatalog, xp: int) -> KiteType:
	if base == null or is_standard(build, kites, xp):
		return base
	var b := clean(build, kites, xp)
	var f := frame(b["frame"])
	var t := tail(b["tail"])
	var e := effect(b)
	var k := base.duplicate() as KiteType
	k.built = b
	if base.kite_settings:
		var s := base.kite_settings.duplicate() as KiteSettings
		var heavier := 1.0 + e.x / 100.0
		var quicker := 1.0 + e.y / 100.0
		s.mass *= heavier
		s.inertia *= heavier
		s.lift_slope *= quicker
		s.steer_rate_taut_deg *= quicker
		s.steer_rate_slack_deg *= quicker
		s.roll_response *= quicker
		k.kite_settings = s
	k.cut_scale = base.cut_scale * (1.0 + e.z / 100.0)
	k.weight = clampf(base.weight + e.x * card_stat_per_pct, 0.0, 1.0)
	k.wind_response = clampf(base.wind_response + e.y * card_stat_per_pct, 0.0, 1.0)
	k.cut_strength = clampf(base.cut_strength + e.z * card_stat_per_pct, 0.0, 1.0)
	if f:
		k.stick_color = f.stick_color
		k.stick_width = f.stick_width
		if f.assembly != "":
			k.assembly = f.assembly
	if t:
		k.tail_style = t.tail
		if t.tail_note != "":
			k.tail_note = t.tail_note
	if b["paper"] != "":
		var p := kites.find(b["paper"])
		k.body_color = p.body_color
		k.top_color = p.top_color
		k.tail_color = p.tail_color
		k.second_body_color = p.second_body_color
		k.second_top_color = p.second_top_color
		k.second_tail_color = p.second_tail_color
	return k


## Every build there is (papers left out: they are looks only), for the balance test and doc.
func all_builds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in frames:
		for t in tails:
			out.append({"frame": f.id, "paper": "", "tail": t.id})
	return out


## "Weight +5%, wind response -3%, cut strength +4%": the change in words ("No change" when
## there is none).
static func effect_text(e: Vector3i) -> String:
	var parts: Array[String] = []
	var names := ["Weight", "wind response", "cut strength"]
	for i in 3:
		if e[i] != 0:
			parts.append("%s %+d%%" % [names[i], e[i]])
	if parts.is_empty():
		return "No change"
	var s := ", ".join(parts)
	return s[0].to_upper() + s.substr(1)


static func _find(parts: Array[WorkshopPart], id: String) -> WorkshopPart:
	for p in parts:
		if p and p.id == id:
			return p
	return parts[0] if not parts.is_empty() else null
