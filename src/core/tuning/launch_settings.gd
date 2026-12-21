class_name LaunchSettings
extends Resource
## Launching, landing and packing up: how a kite gets from the ground into the
## air and back onto the spool.

@export_group("Hand launch")
## Where the kite lies at the start, in front of the flyer's feet (downwind), m.
@export_range(0.3, 5.0, 0.05) var ground_distance := 1.1
## Seconds of holding pull to raise the kite from the ground to chest height.
@export_range(0.1, 5.0, 0.05) var lift_time := 0.8
## Height above the feet where the flyer holds the kite up, m.
@export_range(0.5, 2.5, 0.05) var chest_height := 1.35
## How far in front of the flyer (downwind) the kite is held up, m.
@export_range(0.2, 3.0, 0.05) var hold_distance := 0.75
## A kite on the ground this close to the flyer's feet can be picked up, m.
@export_range(0.5, 6.0, 0.1) var pickup_reach := 2.2
## Seconds a grounded kite takes to stand up into the wind before a tug lifts it.
@export_range(0.05, 2.0, 0.05) var stand_up_time := 0.3
## Extra line left loose between the hand and a kite on the ground or in the hands, m.
@export_range(0.0, 3.0, 0.05) var ground_line_slack := 0.4
## Seconds a kite takes to move smoothly into a new pose (picked up, caught, landed).
@export_range(0.01, 2.0, 0.01) var pose_blend_time := 0.3

@export_group("Carrying")
## Where the right fist carries the kite on the walk to the spot and through the gear check
## (flyer frame: x right, y up, -z forward), m. The kite hangs at the side by its spine.
@export var carry_hand := Vector3(0.29, 0.74, -0.04)
## How far the carried kite's nose leans forward from upright, degrees.
@export_range(-45.0, 45.0, 1.0) var carry_lean_deg := 10.0
## How far the carried kite's face turns from straight out to the side toward the front,
## degrees (0 = the sail flat beside the body).
@export_range(-60.0, 60.0, 1.0) var carry_turn_deg := 12.0
## A carried kite is drawn this much smaller than on the ground (the flying size reads well
## in the sky but swamps a child carrying it). It grows back as it is put down.
@export_range(0.3, 1.0, 0.01) var carry_scale := 0.78

@export_group("Climb")
## Wind at the kite below this cannot lift it: it drops back down, m/s.
@export_range(0.0, 15.0, 0.1) var min_launch_wind := 3.5
## Above min_launch_wind, lift builds to full over this much more wind, m/s.
@export_range(0.1, 10.0, 0.1) var launch_wind_band := 1.0
## The kite climbs only once this much line is out. With less it flies low, m.
@export_range(0.0, 40.0, 0.5) var min_climb_line := 8.0
## Lift builds to full over this much line below min_climb_line, m.
@export_range(0.1, 20.0, 0.1) var climb_line_band := 4.0
## Lift multiplier while the wind is too weak: the kite cannot stay up.
@export_range(0.0, 1.0, 0.01) var weak_wind_lift := 0.3
## Lift multiplier while too little line is out: the kite hovers low instead of climbing.
@export_range(0.0, 1.0, 0.01) var short_line_lift := 0.8
## Extra bridle trim for a kite on a short line, degrees: the line is held low so it rises
## into the wind instead of sinking. Gone once min_climb_line is out.
@export_range(0.0, 45.0, 0.5) var launch_trim_deg := 20.0
## On a short line the kite hovers about this high in the window (degrees above the hand)
## while it takes line, instead of shooting overhead. The launch trim works toward it.
@export_range(0.0, 80.0, 1.0) var launch_hover_elevation_deg := 25.0
## While less than min_climb_line is out, the spool lets line go above this tension (N),
## so a young kite can take line without having to pull as hard.
@export_range(0.0, 20.0, 0.05) var launch_payout_tension := 4.0
## ... and, once the kite has risen past half the hover elevation, runs out at least this
## fast while the line is taut (reel released), m/s, until the kite is tug_max_height up.
@export_range(0.0, 10.0, 0.1) var launch_payout_speed := 1.5

@export_group("Slack drop")
## Letting line out below this tension (N) lets the sail luff: the kite drops.
@export_range(0.0, 20.0, 0.05) var drop_tension_threshold := 1.0
## Seconds the line must stay below the threshold before the kite starts to drop.
@export_range(0.0, 5.0, 0.05) var drop_delay := 0.6
## Lift multiplier while the kite drops.
@export_range(0.0, 1.0, 0.01) var drop_lift := 0.3
## Seconds for lift to fade out (and back in once the line is taut again).
@export_range(0.05, 5.0, 0.05) var drop_fade_time := 0.5

