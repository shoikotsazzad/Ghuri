# Sprints 8 and 9: report

Built in order (B to G). This report grows as each part lands. Assumptions and decisions are in
`docs/decisions.md`; the audit is `docs/sprint8-9-audit.md`; the queue is `docs/progress-sprints-1-10.md`.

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

## Part D: kite workshop (done)

The Workshop tab in the Kite Shop builds the kite you fly: a frame (five builds of the Classic
shape), a paper (the shop kites' colourways, each opening with its kite) and a tail (paper
flap, ribbons, bow chain). Decisions 21-29; the full table and rules are in
`docs/workshop-balance.md`; numbers in `tuning/workshop.tres`.

### Balance table

| Part | Weight | Wind response | Cut strength |
|---|---|---|---|
| Split Bamboo (standard frame) | 0 | 0 | 0 |
| Thin Bamboo | -8% | 0 | -8% |
| Double Spine | 0 | -8% | +8% |
| Cane Bow | +8% | +8% | 0 |
| Smoked Bamboo | -6% | -6% | 0 |
| Paper Flap (standard tail) | 0 | 0 | 0 |
| Ribbons | 0 | -6% | +6% |
| Bow Chain | +6% | +6% | 0 |

Every part's strength and weakness are the same size, so every build's gains and losses add up
to zero. The headless `workshop` test (36 checks) goes through all 15 builds with each of the
7 papers. It finds no build better than standard on all three values, and none better than
another (225 pairs). The widest change is 14% (Double Spine with Ribbons for cut, Cane Bow with
Bow Chain for weight and wind). It also checks the physics on the kite that flies (Cane Bow
with Bow Chain: mass 0.250 to 0.285 kg, lift slope 3.20 to 3.65), the glass spool times a
+8% kite (x1.35), the save key, the tails' meshes, a match flying a build, and the shop's
effect line with its green and red arrows.

### Screenshots

`docs/screenshots/sprint9/workshop_effect_preview.jpg` shows the Workshop tab with Double
Spine, Four Colours paper and Ribbons. The effect line reads "Wind response -14%" with a red
down arrow and "Cut strength +14%" with a green up arrow. `workshop_gear_check.jpg` shows the
gear check with a Cane Bow, Green Corners paper and a bow chain lying on the roof.

### Not done

- Player 2's build stays standard. The shop edits Player 1's, and the two-player setup has
  no workshop row yet.
- Online matches fly the shop kites without builds (decision 28).

## Part E: neighbourhood rivalry (done)

The Rivalry Board (main menu) shows this week's four boards: most cuts, longest flight, most
wins and best recovery. Eight areas compete: the players' own and AI neighbourhoods, each
labelled AI. The "Your area" card shows the area's overall rank and title, its place on each
board, and last week's place. Areas are picked on the board screen and in the two-player
setup. Decisions 30-39; numbers in `tuning/rivalry.tres`.

- **Storage:** this PC only, in the profile's `rivalry` section with the week's start date (a
  Monday). It resets when the PC's date reaches the next Monday (`RivalryBoard.roll`).
- **Online hook:** `RivalryLeaderboard.submit()` and `fetch()` (off), with the plan for Nakama
  leaderboards in its notes.
- **Tests:** the headless `rivalry` group (25 checks) covers:
  - Monday from six dates, across a month end, a year end and 29 February;
  - the reset on Monday 00:00, and not on Sunday night or again later that week;
  - last week's place kept, and a skipped week leaving none;
  - the AI areas the same all week, new the next, growing through it;
  - every area once, two players in one area, the rankings and the save;
  - the reset driven by the PC's date (`Festivals.pretend`);
  - a finished match landing on the board from the result screen;
  - the screen's AI labels, the area picker and the Your area card.

### Screenshot

`docs/screenshots/sprint9/rivalry_board.jpg`: the week of 21 December with three matches
played. Riverside is 5th (Rooftop Regulars), first on best recovery with 9.4 s, and Player 2
is in Station Road.

## Part F: UI push (done)

Decisions 40-43.

- **Selection sweep:** a chosen card, workshop choice or tab pops, and a bright light crosses
  it. It crosses again slowly while it stays chosen.
- **More lift and squash:** buttons lift a little more on hover and squash a little more on a
  press.
- **Settle-in:** in-screen changes settle in (shop tabs, rivalry areas, the chase recovery
  prompt). Screen changes keep the slash wipe.
- **The theme:** the workshop and rivalry screens are built from theme variations only.
- **Checks:** the `workshop` test now also checks three things:
  - a chosen frame pops and sweeps, and the old one lets go;
  - a new tab settles in;
  - picking a kite card sweeps.

## Part G: faces (done)

Decisions 44-51. The fix list from the audit's section 3:

