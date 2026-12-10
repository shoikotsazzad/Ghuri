class_name PrepSettings
extends Resource
## Before the match: the walk to the spot (carrying the kite and spool) and the gear check.

@export_group("Walk to the spot")
## Walking speed with the kite and spool, m/s.
@export_range(0.3, 3.0, 0.05) var walk_speed := 1.35
## Jogging speed on long stretches (the village lane), m/s. At or below walk_speed: no jog.
@export_range(0.3, 6.0, 0.05) var jog_speed := 2.9
## Walk, not jog, for this last stretch of the path, m.
@export_range(0.0, 30.0, 0.5) var walk_last_distance := 7.0
## How quickly the flyer turns to face the way they walk, 1/s.
@export_range(0.5, 30.0, 0.5) var turn_rate := 7.0
## At the spot, the time to turn round with the wind at their back, s.
@export_range(0.1, 3.0, 0.05) var face_time := 0.7
## A pause before the first step (a door opens first), s.
@export_range(0.0, 5.0, 0.05) var start_delay := 0.5
## Seconds a door takes to swing open or shut.
@export_range(0.1, 3.0, 0.05) var door_time := 0.55
## How far a door swings open, degrees.
@export_range(10.0, 170.0, 1.0) var door_angle := 105.0
## The door shuts this long after the flyer has passed through it, s.
@export_range(0.0, 10.0, 0.1) var door_close_delay := 1.6

@export_group("Gear check")
## Wind speeds that pick the tail advice: below the first a short tail, below the second a
## medium tail, above it a long one, m/s. (Display only until the tail table is approved.)
@export var tail_wind_steps := Vector2(3.5, 6.0)
