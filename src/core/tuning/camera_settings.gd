class_name CameraSettings
extends Resource
## Over-the-shoulder camera that stays behind the player and frames both kites.

@export_group("Placement")
## Distance behind the player's hand (upwind), m.
@export_range(0.0, 30.0, 0.1) var back_distance := 9.0
## Height above the player's hand, m.
@export_range(-2.0, 20.0, 0.1) var height := 3.2
## Sideways offset to the right of the player, m.
@export_range(-10.0, 10.0, 0.1) var side_offset := 1.8
## How quickly the camera position follows, 1/s.
@export_range(0.1, 20.0, 0.1) var position_smoothing := 3.0

@export_group("Framing")
## How quickly the view turns toward its target, 1/s.
@export_range(0.1, 20.0, 0.1) var look_smoothing := 2.5
## 0 = look at your own kite, 1 = look halfway to the rival kite.
@export_range(0.0, 1.0, 0.01) var rival_bias := 0.45
## Where the view points between your hand (0) and the kites (1). Keeps you in frame.
@export_range(0.0, 1.0, 0.01) var kite_weight := 0.62
## Where to look when no kite is up: distance downwind and height, m.
@export var idle_look_offset := Vector2(35.0, 22.0)
## Vertical field of view limits, degrees.
@export_range(20.0, 120.0, 1.0) var min_fov := 56.0
@export_range(20.0, 120.0, 1.0) var max_fov := 86.0
## Extra room around the kites when choosing the field of view (1 = tight).
@export_range(1.0, 3.0, 0.01) var fov_margin := 1.1
## How quickly the field of view changes, 1/s.
@export_range(0.1, 20.0, 0.1) var fov_smoothing := 1.5

@export_group("Shake")
## Shake strength when a line is cut, m.
@export_range(0.0, 2.0, 0.01) var cut_shake := 0.18
## Camera shake when your kite crashes.
@export_range(0.0, 2.0, 0.01) var crash_shake := 0.12
## How quickly shake fades, 1/s.
@export_range(0.1, 20.0, 0.1) var shake_decay := 3.5

@export_group("Walk to the spot")
## The camera walks ahead of the player, looking back at them: this far ahead, m ...
@export_range(0.5, 10.0, 0.1) var walk_lead := 4.0
## ... this far to their right (negative: left, away from the carried kite), m ...
@export_range(-5.0, 5.0, 0.05) var walk_side := -0.9
## ... and this high above their feet, m.
@export_range(0.0, 5.0, 0.05) var walk_height := 1.6
## Where it looks: this high above the player's feet, m.
@export_range(0.0, 3.0, 0.05) var walk_look_height := 1.05
## Vertical field of view on the walk, degrees.
@export_range(20.0, 90.0, 1.0) var walk_fov := 48.0
## How quickly the walking camera follows, 1/s.
@export_range(0.1, 20.0, 0.1) var walk_smoothing := 3.5
## Over this last stretch of the walk the camera eases into the gear check view, m.
@export_range(0.1, 20.0, 0.1) var walk_settle_distance := 3.5

@export_group("Gear check")
## Camera position for the gear check in the player's frame (x right, y up, -z forward), m:
## to their right and a little in front (inside the rooftop's parapet).
@export var gear_offset := Vector3(2.55, 1.9, -1.95)
## Where it looks in the player's frame, m: between the player and the kite on the ground,
## so both stand clear of the checklist on the right of the screen.
@export var gear_target := Vector3(-0.2, 0.55, -1.15)
## Vertical field of view for the gear check, degrees.
@export_range(20.0, 90.0, 1.0) var gear_fov := 46.0