| Audit item | What changed |
|---|---|
| A narrower oval head | Narrower, tapering skulls with a longer lower face and a small rounded chin; the kids measure 0.65-0.69 as wide as tall |
| Almond eyes with lids, a soft iris and a catchlight | Larger almond eyes set closer together; a hooded lid that cuts a big iris; a darker rim and a lighter ring; one soft catchlight; warmer whites; heavier brows close over the eyes |
| Lips and a nose bridge | A darker upper lip with its bow, a fuller lower lip with a shadow under it, a philtrum, a longer lit bridge and wider nostrils |
| Warm skin variation | Lighter forehead centre, bridge and chin top; a redder nose tip and cheeks; cooler hollows under the cheekbones and on the upper lip |
| Expression lines | A lines texture per character, faded in with each shape key: smile folds and eye crinkles, the frown's furrows, forehead folds; the happy face grins with its upper teeth |
| Sculpted hair clumps and strands | A crease along every clump; a fuller, tousled mop for the main boy, flatter at the crown, with a longer fringe and strands over the ears; side-parted short hair for the helper |
| A thinner face outline | Half width on the face, warm brown on all bare skin |

- **Kept as they were:** the focused, happy and sad shape keys, the clothes and their folds,
  the toon shading and the outline everywhere else, and the hand IK.
- **Bugs fixed on the way:** `--face-preview` crashed because a local variable named `head`
  hid the head object.
- **Cost:**
  - main boy 15,981 vertices, helper 17,736 (+12%, mostly the hair);
  - one extra texture sample on faces;
  - frame time unchanged: rooftop 17.5 ms (p95 21 ms), field 15.0 ms (p95 19 ms), 346-352 draw
    calls.
- **Checks:** a new `faces` test group (9 checks):
  - the shape keys on every head;
  - each face's own material and lines;
  - the thinner, warm outline;
  - the oval measure;
  - the grin sits at the mouth and nowhere else;
  - two helpers keep their own expressions;
  - sad replaces happy, back to calm;
  - `--face` reaches every face.

### Screenshots

`docs/screenshots/sprint9/`:
- `faces_main_boy_before_after.jpg`: the Sprint 6 faces against the new ones (neutral, happy,
  focused, sad);
- `faces_helper_boy.jpg`: the helper beside the flyer after a helper launch;
- `faces_walk.jpg`: the walk to the spot (rooftop, the uncle behind);
- `faces_gear_check.jpg`: the gear check (field);
- `faces_pull_with_helper.jpg`: the main boy pulling, the helper standing by.
- `faces_helper_hands_tug.jpg`: the helper's hands on the kite's spine as the boy tugs
  (rooftop helper launch), and the release.
- `faces_rival_kid.jpg`: the rival's four expressions in a match (his smirk grins on one side).

## Finish

### Tests

`tests/run_tests.sh`, all 18 groups pass (25 December 2026), 537 checks:

| Group | Checks | Group | Checks | Group | Checks |
|---|---|---|---|---|---|
| flight | 14 | menus | 14 | festival | 46 |
| line | 12 | prep | 23 | audio | 16 |
| cut | 13 | local (two players) | 34 | weather | 60 |
| ai | 6 | online | 53 | chase | 46 |
| launch | 28 | story | 72 | workshop | 39 |
| match | 27 | rivalry | 25 | faces | 9 |

The online group ran over the loopback. The real server's test passed too, in this run on
Colima (Part B, Server test).

### The brief's checklist

| Asked for | Where |
|---|---|
| Wind values per state | Part B, Wind values per state |
| Frame time on the rooftop and the field | Part B, Frame time; checked again after the faces (Part G) |
| The balance table | Part D, Balance table; the rules in `docs/workshop-balance.md` |
| Every assumption | `docs/decisions.md` 1-51 |
| Screenshots: rooftop clear, field cloudy, festival sky, gusty warning | `docs/screenshots/sprint8/` |
| Screenshots: the chase marker | `docs/screenshots/sprint9/chase_marker_falling.jpg` |
| Screenshots: the workshop with an effect preview | `docs/screenshots/sprint9/workshop_effect_preview.jpg` |
| Screenshots: the rivalry board | `docs/screenshots/sprint9/rivalry_board.jpg` |
| Screenshots: the main boy's face | `docs/screenshots/sprint9/faces_main_boy_before_after.jpg` |
| Screenshots: the helper's hands in a pull | `docs/screenshots/sprint9/faces_helper_hands_tug.jpg` |
| The main boy and the helper in the walk, the gear check and the pull | `faces_walk.jpg`, `faces_gear_check.jpg`, `faces_pull_with_helper.jpg`, `faces_helper_boy.jpg` |

### Unfinished, and why

- **Player 2's workshop build stays standard.** The shop edits Player 1's build, and a
  workshop row in the two-player setup would crowd its three rows (kite, spool, area). The
  build is saved per player, so the row can come later without a save change.
- **Online matches fly shop kites without builds** (decision 28). A build changes the
  physics, and the server would have to check it before the friend's PC trusts it. The join
  metadata is the hook.
- **The rivalry leaderboard is a hook, off.** `RivalryLeaderboard` holds the Nakama plan.
  Turning it on needs a hosted server, and hosting is out of bounds.
- **The rooftop runs at 56-58 fps, about 1 ms short of 60.** It is CPU-bound on draw calls; the
  next steps are in Part B. The faces cost nothing measurable.
- **The uncle wasn't shot close up in a match.** His face was checked in Blender's preview
  (glasses on the new eye line, the moustache, the lines). The `faces` test covers his
  material and shape keys, and he shows in `faces_walk.jpg` and `faces_helper_hands_tug.jpg`.
- **The by-hand two-window online checklist** (Sprint 6) is still left for the owner; the
  scripted two-process test passes.
