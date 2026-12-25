@tool
class_name WorkshopCatalog
extends Resource
## The kite workshop's choices (tuning/workshop.tres): frame builds and tails, plus the paper:
## one of the kite's own colourways. A build is a Dictionary {"frame": id, "paper": "" or the
## colourway's number ("1", "2"), "tail": id, "tail_count": n, "tail_length": metres}, saved
## under the profile's "workshop" key. `apply()` turns a shop kite and a build into the kite
## that flies.
##
## Every kite starts from its own values. A frame changes them by percent, with one strength
## and one weakness of the same size, so no frame beats another on all three values
## (docs/workshop-balance.md). A tail has real physics instead (KiteTail, TailSettings): it
## steadies the kite and slows its turns, and the wind decides whether that helps. The
## standard tail is the one matched to the day's wind.

## The build with nothing changed.
const STANDARD := {"frame": "", "paper": "", "tail": "", "tail_count": 0, "tail_length": 0.0}
const TAILS: TailSettings = preload("res://tuning/tails.tres")
## The most colourways a kite has (the paper row's numbers run 1 to this minus one).
const MAX_VARIANTS := 3

## Frame builds of the Classic shape. The first is the standard frame (no change).
@export var frames: Array[WorkshopPart] = []
## Tails. The first is the standard: matched to the wind.
@export var tails: Array[WorkshopPart] = []

@export_group("Shop card")
## How far one percent moves a stat bar on the shop's preview (bars run 0..1).
@export_range(0.0, 0.1, 0.001) var card_stat_per_pct := 0.02


## The frame with this id, else the standard frame.
func frame(id: String) -> WorkshopPart:
	return _find(frames, id)


## The tail with this id, else the standard (matched to the wind).
func tail(id: String) -> WorkshopPart:
	return _find(tails, id)


## The paper choices for a kite: its colourways, its own first.
func papers(k: KiteType) -> Array[KiteVariant]:
	var out: Array[KiteVariant] = []
	if k:
		out.assign(k.variants)
	return out


## Whether a paper choice is one this kite has ("" is its own colours: always).
func paper_open(id: String, k: KiteType = null) -> bool:
	if id == "":
		return true
	if not id.is_valid_int():
		return false
	var i := id.to_int()
	var count := k.variants.size() if k else MAX_VARIANTS
	return i >= 1 and i < count


## Whether a kite can carry this tail part at all (a bow chain on the Twin Eyes can't).
func tail_open(id: String, k: KiteType) -> bool:
	var t := tail(id)
	if t == null or k == null:
		return true
	match t.tail:
		WorkshopPart.Tail.RIBBONS:
			return k.allows(KiteTail.Style.RIBBONS)
		WorkshopPart.Tail.BOW_CHAIN:
			return k.allows(KiteTail.Style.BOW_CHAIN)
		WorkshopPart.Tail.NONE:
			return k.flap_optional
	return true


## The build with anything unknown put back to standard. Counts and lengths are kept for the
## kite to fit to its own ranges (KiteType.fit_tail) when it is applied.
func clean(build: Dictionary, _kites: KiteCatalog = null, _xp := 0) -> Dictionary:
	var out := STANDARD.duplicate()
	var f := String(build.get("frame", ""))
	var t := String(build.get("tail", ""))
	var p := String(build.get("paper", ""))
	out["frame"] = frame(f).id if frame(f) else ""
	var part := tail(t)
	out["tail"] = part.id if part else ""
	out["paper"] = p if paper_open(p) else ""
	if part and (part.tail == WorkshopPart.Tail.RIBBONS or part.tail == WorkshopPart.Tail.BOW_CHAIN):
		var nv: Variant = build.get("tail_count", 0)
		var mv: Variant = build.get("tail_length", 0.0)
		var n := int(nv) if nv is int or nv is float else 0
		var m := float(mv) if mv is int or mv is float else 0.0
		out["tail_count"] = clampi(n if n > 0 else part.start_count, 1, 9)
		out["tail_length"] = clampf(m if m > 0.0 else part.start_length, 0.0, 4.0) \
			if part.tail == WorkshopPart.Tail.RIBBONS else 0.0
	return out


