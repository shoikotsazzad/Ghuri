# Sprints 8 and 9: report

Built in order (B to G). This report grows as each part lands. Assumptions and decisions are in
`docs/decisions.md`; the audit is `docs/sprint8-9-audit.md`; the queue is `docs/progress.md`.

## Part B: wind and weather (done)

### Wind values per state

Measured by the `weather` test group: 6 runs of 2 minutes each per row, different seeds. The
base speed is at the wind's reference height (rooftop 12 m, field 10 m). The gust peak is the
largest gust factor seen. "Gusty" is the share of time the gust warning is up.

| Location / weather / season | Base m/s | Mean m/s | Gust peak | Lowest | Gusts a minute (set) | Gusty | Light |
|---|---|---|---|---|---|---|---|
| rooftop / clear / off season | 6.50 | 6.66 | x1.49 (9.7 m/s) | x0.79 | 3.00 (3.00) | 7% | 0% |
| rooftop / clear / kite season | 7.47 | 7.71 | x1.58 (11.8 m/s) | x0.76 | 3.42 (3.30) | 10% | 0% |
| rooftop / cloudy / off season | 7.80 | 8.14 | x1.70 (13.2 m/s) | x0.72 | 4.00 (3.90) | 14% | 0% |
| rooftop / cloudy / kite season | 8.97 | 9.47 | x1.78 (16.0 m/s) | x0.68 | 4.50 (4.29) | 22% | 0% |
| field / clear / off season | 7.00 | 7.15 | x1.40 (9.8 m/s) | x0.83 | 2.50 (2.50) | 4% | 0% |
| field / clear / kite season | 8.05 | 8.26 | x1.44 (11.6 m/s) | x0.81 | 2.67 (2.75) | 4% | 0% |
| field / cloudy / off season | 8.40 | 8.71 | x1.52 (12.8 m/s) | x0.78 | 3.33 (3.25) | 10% | 0% |
| field / cloudy / kite season | 9.66 | 10.10 | x1.58 (15.3 m/s) | x0.74 | 3.50 (3.58) | 18% | 0% |

- **Cloudy:** 20% stronger than clear, with more gust variation (standard deviation of the gust
  factor: rooftop 0.163 vs 0.118, field 0.136 vs 0.097).
- **Smoothness:** gusts rise and fade over half their length. The largest change in one frame
  is 0.012 of the base speed, so nothing jumps.
- **Direction:** the heading drifts 2 degrees a minute, up to 6, on top of its wander. The
  largest turn in one frame is 0.011 degrees.

### A whole match in each weather (field, AI flying both kites, gear check to pack-up)

| Weather | Base m/s | Gusts | Both kites up | Fight | Pack-up |
|---|---|---|---|---|---|
| Clear | 7.00 | x1.26, 2.50 a minute | 17.2 s | finished 1-0 | 11 s |
| Cloudy | 8.40 | x1.35, 3.25 a minute | 12.8 s | finished 0-2 | 15 s |
| Clear, festival season | 8.05 | x1.30, 2.75 a minute | 13.7 s | finished 0-1 | 9 s |

### Frame time

- **Setup:** MacBook with Apple M1 and 8 GB, macOS 13.5, Godot 4.7.2 Compatibility (OpenGL 4.1
  on Metal), a 1600 x 900 window at 2x. Vsync off (`--frame-stats=25-55`), seconds 25-55 of a
  match flown by the AI on both sides, out of season.
- **Variation:** runs of the same case vary by about 1 ms.

| Case | Before Sprint 8 | Now: mean | p95 | Draw calls |
|---|---|---|---|---|
| Rooftop, clear | 20.0 ms (50 fps) | 17.1-17.8 ms (56-58 fps) | 19-22 ms | ~330 (was ~630) |
| Rooftop, cloudy | (no weather) | 16.9-17.5 ms (57-59 fps) | 19 ms | ~340 |
| Field, clear | 15.9 ms (63 fps) | 15.3 ms (65 fps) | 19 ms | ~360 (was ~530) |
| Field, cloudy | (no weather) | 14.3-15.4 ms (65-70 fps) | 16-18 ms | ~340 |

- **Field:** holds 60 fps in both weathers.
- **Rooftop:** went from 50 to 56-59 fps but is still about 1 ms short of 60.
  - It is CPU-bound: a quarter of the pixels is no faster.
  - The biggest draw-call sources: the five characters (97 calls; each skinned character costs
    about 1 ms on macOS OpenGL), the HUD (60 calls), the merged blocks (43), trees (28), the
    two spools (28) and the kites (20).
- **What Sprint 8 added and took away:**
  - Weather, flags, gust lean and tree LOD cost under 0.5 ms once the cloud shadows went per
    vertex on plants.
  - Merging the blocks and two shadow cascades saved 2-3 ms.
- **Next steps for the rooftop:** a cheaper far LOD for characters more than 20 m away (no
  outline, no shadow); batching the code-drawn HUD widgets.

### Screenshots

`docs/screenshots/sprint8/`:
- `rooftop_clear.jpg`, `field_cloudy.jpg` (cloud shadows on the ground, the gust plate);
- `festival_sky.jpg` (the winter festival, 25 December);
- `gusty_warning_hud.jpg`;
- `flag_field.jpg`, `flag_rooftop_cloudy.jpg`.

### Server test (Sprint 6, done in this run)

Everything passed against the real local Nakama server: see `docs/sprint6-online.md`, "Run on
the real server".

## Part C: chase mode (done)

A player whose line is cut runs after the kite (decisions 12-20). Tuning: `tuning/chase.tres`
(drift speed 6.5 m/s, run 5.2 m/s, bike 9.5 m/s, recovery 2.4 s, catch height 2.2 m).

### Measured (headless `chase` test, the AI flying the kites)

| Chase | Stages | Kite back in hand | Notes |
|---|---|---|---|
| Rooftop, running | watch, run, door, run, recover, back | 12.1 s | landed in the street at (10.6, 0, -30) |
| Rooftop, bike | watch, run, door, run, wait, recover, back | 9.4 s | 9.5 m/s in the street, caught it in the air |
| Field, running | watch, run, recover, back | 9.5 s | landed at (0, 0, -24) |
| Rooftop, slowed to 2.4 m/s | watch, run, door, run, recover, back | 24.4 s | the kite outlives the 14 s debris lifetime |

Also checked: the kite lands exactly on its spot; the recovered kite is the same kite, down at
the feet with the line tied, and goes up again; the AI rival still respawns; the match ending
mid-chase brings the runner home and both still pack up; the real bike and pull keys (riding,
letting go, the recovery pausing); two players chase at once on different spots, with two
markers in their own colours and no wipes.

### Screenshots

`docs/screenshots/sprint9/`: `chase_marker_falling.jpg` (the marker on the falling kite),
`chase_street_bike.jpg` (the street on the bike, marker ahead), `chase_bike_closeup.jpg`,
`chase_recovery_prompt.jpg`, `chase_two_players.jpg`.
