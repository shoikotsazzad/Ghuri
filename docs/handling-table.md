# Handling table

How each of the six shop kites flies. Approved in advance by the owner for the Sprint 3C
completion run (decision 81). The feel of each kite comes from the 3C design notes
(`docs/sprint3c-design.md`).

**The reference point is the Classic Fighter**, whose values are the ones the game was tuned
on (`tuning/kite.tres`, unchanged). Every other kite has its own file, `tuning/kite_<id>.tres`,
and changes only what its feel needs. The festival kites keep their provisional values
(`docs/story-festivals-audio.md`). The workshop's frame changes are applied on top of a kite's
own values, as before.

**Real sizes are in the physics data** (`width`, `height`); the 1.6x flight scale
(`visual_scale`) is for drawing only. `sail_area` is the sail's working area in the
flat-plate model. It scales with the paper area (width x height) from the Classic's 0.36 m²,
so a bigger sail pulls harder.

| Value | Classic Fighter | Twin Eyes | Four Colours | Green Corners | Festival Star | Night Hawk |
|---|---|---|---|---|---|---|
| Feel | the all-rounder | light, good in weak wind, a weaker cutter | steady | heavy, good in strong wind, slow to turn, strong pull | steady, a good cutter | fastest turns, the best cutter, hardest to keep steady |
| Size (w x h) | 1.50 x 1.55 m | 1.40 x 1.45 m | 1.45 x 1.70 m | 1.70 x 1.65 m | 1.55 x 1.60 m | 1.30 x 1.50 m |
| `sail_area` | 0.36 m² | 0.315 | 0.38 | 0.435 | 0.385 | 0.30 |
| `mass` | 0.25 kg | 0.18 | 0.27 | 0.36 | 0.28 | 0.21 |
| Wing loading (mass / sail) | 0.69 | 0.57 | 0.71 | 0.83 | 0.73 | 0.70 |
| `inertia` | 0.030 | 0.019 | 0.035 | 0.052 | 0.036 | 0.021 |
| `launch_wind_offset` | 0 | -0.6 m/s | 0 | +0.8 m/s | 0 | 0 |
| `overspeed_start` | 11 m/s | 10 | 11 | 13 | 11 | 11 |
| `trim_angle_deg` | 18° | 18 | 18 | 18 | 19 | 20 |
| `steer_rate_taut_deg` | 140°/s | 150 | 130 | 115 | 145 | 175 |
| `steer_rate_slack_deg` | 320°/s | 350 | 290 | 255 | 330 | 400 |
| `roll_response` | 10 | 10 | 10 | 9 | 10 | 12 |
| `self_right` | 0.9 | 0.75 | 1.2 | 1.1 | 1.15 | 0.6 |
| `idle_spin_deg` | 10°/s | 13 | 6 | 7 | 7 | 16 |
| `cut_scale` (cut strength) | 1.00 | 0.85 | 1.05 | 1.10 | 1.15 | 1.30 |

**Cut strength** is the new `KiteSettings.cut_scale`. It multiplies the line's manja
sharpness, with the spool's and the workshop build's: `Flyer.sharpness_scale` = spool x kite x
build. A higher value wears the other line faster when the lines cross.

## What makes each one feel that way

- **Twin Eyes:** the lowest wing loading, so it climbs in a weaker breeze (0.6 m/s less to
  launch), and quick steering. It rights itself less and spins more when slack, so it wobbles in
  gusts, and its line bites 15% less.
- **Four Colours:** a touch heavier than the Classic and slower to turn, but it rights itself
  a third harder and hardly spins: the honest kite to learn crossings on.
- **Green Corners:** the biggest sail and the heaviest frame. It needs 0.8 m/s more wind to
  launch, turns a fifth slower, pulls hardest (its big sail) and holds on in strong wind (no
  overspeed drag until 13 m/s). Its line bites 10% more.
- **Festival Star:** steady like the Four Colours (it rights itself, little spin) with a little
  more dash (19° trim) and a line that bites 15% more.
- **Night Hawk:** the smallest and lightest frame, the fastest steering (+25%), a sharper dash
  (20° trim), little self-righting and a restless slack spin, so it is hard to hold still. Its
  line bites 30% more.

## The shop's stat bars

The bars on each card follow the physics, so they can't drift from it (the `kites` test checks
the order):

- **Weight** = 0.45 + 0.55 x (mass / 0.25 - 1).
- **Wind response** = 0.60 + (slack steering / 320 - 1).
- **Cut strength** = 0.50 + 1.2 x (`cut_scale` - 1).

| | Classic | Twin Eyes | Four Colours | Green Corners | Festival Star | Night Hawk |
|---|---|---|---|---|---|---|
| Weight | 0.45 | 0.30 | 0.49 | 0.69 | 0.52 | 0.36 |
| Wind response | 0.60 | 0.69 | 0.51 | 0.40 | 0.63 | 0.85 |
| Cut strength | 0.50 | 0.32 | 0.56 | 0.62 | 0.68 | 0.86 |

## Tails

A tail changes these values in flight (`docs/tail-table.md`): it adds weight and drag, slows
the steering and steadies the kite. The standard tail is matched to the wind, so each kite
flies as the table says in the weather it meets.
