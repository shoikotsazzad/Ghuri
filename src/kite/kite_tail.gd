@tool
class_name KiteTail
extends Resource
## A tail tied to a kite's bottom corner: the paper flap (every kite but the Night Hawk keeps
## it), and below it ribbons or a bow chain, at most one of the two. Sizes are real. What a
## tail does in flight is in TailSettings (tuning/tails.tres); which tails each kite may carry
## is on its KiteType (docs/tail-table.md).

enum Style { FLAP, RIBBONS, BOW_CHAIN }

## What hangs below the flap: nothing (the flap alone), ribbons or a bow chain.
@export var style := Style.FLAP
## The paper flap is on. Only the Night Hawk may fly without it.
@export var flap := true
## Ribbons: how many (1-2). Bow chain: how many bows (3-7).
@export_range(0, 9) var count := 0
## Ribbons: each one's length, m (a pair is always the same length).
@export_range(0.0, 4.0, 0.05) var length := 0.0
## The ribbons' or bows' colour. Transparent: the kite's trim colour.
@export var color := Color(0, 0, 0, 0)


static func make(s: Style, n := 0, metres := 0.0, with_flap := true) -> KiteTail:
	var t := KiteTail.new()
	t.style = s
	t.count = n if s != Style.FLAP else 0
	t.length = metres if s == Style.RIBBONS else 0.0
	t.flap = with_flap
	return t


## The paper flap alone.
static func flap_only() -> KiteTail:
	return make(Style.FLAP)


## No tail at all (the Night Hawk only).
static func none() -> KiteTail:
	return make(Style.FLAP, 0, 0.0, false)


## The bow chain's length: the first bow one spacing below the flap, one spacing per bow after
## it, and the loop at the end, m. 0 for other tails.
func chain_length(ts: TailSettings) -> float:
	if style != Style.BOW_CHAIN or count <= 0:
		return 0.0
	return ts.bow_spacing * count + ts.bow_loop


## The drag area the tail adds, sq m.
func drag_area(ts: TailSettings) -> float:
	var a := ts.flap_drag if flap else 0.0
	match style:
		Style.RIBBONS:
			a += count * length * ts.ribbon_drag_per_m
		Style.BOW_CHAIN:
			a += count * ts.bow_drag + chain_length(ts) * ts.thread_drag_per_m
	return a


## The weight it adds to the kite, kg (the paper flap is part of the kite's own).
func mass(ts: TailSettings) -> float:
	match style:
		Style.RIBBONS:
			return count * length * ts.ribbon_mass_per_m
		Style.BOW_CHAIN:
			return count * ts.bow_mass + chain_length(ts) * ts.thread_mass_per_m
	return 0.0


## How much it steadies the kite, 0-1.
func strength(ts: TailSettings) -> float:
	return ts.strength_of(drag_area(ts))


## How far it hangs below the bottom corner, m (the flap included).
func drop(ts: TailSettings, kite_height: float) -> float:
	var flap_drop := ts.flap_length * kite_height if flap else 0.0
	match style:
		Style.RIBBONS:
			return maxf(flap_drop, 0.06 * kite_height + length)
		Style.BOW_CHAIN:
			return maxf(flap_drop, 0.06 * kite_height + chain_length(ts))
	return flap_drop


## True when both tails are the same.
func same_as(other: KiteTail) -> bool:
	return other != null and style == other.style and flap == other.flap and count == other.count \
		and is_equal_approx(length, other.length)


## In words, for the gear check and the workshop ("one 1.5 m ribbon", "a chain of 5 bows").
func describe() -> String:
	match style:
		Style.RIBBONS:
			var each := _metres(length)
			if count == 1:
				return "one %s m ribbon" % each
			return "%s %s m ribbons" % [_count_word(count), each]
		Style.BOW_CHAIN:
			return "a chain of %d bows" % count
	return "the paper flap" if flap else "no tail"


static func _metres(m: float) -> String:
	return ("%.1f" % m) if absf(m * 10.0 - roundf(m * 10.0)) < 0.01 else ("%.2f" % m)


static func _count_word(n: int) -> String:
	var words := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
	return words[n] if n >= 0 and n < words.size() else str(n)
