@tool
class_name KiteType
extends Resource
## One kite the player can choose: its name, paper colours, the XP that unlocks it, the
## physics it flies with and the stats shown on its card in the kite shop.

## Saved in the profile to remember the choice. Keep it stable once released.
@export var id := "classic"
## Name on the card (English).
@export var display_name := "Classic Fighter"
## One or two lines for the large preview.
@export_multiline var description := ""
## Flight physics: the kite's own handling file. The Classic Fighter uses tuning/kite.tres (the
## reference), every other kite tuning/kite_<id>.tres (docs/handling-table.md; the festival
## kites' files hold the provisional values).
@export var kite_settings: KiteSettings
## Total XP needed to unlock it. 0 = unlocked from the start.
@export_range(0, 100000, 10) var xp_required := 0
## Rarity frame on its shop card (looks only).
@export_enum("Common", "Rare", "Epic", "Legendary") var tier := 0

## A festival's kite: the festival's id (tuning/festivals.tres). It is unlocked for everyone
## while that festival is on, needs no XP, and is locked for the rest of the year.
@export var festival := ""

@export_group("Assembly")
## How it's put together, for the gear check ("spine and bow tied in, paper tight").
@export var assembly := "spine and bow tied in, paper tight"
## Its own tail, for the gear check. Empty: the tail is matched to the wind.
@export var tail_note := ""

@export_group("Model and colours")
## Which model it is built as (KiteModel.Model): its shape and its own marks.
@export_enum("Classic Fighter", "Twin Eyes", "Four Colours", "Green Corners", "Festival Star",
	"Night Hawk") var model := 0
## Its colourways: the first is its own colours, the rest are picked in the workshop's paper
## row. Player 2 flying the same kite in the same colours gets the next one.
@export var variants: Array[KiteVariant] = []
## How much its paper glows when the sun shines through it (thin paper more, matt less).
@export_range(0.0, 1.5, 0.05) var paper_glow := 0.7

@export_group("Tail")
## Only the Night Hawk: it may fly without its paper flap.
@export var flap_optional := false
## How many ribbons it may carry (min, max; 0, 0: none) ...
@export var ribbon_count := Vector2i(1, 2)
## ... and how long each may be, m.
@export var ribbon_length := Vector2(1.0, 2.5)
## How many bows its bow chain may have (min, max; 0, 0: no bow chain).
@export var bow_count := Vector2i(3, 5)
## Its own standard tail (the Winter Heavyweight's long white one). Empty: matched to the
## wind at the gear check.
@export var own_tail: KiteTail

@export_group("Card stats")
## Shown on the card, 0..1: how heavy it feels. Heavier = steadier, slower to turn.
@export_range(0.0, 1.0, 0.01) var weight := 0.5
## Shown on the card, 0..1: how quickly it answers the wind and your pulls.
@export_range(0.0, 1.0, 0.01) var wind_response := 0.5
## Shown on the card, 0..1: how hard it bites when the lines cross.
@export_range(0.0, 1.0, 0.01) var cut_strength := 0.5


## The festival going on now ("": none). Set by the Festivals autoload.
static var open_festival := ""

# Set by the kite workshop on the copy it makes (WorkshopCatalog.apply); a shop kite keeps
# these defaults.
## The workshop build on this kite ({} on a shop kite).
var built := {}
## Multiplies the line's manja sharpness (the build's cut strength).
var cut_scale := 1.0
## The colourway in use (an index into `variants`).
var variant_index := 0
## A tail picked by hand in the workshop (null: the standard, matched to the wind or its own).
var tail_choice: KiteTail
## Spine and bow colour, and thickness as a multiple of the standard frame's.
var stick_color := Color("c9a86a")
var stick_width := 1.0

## The colourway's paper colours (read only).
var body_color: Color:
	get:
		return variant().body_color
var top_color: Color:
	get:
		return variant().top_color
var tail_color: Color:
	get:
		return variant().tail_color


func is_unlocked(total_xp: int) -> bool:
	if festival != "":
		return festival == open_festival
	return total_xp >= xp_required


