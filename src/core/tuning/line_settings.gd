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
## Tension the spool holds while letting line out (released), N. The kite only takes line above this.
@export_range(0.0, 20.0, 0.05) var payout_tension := 5.0
## Fastest pay-out, m/s. High values let a hard-pulling kite go slack quickly when released.
@export_range(0.0, 40.0, 0.5) var payout_max_speed := 9.0

@export_group("Manja")
## How abrasive this line is when it saws another line. 1 = standard glass manja.
@export_range(0.0, 5.0, 0.01) var manja_sharpness := 1.0
## How much sawing this line survives. 1 = standard.
@export_range(0.05, 10.0, 0.01) var line_strength := 1.0
