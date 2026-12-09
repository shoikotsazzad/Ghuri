class_name MatchSettings
extends Resource
## Match rules: length, countdown, respawns and the win condition.

## Match length, s.
@export_range(10.0, 900.0, 1.0) var duration := 120.0
## Countdown before the fight starts, once both kites are up (cutting locked), s.
@export_range(0.0, 10.0, 0.1) var countdown := 3.0
## A kite counts as "up" for the launch phase with this much line out, m.
@export_range(0.0, 100.0, 0.5) var launch_ready_line := 20.0
## ... and flying at least this high above the hand, m.
@export_range(0.0, 50.0, 0.5) var launch_ready_height := 6.0
## The launch phase (clock stopped) ends after this long even if a kite isn't up, s.
@export_range(5.0, 300.0, 1.0) var launch_time_limit := 45.0
## Delay before a cut flyer gets a new kite, s.
@export_range(0.0, 15.0, 0.1) var respawn_delay := 3.0
## Delay before a crashed kite is relaunched, s.
@export_range(0.0, 15.0, 0.1) var crash_respawn_delay := 2.0
## First to this many cuts wins straight away. 0 = play the full clock.
@export_range(0, 20, 1) var cuts_to_win := 3
## When a cut flyer gets a new kite, the survivor's worn line is renewed too,
## so every duel starts even.
@export var renew_line_on_respawn := true