## The tail a build ties on this kite, fitted to its ranges. Null: the standard (matched to
## the wind, or the kite's own tail).
func tail_of(build: Dictionary, k: KiteType) -> KiteTail:
	var b := clean(build)
	var part := tail(b["tail"])
	if part == null or k == null:
		return null
	var t: KiteTail
	match part.tail:
		WorkshopPart.Tail.FLAP:
			t = KiteTail.flap_only()
		WorkshopPart.Tail.RIBBONS:
			t = KiteTail.make(KiteTail.Style.RIBBONS, int(b["tail_count"]), float(b["tail_length"]))
		WorkshopPart.Tail.BOW_CHAIN:
			t = KiteTail.make(KiteTail.Style.BOW_CHAIN, int(b["tail_count"]))
		WorkshopPart.Tail.NONE:
			t = KiteTail.none() if k.flap_optional else KiteTail.flap_only()
		_:
			return null
	if not tail_open(part.id, k):
		return null
	return k.fit_tail(t)


## What a tail does to a kite, as percent changes for the shop's effect line: its weight
## against the kite's, and how much slower it turns (strength above the flap's). Its
## steadiness is the other side of the trade, and the wind decides which matters.
static func tail_effect(k: KiteType, t: KiteTail) -> Vector3i:
	if t == null or k == null or k.kite_settings == null:
		return Vector3i.ZERO
	var rel := maxf(t.strength(TAILS) - TAILS.flap_strength(), 0.0)
	var weight := roundi(100.0 * t.mass(TAILS) / maxf(k.kite_settings.mass, 0.01))
	var quick := -roundi(100.0 * TAILS.steer_loss_per_tenth * rel * 10.0)
	return Vector3i(weight, quick, 0)


## The handling change of a build, percent: (weight, wind response, cut strength). With a kite,
## a hand-picked tail's change is added (tail_effect).
func effect(build: Dictionary, k: KiteType = null) -> Vector3i:
	var e := Vector3i.ZERO
	var f := frame(String(build.get("frame", "")))
	if f:
		e += f.effect()
	if k:
		e += tail_effect(k, tail_of(build, k))
	return e


## An effect turned so that up is always better: lighter, quicker, sharper.
static func goodness(e: Vector3i) -> Vector3i:
	return Vector3i(-e.x, e.y, e.z)


## True when the build changes nothing (the standard frame, the matched tail, the kite's own
## colours).
func is_standard(build: Dictionary, _kites: KiteCatalog = null, _xp := 0) -> bool:
	var b := clean(build)
	return (frames.is_empty() or b["frame"] == frames[0].id) \
		and (tails.is_empty() or b["tail"] == tails[0].id) and b["paper"] == ""


## The kite that flies: `base` with the build on it. A standard build gives `base` itself.
## Otherwise a copy, with its own copy of the flight values: mass and inertia scale with the
## frame's weight change, lift and steering with its wind response, and `cut_scale` (which
## multiplies the line's manja sharpness) with its cut strength. A hand-picked tail goes on as
## `tail_choice` (its physics are the kite's, Kite.set_tail), the paper as `variant_index`.
## The id stays the shop kite's.
func apply(base: KiteType, build: Dictionary, _kites: KiteCatalog = null, _xp := 0) -> KiteType:
	if base == null or is_standard(build):
		return base
	var b := clean(build)
	var f := frame(b["frame"])
	var fe := f.effect() if f else Vector3i.ZERO
	var k := base.duplicate() as KiteType
	k.built = b
	if base.kite_settings:
		var s := base.kite_settings.duplicate() as KiteSettings
		var heavier := 1.0 + fe.x / 100.0
		var quicker := 1.0 + fe.y / 100.0
		s.mass *= heavier
		s.inertia *= heavier
		s.lift_slope *= quicker
		s.steer_rate_taut_deg *= quicker
		s.steer_rate_slack_deg *= quicker
		s.roll_response *= quicker
		k.kite_settings = s
	k.cut_scale = base.cut_scale * (1.0 + fe.z / 100.0)
	k.tail_choice = tail_of(b, base)
	var e := fe + tail_effect(base, k.tail_choice)
	k.weight = clampf(base.weight + e.x * card_stat_per_pct, 0.0, 1.0)
	k.wind_response = clampf(base.wind_response + e.y * card_stat_per_pct, 0.0, 1.0)
	k.cut_strength = clampf(base.cut_strength + e.z * card_stat_per_pct, 0.0, 1.0)
	if f:
		k.stick_color = f.stick_color
		k.stick_width = f.stick_width
		if f.assembly != "":
			k.assembly = f.assembly
	if b["paper"] != "" and paper_open(b["paper"], base):
		k.variant_index = String(b["paper"]).to_int()
	return k


## Every frame there is with the standard tail and paper, for the balance test and doc (tails
## have physics, not percent changes; papers are looks only).
func all_builds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for f in frames:
		var b := STANDARD.duplicate()
		b["frame"] = f.id
		out.append(b)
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
