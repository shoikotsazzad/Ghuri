class_name AISettings
extends Resource
## How the AI opponent flies and fights. It uses the same pull and steer inputs
## as the player; these values set its skill and tactics.

@export_group("Skill")
## Seconds between decisions (how fast it reacts to what it sees).
@export_range(0.02, 2.0, 0.01) var reaction_time := 0.25
## Random error in where it aims, re-rolled every decision, degrees.
@export_range(0.0, 45.0, 0.5) var aim_error_deg := 8.0
## How hard it steers toward its aim (steer = angle in radians x gain, clamped).
@export_range(0.1, 10.0, 0.1) var steer_gain := 2.5
## It only pulls to dash when the nose is within this angle of where it wants to go, degrees.
@export_range(5.0, 90.0, 1.0) var dash_aim_deg := 30.0
## After this many hand launches in a row that come back down before the kite has taken its
## climbing line, it calls the helper, as a flyer would with a heavy kite in a weak ground
## wind (0: never).
@export_range(0, 10) var helper_after_failed_launches := 2

@export_group("Attack")
## Line it wants out before attacking, m.
@export_range(5.0, 120.0, 1.0) var attack_min_line := 32.0
## Where along the other line it aims (0 = their hand, 1 = their kite).
@export_range(0.0, 1.0, 0.01) var target_fraction_min := 0.5
@export_range(0.0, 1.0, 0.01) var target_fraction_max := 0.85
## Furthest it will reach to the side of its own wind window, degrees from downwind.
@export_range(10.0, 85.0, 1.0) var reach_azimuth_deg := 58.0
## Extra line it wants beyond the distance to the target before it dashes, m.
@export_range(0.0, 20.0, 0.5) var reach_margin := 1.5
## How far past the other line each sweep goes before turning back, m.
@export_range(0.0, 30.0, 0.5) var overshoot := 6.0
## Gives up an approach after this long and tries again, s.
@export_range(1.0, 60.0, 0.5) var approach_timeout := 12.0
## Pause between attacks, s.
@export_range(0.0, 20.0, 0.1) var hold_time_min := 1.5
@export_range(0.0, 20.0, 0.1) var hold_time_max := 4.0
## Pause after lines come apart before attacking again, s.
@export_range(0.0, 10.0, 0.1) var disengage_cooldown := 0.8

@export_group("Duel")
## While hooked and losing, below this line health it lets line out (dheel) instead of pulling.
@export_range(0.0, 1.0, 0.01) var dheel_health := 0.3

@export_group("Safety")
## Kite height above the hand below which it stops everything and climbs, m.
@export_range(0.0, 60.0, 0.5) var recover_height := 10.0
## Height above the hand at which a climb is finished, m.
@export_range(0.0, 80.0, 0.5) var recover_exit := 18.0
## Climbing rhythm: pull this long in every climb period, s.
@export_range(0.0, 5.0, 0.05) var climb_pull_time := 0.5
@export_range(0.2, 10.0, 0.05) var climb_period := 1.6
## Lowest the kite swings down (above the hand) while letting line out, m. Keeps a
## young kite on a short line clear of the ground.
@export_range(0.0, 40.0, 0.5) var swing_floor := 9.0
