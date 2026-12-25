class_name ChaseSettings
extends Resource
## Chasing a cut kite (KiteChase): where it comes down, how fast its flyer gets there on foot
## or on the bike, and the recovery before the launch starts again.

## A person playing chases their own cut kite. Off: everyone gets a new kite after the
## match's respawn delay, as the AI always does.
@export var enabled := true

@export_group("The falling kite")
## After the cut the kite tumbles free on the wind for this long before it starts gliding
## down to its landing spot, s.
@export_range(0.0, 5.0, 0.05) var drift_free_time := 1.3
## Speed of the guided glide down to the landing spot, m/s (the drift speed).
@export_range(1.0, 20.0, 0.1) var drift_speed := 6.5
## The glide takes at least this long, and at most the second value, s.
@export var glide_time_range := Vector2(2.5, 7.0)
## The landing spot is the one nearest the kite's ground point moved this far downwind, m.
@export_range(0.0, 40.0, 0.5) var spot_lead := 8.0
## Side-to-side swing of the falling kite (a falling leaf), m, and the time of one swing, s.
@export_range(0.0, 6.0, 0.05) var sway_amplitude := 1.4
@export_range(0.5, 6.0, 0.05) var sway_period := 2.4
## How far the falling kite rocks from flat as it swings, degrees.
@export_range(0.0, 80.0, 1.0) var rock_deg := 34.0
## How fast the falling kite turns round, degrees a second.
@export_range(0.0, 360.0, 1.0) var turn_deg := 70.0
## The guided glide stays this far clear of roofs and walls; when the straight glide would
## hit something, its middle is lifted in steps of this, m.
@export_range(0.5, 20.0, 0.5) var glide_lift_step := 5.0

@export_group("Getting there")
## A beat to watch the kite go before running, s.
@export_range(0.0, 4.0, 0.05) var start_delay := 0.9
## Running speed, m/s (the chase speed).
@export_range(1.0, 12.0, 0.1) var run_speed := 5.2
## Riding speed while bike is held (on the road), m/s.
@export_range(1.0, 25.0, 0.1) var bike_speed := 9.5
## How quickly the speed changes between running and riding, m/s per second.
@export_range(0.5, 40.0, 0.5) var speed_change := 9.0
## How quickly the runner turns to face the way they go, 1/s.
@export_range(0.5, 30.0, 0.5) var turn_rate := 10.0
## A runner already waiting at the spot catches the kite out of the air once it is this low
## (above the spot), m: the loose line comes in with it, so the reel-in step is skipped.
@export_range(0.0, 6.0, 0.05) var catch_height := 2.2
## The runner stops this far short of the kite, m.
@export_range(0.3, 4.0, 0.05) var stop_distance := 0.9
## Two players share the screen, so a door hides the runner this long instead of a wipe, s.
@export_range(0.05, 2.0, 0.05) var door_time := 0.45
## A chase still going after this long ends as if the kite were picked up (a safety net), s.
@export_range(10.0, 300.0, 1.0) var give_up_time := 45.0

@export_group("Recovery")
## Holding pull for this long reels in the loose line, packs the kite and gets ready to
## launch again, s (the recovery time).
@export_range(0.2, 10.0, 0.05) var recovery_time := 2.4
## The share of the recovery spent reeling in the loose line; the kite is picked up after it.
@export_range(0.05, 0.9, 0.01) var reel_share := 0.4
## The share at which the kite is packed and the flyer is ready.
@export_range(0.1, 0.95, 0.01) var pack_share := 0.8
## Seconds the cut string takes to fade once the kite is down.
@export_range(0.5, 10.0, 0.1) var string_fade_time := 3.0
