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
