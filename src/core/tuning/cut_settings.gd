class_name CutSettings
extends Resource
## Line-vs-line contact and sawing (manja) values.

@export_group("Contact")
## Lines closer than this touch, m.
@export_range(0.01, 2.0, 0.01) var contact_radius := 0.3
## Lines that pass through each other between frames still count as touching if the
## gap was below this, m. Stops fast lines tunnelling.
@export_range(0.1, 10.0, 0.1) var crossing_detect_distance := 1.5
## Touching lines come apart when one lifts off the other (back to its own side)
## by more than this, or the hook slides off a line's end by more than this, m.
@export_range(0.1, 10.0, 0.1) var release_distance := 1.2
## Hooked lines pressed through each other stay hooked (they are pushed back to
## their sides) unless they end up further apart than this, m.
@export_range(0.5, 20.0, 0.1) var hook_break_distance := 4.0
## Gap kept between touching lines (they rest on each other, not through), m.
@export_range(0.0, 0.5, 0.005) var rest_gap := 0.04
## Line near a flyer's hand cannot be cut (it's on the roof, not in the air), m.
@export_range(0.0, 20.0, 0.5) var ignore_near_hand := 4.0

@export_group("Sawing")
## Health lost per second per m/s of sliding, against standard manja, at full tension.
@export_range(0.0, 2.0, 0.005) var base_cut_rate := 0.08
## Crossed lines always rub a little, even when nothing moves, m/s.
@export_range(0.0, 5.0, 0.05) var min_slide_speed := 0.8
## Sliding speed is capped here so one wild frame cannot cut a line, m/s.
@export_range(1.0, 100.0, 0.5) var max_slide_speed := 25.0
## How much moving along its own length protects a line (wear spreads), per m/s.
## This is why pulling (or letting out fast) while crossed wins.
@export_range(0.0, 5.0, 0.05) var wear_spread := 0.8
## How much reeling in counts as moving along the line.
@export_range(0.0, 2.0, 0.05) var pull_spread_weight := 1.0
## How much letting out counts as moving along the line.
@export_range(0.0, 2.0, 0.05) var payout_spread_weight := 0.6
## Tension at which a line is fully exposed to cutting, N. Slack lines are harder to cut.
@export_range(0.1, 50.0, 0.1) var tension_reference := 8.0
## Damage multiplier for a completely slack line.
@export_range(0.0, 1.0, 0.01) var slack_cut_factor := 0.3
## Random variation of damage per frame (0.15 = +/-15%).
@export_range(0.0, 1.0, 0.01) var randomness := 0.15

@export_group("Effects")
## Time scale during the cut moment (1 = no slow motion).
@export_range(0.05, 1.0, 0.01) var cut_slowmo_scale := 0.35
## Real seconds of slow motion after a cut.
@export_range(0.0, 3.0, 0.05) var cut_slowmo_seconds := 0.45
## Sparks per second at full sawing intensity.
@export_range(0.0, 400.0, 1.0) var spark_rate := 90.0
## Volume of the sawing sound at full intensity, dB.
@export_range(-60.0, 12.0, 0.5) var saw_volume_db := -6.0
## Volume of the snap when a line breaks, dB.
@export_range(-60.0, 12.0, 0.5) var snap_volume_db := 0.0
