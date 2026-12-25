@tool
class_name WorkshopPart
extends Resource
## One choice in the kite workshop (tuning/workshop.tres): a frame build or a tail. Each
## changes the kite's weight, wind response and cut strength by a few percent. Every part
## that changes anything has one strength and one weakness of the same size, so no build is
## better than another on all three (see docs/workshop-balance.md).

enum Tail { FLAP, RIBBONS, BOW_CHAIN }

## Saved in the profile's "workshop" key. Keep it stable once released.
@export var id := ""
## Name on the option button (English).
@export var display_name := ""
## One short line under the row when this part is chosen.
@export var description := ""

@export_group("Handling (percent)")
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
## Tails: which tail is drawn.
@export var tail := Tail.FLAP
## Tails: the gear check's tail line. Empty: the tail is matched to the wind as before.
@export var tail_note := ""


## The change as a vector (weight, wind response, cut strength), percent.
func effect() -> Vector3i:
	return Vector3i(weight_pct, wind_pct, cut_pct)