@export_group("Chase")
## Chasing a cut kite (single player): the camera follows this far behind the runner, m, and
## this high above their feet, m.
@export_range(0.5, 15.0, 0.1) var chase_back := 4.6
@export_range(0.0, 10.0, 0.05) var chase_height := 2.3
## It looks this far ahead of the runner, at this height, m.
@export_range(0.0, 20.0, 0.1) var chase_look_ahead := 6.0
@export_range(0.0, 5.0, 0.05) var chase_look_height := 1.1
@export_range(20.0, 90.0, 1.0) var chase_fov := 58.0
## How quickly it follows, 1/s.
@export_range(0.1, 20.0, 0.1) var chase_smoothing := 4.0
## It keeps this far in front of a wall between it and the runner, m.
@export_range(0.0, 2.0, 0.05) var chase_wall_margin := 0.35
## At the kite (the recovery): placed and aimed in the runner's frame (x right, y up, -z the
## way they face, toward the kite), m, with this field of view.
@export var chase_recover_offset := Vector3(2.6, 2.1, -3.9)
@export var chase_recover_target := Vector3(-0.15, 0.75, -0.7)
@export_range(20.0, 90.0, 1.0) var chase_recover_fov := 42.0

@export_group("Two players")
## Local two-player: one camera for both. Distance upwind of the point between the two
## flyers' hands, m (it pulls further back when the kites spread wider than max_fov).
@export_range(2.0, 60.0, 0.5) var shared_back_distance := 15.0
## Height above the flyers' hands, m.
@export_range(0.0, 30.0, 0.5) var shared_height := 4.5
## How far it may pull back beyond shared_back_distance, m.
@export_range(0.0, 80.0, 1.0) var shared_max_pull_back := 30.0
## Vertical field of view range, degrees: it widens to keep both flyers and both kites in
## view, then pulls back.
@export_range(20.0, 120.0, 1.0) var shared_min_fov := 50.0
@export_range(20.0, 120.0, 1.0) var shared_max_fov := 74.0
## Room around the flyers and kites (1 = touching the frame edge).
@export_range(1.0, 2.0, 0.01) var shared_margin := 1.15
## Smoothing of the position, the aim and the zoom (higher follows faster).
@export_range(0.1, 20.0, 0.1) var shared_smoothing := 1.6
## How quickly it widens when a kite heads out of frame (per second; it narrows at
## shared_smoothing).
@export_range(0.1, 30.0, 0.1) var shared_widen_smoothing := 6.0
## Kept this far in front of a wall or roof the camera would otherwise be inside, m.
@export_range(0.0, 5.0, 0.05) var shared_wall_margin := 0.6
## A wall closer than this along either edge of the view makes the camera rise, m.
@export_range(0.0, 40.0, 0.5) var shared_clear_distance := 12.0
## How high it may rise to see past such a wall, m, and in what steps.
@export_range(0.0, 40.0, 0.5) var shared_max_rise := 12.0
@export_range(0.1, 5.0, 0.1) var shared_rise_step := 1.0
## Part of the screen kept clear at the bottom where the players' line cards sit (the outer
## columns, see shared_card_columns), 0..1: a flyer standing over a card keeps their feet above it.
@export_range(0.0, 0.5, 0.01) var shared_bottom_pad := 0.26
## Part of the screen kept clear below a flyer who isn't over a card, 0..1: the toasts sit
## beside the cards along the bottom edge.
@export_range(0.0, 0.5, 0.01) var shared_low_pad := 0.17
## Part of the screen kept clear below the hands and the kites, 0..1.
@export_range(0.0, 0.5, 0.01) var shared_kite_pad := 0.04
## How far in from each side the line cards reach, as a fraction of the half-width (0..1).
## The card is 300 px of a 1600 px screen: 0.375, plus a little for the flyer's body.
@export_range(0.0, 1.0, 0.01) var shared_card_columns := 0.45
## Half the width (in half-widths) over which a flyer's foot room eases in across a card's
## inner edge, so the view doesn't jump as a flyer crosses it.
@export_range(0.0, 0.5, 0.01) var shared_card_ease := 0.08
## Part of the screen kept clear above the highest kite, 0..1 (the scoreboard is about 0.1).
@export_range(0.0, 0.5, 0.01) var shared_top_pad := 0.1