## The colourway in use, or (`second`) the one after it: player 2's when both players fly the
## same kite in the same colours.
func variant(second := false) -> KiteVariant:
	if variants.is_empty():
		return _fallback_variant()
	var i := posmod(variant_index + (1 if second else 0), variants.size())
	return variants[i] if variants[i] else _fallback_variant()


## True when two kites would look alike: the same kite in the same colourway.
static func same_colours(a: KiteType, b: KiteType) -> bool:
	return a != null and b != null and a.id == b.id and a.variant_index == b.variant_index


## Paper colours [body, top, tail] of the colourway in use (or the next one).
func colours(second := false) -> Array[Color]:
	var v := variant(second)
	return [v.body_color, v.top_color, v.tail_color]


static var _fallback: KiteVariant

static func _fallback_variant() -> KiteVariant:
	if _fallback == null:
		_fallback = KiteVariant.new()
	return _fallback


# --- Tails ---------------------------------------------------------------------------

## Whether it may carry this style below its flap.
func allows(style: KiteTail.Style) -> bool:
	match style:
		KiteTail.Style.RIBBONS:
			return ribbon_count.y > 0
		KiteTail.Style.BOW_CHAIN:
			return bow_count.y > 0
	return true


## A tail put back inside this kite's ranges: a style it can't carry becomes the flap alone,
## counts and lengths are clamped (lengths to the nearest 0.5 m), and the flap stays on unless
## the kite may drop it.
func fit_tail(t: KiteTail) -> KiteTail:
	if t == null:
		return null
	var out := t.duplicate() as KiteTail
	if not flap_optional:
		out.flap = true
	if not allows(out.style):
		out.style = KiteTail.Style.FLAP
	match out.style:
		KiteTail.Style.RIBBONS:
			out.count = clampi(out.count, maxi(ribbon_count.x, 1), ribbon_count.y)
			out.length = clampf(snappedf(out.length, 0.5), ribbon_length.x, ribbon_length.y)
		KiteTail.Style.BOW_CHAIN:
			out.count = clampi(out.count, maxi(bow_count.x, 1), bow_count.y)
			out.length = 0.0
		_:
			out.count = 0
			out.length = 0.0
	return out


## Every tail this kite may carry with its flap on, fewest parts first: the flap alone, the
## ribbons (one, then two; lengths in 0.5 m steps), the bow chains.
func tail_options() -> Array[KiteTail]:
	var out: Array[KiteTail] = [KiteTail.flap_only()]
	if allows(KiteTail.Style.RIBBONS):
		for n in range(maxi(ribbon_count.x, 1), ribbon_count.y + 1):
			var m := ribbon_length.x
			while m <= ribbon_length.y + 0.001:
				out.append(KiteTail.make(KiteTail.Style.RIBBONS, n, m))
				m += 0.5
	if allows(KiteTail.Style.BOW_CHAIN):
		for n in range(maxi(bow_count.x, 1), bow_count.y + 1):
			out.append(KiteTail.make(KiteTail.Style.BOW_CHAIN, n))
	return out


## The tail that suits a need best (the nearest strength; a tie goes to fewer parts).
func matched_tail(need: float, ts: TailSettings) -> KiteTail:
	var best: KiteTail = null
	var gap := INF
	for t in tail_options():
		var g := absf(t.strength(ts) - need)
		if g < gap - 0.005:
			gap = g
			best = t
	return best


## The tail it flies with today: the hand-picked one, else its own, else the matched one.
func flight_tail(need: float, ts: TailSettings) -> KiteTail:
	if tail_choice:
		return fit_tail(tail_choice)
	if own_tail:
		return fit_tail(own_tail)
	return matched_tail(need, ts)


## The tail shown in the shop, where there is no wind: the hand-picked one, its own, or the
## flap alone.
func shown_tail() -> KiteTail:
	if tail_choice:
		return fit_tail(tail_choice)
	if own_tail:
		return fit_tail(own_tail)
	return KiteTail.flap_only()