@export_group("Helper launch")
## Start each kite with a helper holding it downwind. H toggles this before launch.
@export var helper_launch := false
## How far downwind the helper holds the kite, m. Limited by the floor the flyer
## stands on (a roof edge), measured each launch.
@export_range(2.0, 60.0, 0.5) var helper_distance := 16.0
## Height above the ground where the helper holds the kite up, m.
@export_range(0.5, 3.0, 0.05) var helper_hold_height := 1.6
## Speed the helper walks the kite out (or back in), m/s.
@export_range(0.2, 10.0, 0.1) var helper_walk_speed := 3.0
## After letting go (or handing the kite back) the helper walks back and stands
## this far beside the flyer, on the side away from the other flyer, m.
@export_range(0.5, 5.0, 0.1) var helper_stand_distance := 1.6
## Extra pull on the kite from one tug of the line, N.
@export_range(0.0, 200.0, 0.5) var tug_strength := 15.0
## Seconds one tug pulls for.
@export_range(0.05, 2.0, 0.05) var tug_time := 0.35
## Tugs only help while the kite is this low above the hand, m.
@export_range(0.0, 50.0, 0.5) var tug_max_height := 10.0
## ... and once this much line is out (on less, a tug just yanks the kite to the hand), m.
@export_range(0.0, 40.0, 0.5) var tug_min_line := 4.0

@export_group("Landing")
## Reel-in speed when you start holding the reel key, m/s.
@export_range(0.1, 10.0, 0.05) var reel_start_speed := 1.5
## The reel speeds up the longer you hold the key, m/s per second.
@export_range(0.0, 10.0, 0.05) var reel_accel := 0.8
## Fastest reel-in on the reel key alone, m/s. Keep it below nosedive_reel_speed so
## holding the key always lands gently. Holding pull as well cranks faster (adds pull_speed).
@export_range(0.5, 20.0, 0.1) var reel_max_speed := 3.5
## The reel keeps the line this light: above it the spool slips, N.
@export_range(0.5, 40.0, 0.5) var reel_max_tension := 12.0
## While reeling, the bridle is eased off: lift drops to this fraction.
@export_range(0.0, 1.0, 0.01) var landing_lift := 0.85
## While reeling, the bridle trim holds the kite this high in the window (degrees above
## the hand). High up the kite pulls least, so winding in brings it down to the hand.
@export_range(0.0, 85.0, 1.0) var landing_elevation_deg := 70.0
## How hard the trim works toward the landing elevation, degrees of trim per degree off.
@export_range(0.0, 10.0, 0.05) var landing_trim_gain := 1.2
## The story's landing aid keeps the nose up for you: how much it eases off as the nose
## swings back, seconds (0 swings from side to side).
@export_range(0.0, 1.0, 0.01) var landing_aid_damping := 0.2
## Seconds for the bridle to ease off when you start reeling (and to firm up after).
@export_range(0.05, 5.0, 0.05) var depower_time := 0.6
## A kite that touches a floor slower than this settles there, m/s.
@export_range(0.5, 15.0, 0.1) var touchdown_speed := 4.0
## Hitting a floor faster than this is a crash, m/s.
@export_range(1.0, 40.0, 0.5) var crash_speed := 7.0
## A slow kite resting on a floor this long (held up by its line, bumping along) has landed, s.
@export_range(0.05, 5.0, 0.05) var settle_time := 0.5
## A young kite hanging still under the hand this long (too little wind) is put down, s.
@export_range(0.1, 10.0, 0.1) var hang_settle_time := 1.0
## The flyer catches a kite reeled within this distance of the hand, m.
@export_range(0.2, 5.0, 0.05) var catch_distance := 1.6
## ... if it is moving slower than this relative to the hand, m/s.
@export_range(0.5, 20.0, 0.5) var catch_speed := 6.0
## A landed kite is hauled along the ground toward the flyer at this speed, m/s.
@export_range(0.2, 10.0, 0.1) var haul_speed := 2.5
## Most vertical speed while hauling a kite up a wall or a step, m/s.
@export_range(0.2, 10.0, 0.1) var haul_climb_speed := 3.0
## Seconds to wind the last of the line and stow the kite.
@export_range(0.1, 10.0, 0.1) var pack_time := 1.5

@export_group("Nosedive")
## Reeling faster than this (reel plus pull together) tips the kite into a nosedive, m/s.
@export_range(0.5, 20.0, 0.1) var nosedive_reel_speed := 4.5
## Seconds over that speed before the kite tips over.
@export_range(0.0, 3.0, 0.05) var nosedive_time := 0.25
## Handling lost in the next match after a nosedive crash (0.15 = steering and
## reeling 15% slower).
@export_range(0.0, 0.9, 0.01) var nosedive_handling_penalty := 0.15

@export_group("Pack-up after the match")
## Seconds after the result before the kite is brought in.
@export_range(0.0, 10.0, 0.1) var pack_up_delay := 1.5
## Reel speed for the automatic landing (keep it below nosedive_reel_speed), m/s.
@export_range(0.1, 10.0, 0.1) var auto_reel_speed := 4.0
## The automatic landing's reel slips above this tension, N (firmer than reel_max_tension,
## so a long line comes in steadily).
@export_range(0.5, 60.0, 0.5) var auto_reel_max_tension := 30.0

@export_group("Warnings")
## The HUD warns "sinking" when the kite falls faster than this with its nose up, m/s.
@export_range(0.1, 10.0, 0.1) var sink_warn_speed := 1.5
## The HUD warns "diving" when the kite falls faster than this with its nose down, m/s.
@export_range(0.5, 30.0, 0.5) var dive_warn_speed := 5.0
## Seconds a condition must last before the warning shows.
@export_range(0.0, 3.0, 0.05) var warn_delay := 0.5
## The HUD warns before a nosedive when the reel passes this fraction of nosedive_reel_speed.
@export_range(0.1, 1.0, 0.01) var reel_warn_fraction := 0.8
