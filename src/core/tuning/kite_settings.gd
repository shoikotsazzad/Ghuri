class_name KiteSettings
extends Resource
## Physical and handling values for a fighter kite (ghuri).

## True for values still on trial: the festival kites fly on the provisional handling table in
## docs/story-festivals-audio.md until the owner signs it off. Shown on the shop card.
@export var provisional := false

@export_group("Body")
## Kite mass, kg. Lighter = twitchier.
@export_range(0.02, 3.0, 0.01) var mass := 0.25
## Width of the diamond, m (visual and collision). Game scale; real ghuri are ~0.5 m.
@export_range(0.2, 4.0, 0.01) var width := 1.5
## Height of the diamond, m (visual and collision).
@export_range(0.2, 4.0, 0.01) var height := 1.55
## Rotational inertia about every axis, kg m^2. Lower = turns and wobbles faster.
@export_range(0.001, 1.0, 0.001) var inertia := 0.03
## Multiplier on world gravity.
@export_range(0.0, 3.0, 0.01) var gravity_scale := 1.0
## Extra wind this kite needs before it lifts off, m/s, on top of the launch settings'
## min_launch_wind (a heavier frame needs more).
@export_range(-3.0, 5.0, 0.1) var launch_wind_offset := 0.0
## Hard speed cap for safety, m/s.
@export_range(1.0, 80.0, 0.5) var max_speed := 32.0

@export_group("Aerodynamics")
## Effective sail area for aerodynamic forces, m^2 (independent of the visual size).
@export_range(0.05, 3.0, 0.01) var sail_area := 0.36
## Air density, kg/m^3.
@export_range(0.5, 2.0, 0.005) var air_density := 1.225
## Normal-force coefficient per sin(angle of attack). Higher = more lift at shallow angles.
@export_range(0.5, 8.0, 0.1) var lift_slope := 3.2
## Cap on the normal-force coefficient (flat plate at high angle of attack).
@export_range(0.2, 3.0, 0.05) var max_normal_coefficient := 1.25
## Drag coefficient along the airflow (sticks, paper edges).
@export_range(0.0, 1.0, 0.005) var parasitic_drag := 0.07
## Airspeed where the paper starts to flutter and drag rises sharply, m/s. Caps dive speed.
@export_range(2.0, 40.0, 0.5) var overspeed_start := 11.0
## Extra drag coefficient per 100% over overspeed_start.
@export_range(0.0, 5.0, 0.05) var overspeed_drag := 0.6
## Bridle trim: how far the sail tilts past square to the line. Bigger = pulls harder toward the nose.
@export_range(0.0, 45.0, 0.5) var trim_angle_deg := 18.0

@export_group("Bridle and stability")
## Where the line ties onto the spine: 0 = at the tail end, 1 = at the nose end, 0.5 = balanced.
## Lower makes the kite sink (it sits flat to the wind and loses lift); higher makes it
## dive hard toward its nose and spin.
@export_range(0.0, 1.0, 0.01) var bridle_height := 0.5
## The kite flies normally while the bridle is within this much of balanced.
@export_range(0.0, 0.3, 0.005) var bridle_tolerance := 0.04
## Low bridle: lift lost per unit below balanced (0.2 below x 2.0 = 40% less lift).
@export_range(0.0, 5.0, 0.05) var low_bridle_lift_loss := 2.0
## Low bridle: trim lost per unit below balanced, degrees. Less trim = less drive.
@export_range(0.0, 90.0, 0.5) var low_bridle_trim_loss_deg := 40.0
## High bridle: extra trim per unit above balanced, degrees. More trim = harder dives.
@export_range(0.0, 120.0, 0.5) var high_bridle_trim_gain_deg := 60.0
## High bridle: slack spin grows by this much per unit above balanced (x idle spin).
@export_range(0.0, 60.0, 0.5) var high_bridle_spin_gain := 25.0
## High bridle: self-righting lost per unit above balanced (1 = gone at 1.0 above).
@export_range(0.0, 10.0, 0.1) var high_bridle_self_right_loss := 4.0
## Line tension at which the bridle fully controls the kite, N. Below it the kite gets looser:
## it turns faster, wobbles and spins. Pulling should reach it; releasing should not.
@export_range(0.05, 20.0, 0.05) var bridle_full_tension := 12.0
## How stiffly the sail turns toward the bridle angle when taut, rad/s.
@export_range(0.5, 40.0, 0.5) var align_frequency := 10.0
## How stiffly a slack kite (or a cut kite) holds its sail angle, rad/s.
@export_range(0.1, 40.0, 0.1) var free_align_frequency := 4.0
## Damping ratio of those alignments (1 = no overshoot).
@export_range(0.1, 2.0, 0.05) var align_damping := 0.85
## How quickly the kite reaches its target roll rate, 1/s.
@export_range(0.5, 40.0, 0.5) var roll_response := 10.0
## Tendency of the nose to swing back toward the home spot in the wind window (the tail
## flap's effect), rad/s per radian of error. 0 = neutral fighter kite.
@export_range(0.0, 3.0, 0.05) var self_right := 0.9
## Elevation of the home spot the nose drifts toward (straight downwind), degrees.
## Near overhead means "nose up the window"; lower values pull the nose toward the centre.
@export_range(10.0, 89.0, 1.0) var home_elevation_deg := 85.0
## Window angle (0 = downwind horizon, 90 = overhead) where the kite starts to stall back, degrees.
@export_range(45.0, 100.0, 1.0) var window_edge_deg := 78.0
## How hard a kite past the window edge is pushed back toward the front, x dynamic pressure x area.
@export_range(0.0, 3.0, 0.05) var window_edge_push := 0.8

