@tool
class_name WorkshopPart
extends Resource
## One choice in the kite workshop (tuning/workshop.tres): a frame build or a tail. A frame
## changes the kite's weight, wind response and cut strength by a few percent, with one
## strength and one weakness of the same size, so no frame is better than another on all three
## (see docs/workshop-balance.md). A tail has real physics instead (KiteTail, TailSettings):
## the wind decides whether it helps.

## MATCHED: the tail that suits the day's wind (the standard). FLAP: the paper flap alone.
## RIBBONS and BOW_CHAIN: below the flap, with a count (and length) picked in the workshop.
## NONE: no tail at all (only kites that may drop their flap).
enum Tail { MATCHED, FLAP, RIBBONS, BOW_CHAIN, NONE }

## Saved in the profile's "workshop" key. Keep it stable once released.
@export var id := ""
## Name on the option button (English).
@export var display_name := ""
## One short line under the row when this part is chosen.
@export var description := ""

@export_group("Handling (percent, frames only)")
## Weight change, percent: mass and turning inertia. Up is heavier (worse: slower to climb
## and turn).
@export_range(-10, 10, 1) var weight_pct := 0
## Wind response change, percent: lift and steering rates. Up is quicker (better).
@export_range(-10, 10, 1) var wind_pct := 0
## Cut strength change, percent: how hard your line wears the other line. Up is better.
@export_range(-10, 10, 1) var cut_pct := 0

@export_group("Look")
## Frames: the colour of the spine and bow.
@export var stick_color := Color(0.33, 0.22, 0.12)
## Frames: stick thickness as a multiple of the Classic's.
@export_range(0.5, 2.5, 0.05) var stick_width := 1.0
## Frames: how the kite is put together, for the gear check. Empty: the kite's own.
@export var assembly := ""
## Tails: which tail it is.
@export var tail := Tail.MATCHED
## Tails: the count and length it starts at when picked (ribbons: count and metres each; bow
## chain: bows).
@export var start_count := 0
@export_range(0.0, 4.0, 0.5) var start_length := 0.0


## The change as a vector (weight, wind response, cut strength), percent.
func effect() -> Vector3i:
	return Vector3i(weight_pct, wind_pct, cut_pct)
