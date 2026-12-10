class_name LineSettings
extends Resource
## Line (manja) and reel values for one flyer.

@export_group("Length")
## Shortest line the reel allows, m.
@export_range(1.0, 50.0, 0.5) var min_length := 6.0
## All the line on the spool, m.
@export_range(10.0, 400.0, 1.0) var max_length := 140.0
## Line out when a kite is launched, m.
@export_range(2.0, 100.0, 0.5) var start_length := 20.0
## Launch angle above the horizon, degrees.
@export_range(5.0, 85.0, 1.0) var launch_elevation_deg := 50.0

@export_group("Tension")
## Line stretch stiffness, N per metre of stretch.
@export_range(1.0, 500.0, 1.0) var stiffness := 70.0
## Line damping, N per (m/s) of stretch rate.
@export_range(0.0, 50.0, 0.1) var damping := 3.0

@export_group("Reel")
## Speed you reel in while holding pull, m/s.
@export_range(0.5, 30.0, 0.1) var pull_speed := 5.0
## Most tension your hand can hold, N. Above this the line slips out.
@export_range(0.5, 100.0, 0.5) var hand_max_tension := 40.0
## With a brass ratchet locked the line doesn't slip: it holds up to this many times the hand's
## limit (the extra strain is taken by the line, which also wears faster under it).
@export_range(1.0, 4.0, 0.05) var ratchet_strain_factor := 1.6
## Tension the spool holds while letting line out (released), N. The kite only takes line above this.
@export_range(0.0, 20.0, 0.05) var payout_tension := 5.0
## Fastest pay-out, m/s. High values let a hard-pulling kite go slack quickly when released.
@export_range(0.0, 40.0, 0.5) var payout_max_speed := 9.0

@export_group("Manja")
## How abrasive this line is when it saws another line. 1 = standard glass manja.
@export_range(0.0, 5.0, 0.01) var manja_sharpness := 1.0
## How much sawing this line survives. 1 = standard.
@export_range(0.05, 10.0, 0.01) var line_strength := 1.0

@export_group("String simulation")
## Segments in the simulated string. More = smoother bends, slower.
@export_range(4, 128, 1) var segments := 36
## Gravity on the string as a fraction of world gravity (manja is light; this is mostly visual sag).
@export_range(0.0, 2.0, 0.01) var string_gravity_scale := 0.25
## How quickly the string is dragged along by the wind, 1/s.
@export_range(0.0, 10.0, 0.05) var string_wind_coupling := 1.2
## Velocity kept per step (1 = no damping).
@export_range(0.5, 1.0, 0.001) var string_damping := 0.985
## Constraint solver passes per physics step.
@export_range(1, 60, 1) var constraint_iterations := 16
## Around the flyer's feet the string rests on their floor (a roof) instead of falling through, m.
@export_range(0.0, 20.0, 0.1) var standing_floor_radius := 2.5
## Extra string length used only for drawing, so a taut line still bows a little (fraction).
@export_range(0.0, 0.1, 0.001) var visual_slack := 0.012

@export_group("Look")
## Drawn width of the string, m.
@export_range(0.001, 0.2, 0.001) var visual_width := 0.012
## Minimum drawn width in screen pixels, so far lines stay visible.
@export_range(0.5, 6.0, 0.1) var min_pixel_width := 1.8
## Drawn width where the string leaves the hand and the spool, m, so it reads as
## thread in the fingers. It widens to visual_width along the first metres (drawing only).
@export_range(0.0005, 0.05, 0.0005) var hand_visual_width := 0.004
## Over how much string from the hand it widens to visual_width, m.
@export_range(0.0, 10.0, 0.1) var hand_width_distance := 3.0
## The drawn string starts at the spool and runs through the fist, a little away from
## the point the simulated string is pinned to. Over this much string it bends across
## to meet the simulated one, m (drawing only).
@export_range(0.0, 10.0, 0.1) var lead_blend_distance := 1.5