@export_group("Steering")
## Steering roll rate while pulling, degrees/s. A pulled fighter kite tracks straight.
@export_range(0.0, 720.0, 1.0) var steer_rate_taut_deg := 140.0
## Steering roll rate while released, degrees/s. Fighter kites turn best on a loose line.
@export_range(0.0, 1080.0, 1.0) var steer_rate_slack_deg := 320.0
## Seconds to blend between the two steering rates when pull is pressed or released.
@export_range(0.01, 2.0, 0.01) var steer_blend_time := 0.15
## Spin of a slack kite with no steering input, degrees/s.
@export_range(0.0, 720.0, 1.0) var idle_spin_deg := 10.0
## Average time between changes of slack-spin direction, s.
@export_range(0.5, 30.0, 0.5) var spin_flip_interval := 4.0

@export_group("Visual (readability)")
## Drawn size of the kite as a multiple of its physical size. Physics and cutting are unchanged.
@export_range(0.5, 4.0, 0.05) var visual_scale := 1.6
## The kite is never drawn smaller than this fraction of the screen height, however far away.
@export_range(0.0, 0.2, 0.001) var min_screen_height := 0.05
## Upper limit on the drawn size, as a multiple of the physical size.
@export_range(1.0, 8.0, 0.1) var max_visual_scale := 3.0
## Drawn size near the flyer (on the ground, in the hands): closer to the real size.
@export_range(0.2, 2.0, 0.05) var near_visual_scale := 0.7
## A flying kite is drawn at near_visual_scale up to this far from the hand, m ...
@export_range(0.0, 50.0, 0.5) var near_scale_distance := 3.0
## ... and at full visual_scale from this far, m.
@export_range(1.0, 100.0, 0.5) var far_scale_distance := 16.0
## Most change of the drawn size per second, as a fraction of the way (keeps it smooth).
@export_range(0.05, 5.0, 0.05) var visual_grow_time := 1.2
## Width of the dark border string around the sail, as a fraction of the kite width.
@export_range(0.0, 0.1, 0.001) var outline_width := 0.03
## How deep the paper billows between the sticks, as a fraction of the kite width (drawn only).
@export_range(0.0, 0.1, 0.001) var billow_depth := 0.03
## How far the bow is bent back at the wing tips, as a fraction of half the width (drawn only).
@export_range(0.0, 0.3, 0.005) var bow_bend := 0.06

@export_group("Cut and crash")
## Cut strength: multiplies the line's manja sharpness (with the spool's and the workshop
## build's), so a higher value wears the other line faster when the lines cross. 1 = the
## Classic Fighter (docs/handling-table.md).
@export_range(0.5, 2.0, 0.01) var cut_scale := 1.0
## Spin of a cut, drifting kite, degrees/s.
@export_range(0.0, 1440.0, 1.0) var free_spin_deg := 150.0
## Random tumbling of a cut kite, rad/s^2.
@export_range(0.0, 60.0, 0.5) var free_flutter := 8.0
## Turn rate of a nosediving kite as its nose swings toward the ground, degrees/s.
@export_range(0.0, 1440.0, 1.0) var nosedive_turn_deg := 360.0
## Seconds of continuous contact with the world that count as a crash.
@export_range(0.1, 10.0, 0.1) var crash_contact_seconds := 1.0
## Seconds a cut kite keeps drifting before it is removed.
@export_range(1.0, 60.0, 0.5) var free_lifetime := 14.0
