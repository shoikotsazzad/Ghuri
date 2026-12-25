@tool
class_name TailSettings
extends Resource
## What a kite's tail does in flight and how it is drawn (tuning/tails.tres). The table and
## the reasons are in docs/tail-table.md. Lengths are real sizes, like the kite's own: the
## kite is drawn bigger in flight (KiteSettings.visual_scale), but the tail's effect uses its
## real size.
##
## A tail's strength (0-1) is 1 - exp(-drag area / strength_scale). The effects start above
## the paper flap's own strength, so a kite with the flap alone flies as tuned. The wind asks
## for a strength of (base wind - need_zero_wind) / (need_full_wind - need_zero_wind).

enum Verdict { GOOD, SHORT, HEAVY }

@export_group("Drag and weight")
## Drag area of the paper flap, sq m.
@export_range(0.0, 0.05, 0.001) var flap_drag := 0.010
## Drag area of a ribbon, sq m per metre of its length.
@export_range(0.0, 0.05, 0.001) var ribbon_drag_per_m := 0.012
## Drag area of one paper bow, sq m.
@export_range(0.0, 0.05, 0.001) var bow_drag := 0.014
## Drag area of the bow chain's thread, sq m per metre.
@export_range(0.0, 0.01, 0.0005) var thread_drag_per_m := 0.001
## The drag area that gives a strength of 0.63 (strength = 1 - exp(-drag area / this)), sq m.
@export_range(0.005, 0.2, 0.001) var strength_scale := 0.04
## Ribbon weight, kg per metre.
@export_range(0.0, 0.05, 0.001) var ribbon_mass_per_m := 0.008
## One paper bow's weight, kg.
@export_range(0.0, 0.05, 0.001) var bow_mass := 0.005
## The bow chain's thread, kg per metre.
@export_range(0.0, 0.01, 0.0005) var thread_mass_per_m := 0.002

@export_group("Steadiness")
## For each 0.1 of strength above the flap's: steering this much slower (slack and taut).
@export_range(0.0, 0.2, 0.005) var steer_loss_per_tenth := 0.02
## For each 0.1 above the flap's: this much less slack spin.
@export_range(0.0, 0.3, 0.005) var spin_loss_per_tenth := 0.07
## For each 0.1 above the flap's: self-righting this much stronger.
@export_range(0.0, 0.3, 0.005) var self_right_gain_per_tenth := 0.06

@export_group("What the wind needs")
## Base wind at which nothing past the flap is needed (a need of 0), m/s.
@export_range(0.0, 10.0, 0.1) var need_zero_wind := 3.0
## Base wind that needs a full-strength tail (a need of 1), m/s.
@export_range(1.0, 20.0, 0.1) var need_full_wind := 10.0
## Too little tail: a strength more than this under the need.
@export_range(0.0, 0.5, 0.01) var short_margin := 0.15
## How far past the margin the shortfall gives the full wobble.
@export_range(0.05, 1.0, 0.01) var wobble_full_shortfall := 0.4
## The wobble at a full shortfall in a full gust: a roll disturbance, degrees per second.
@export_range(0.0, 400.0, 1.0) var wobble_deg := 120.0
## The share of the wobble between gusts (a full gust gives all of it).
@export_range(0.0, 1.0, 0.01) var wobble_calm_share := 0.33
## How quickly the wobble changes, Hz.
@export_range(0.1, 6.0, 0.1) var wobble_frequency := 1.6
## Too much tail: a strength more than this over the need...
@export_range(0.0, 0.5, 0.01) var heavy_margin := 0.15
## ...in light air: only when the need is under this.
@export_range(0.0, 1.0, 0.01) var heavy_need_below := 0.3
## How far past the margin the excess holds the kite down fully.
@export_range(0.05, 1.0, 0.01) var heavy_full_excess := 0.4
## Lift lost at a full excess: the tail's weight and drag hanging off a kite in light air.
@export_range(0.0, 0.5, 0.01) var heavy_lift_loss := 0.15

@export_group("Message after the launch")
@export var short_text := "Tail too short for this wind: the kite wobbles in the gusts."
@export var heavy_text := "Too much tail for this light wind: it weighs the kite down."
@export var good_text := "The tail suits the wind."
## Seconds the message stays up.
@export_range(1.0, 12.0, 0.5) var message_seconds := 4.5

@export_group("Look")
## The paper flap: its length below the bottom corner, as a fraction of the kite's height.
@export_range(0.05, 0.4, 0.01) var flap_length := 0.17
## The paper flap's width, as a fraction of the kite's width.
@export_range(0.05, 0.5, 0.01) var flap_width := 0.26
## Ribbon width, m.
@export_range(0.01, 0.2, 0.005) var ribbon_width := 0.06
## One paper bow: across the knot, and along the chain, m.
@export var bow_size := Vector2(0.18, 0.10)
## From the flap to the first bow, and between bows, m.
@export_range(0.05, 1.0, 0.01) var bow_spacing := 0.3
## The loop at the end of a bow chain, m.
@export_range(0.0, 0.5, 0.01) var bow_loop := 0.1
## The Festival Star's paper tassels on its side corners, m.
@export_range(0.0, 1.0, 0.01) var tassel_length := 0.3
## How far the tail swings in flight, m per m of its length (drawn only).
@export_range(0.0, 0.5, 0.01) var flutter := 0.12
## Flutter speed, radians per second.
@export_range(0.0, 30.0, 0.1) var flutter_speed := 7.0
## Flutter waves along the tail, radians per metre.
@export_range(0.0, 10.0, 0.1) var flutter_waves := 2.4
## How far the tail trails back behind the sail, m per m (drawn only).
@export_range(0.0, 1.0, 0.01) var trail_back := 0.25


## The tail strength this base wind asks for, 0-1.
func need_for(base_wind: float) -> float:
	return clampf((base_wind - need_zero_wind) / maxf(need_full_wind - need_zero_wind, 0.1), 0.0, 1.0)


## The paper flap's own strength: the effects start above it.
func flap_strength() -> float:
	return strength_of(flap_drag)


## A strength from a drag area.
func strength_of(drag_area: float) -> float:
	return 1.0 - exp(-maxf(drag_area, 0.0) / strength_scale)


## How short of the need a tail is, 0 (enough) to 1 (the full wobble).
func shortfall(strength: float, need: float) -> float:
	return clampf((need - strength - short_margin) / wobble_full_shortfall, 0.0, 1.0)


## How much too much tail it is for light air, 0 (fine) to 1 (held down fully).
func overload(strength: float, need: float) -> float:
	if need >= heavy_need_below:
		return 0.0
	return clampf((strength - need - heavy_margin) / heavy_full_excess, 0.0, 1.0)


## Whether a tail of this strength suits this need.
func verdict(strength: float, need: float) -> Verdict:
	if need - strength > short_margin:
		return Verdict.SHORT
	if need < heavy_need_below and strength - need > heavy_margin:
		return Verdict.HEAVY
	return Verdict.GOOD


## The message after the launch for a verdict.
func text_for(v: Verdict) -> String:
	match v:
		Verdict.SHORT:
			return short_text
		Verdict.HEAVY:
			return heavy_text
	return good_text
