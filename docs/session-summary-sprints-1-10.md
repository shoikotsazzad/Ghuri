# Session summary (22-25 December 2026)

One run through the queue in `docs/progress-sprints-1-10.md`: Sprints 8 and 9, then Sprint 10, from the
briefs in `tools/prompts/`. Decisions were made without stopping and logged in
`docs/decisions.md`. Every feature and fix has its own commit. Nothing was pushed; 26 commits
plus this summary's wait on `main` for the owner (`fcf39d7` to the last one).

## Items completed

| Item | Commit | Check |
|---|---|---|
| Story landing, test groups in parallel | fcf39d7 | story 72/72 |
| Festivals: calendar, banner, five festival kites, skies | 5312a1f | festival 46/46 |
| Audio: music, ambience per place, festival cheers, sliders | ed9a18d | audio 16/16 |
| Festival kites on the provisional handling table; Sprint 8-9 audit | d53bbba | `docs/sprint8-9-audit.md` |
| Sprint 6 test on the real local Nakama server (Colima) | c565bfc | `SERVER CHECK: PASS` on both ends |
| **Sprint 8-9 B:** wind and weather (gusts, drift, clear and cloudy, kite season, warnings, flags, gust lean, tree LOD) | f333c79 | weather 60/60 |
| Auto-resume runner and the progress queue | 29a1dcb | |
| **C:** chase mode (landing spots, run and bike, recovery, two-player markers) | f2ee8e1 | chase 46/46 |
| **D:** kite workshop (frames, paper colourways, tails, one strength and one weakness each) | 9f977c2 | workshop 39/39 |
| **E:** neighbourhood rivalry board (weekly boards, AI areas, Monday reset) | 190d458 | rivalry 25/25 |
| **F:** UI push (selection sweep, settle-in) | 1d49898 | menus 15/15 |
| **G:** faces (oval heads, almond eyes, lips, skin zones, grin) | 756d94e | faces 9/9 |
| Sprint 8-9 finish: `docs/sprint8-9-report.md` | 7ca01a3 | full suite |
| **Sprint 10:** kite-safety missions (four missions, 25 XP each, once) | 4c8170e | safety 41/41 |
| Rooftop neighbours and field spectators, speech bubbles, line pools | 901415e | social 14/14 |
| Final pass: English-only check (`tools/check_english.py`) | 6cc2f53 | all text English |
| Final pass: fonts (the theme is also the project theme) | d8ffa36 | three fonts, all used |
| Final pass: credits (`docs/credits.md`, `tools/check_credits.py`, Licences page) | a85d260 | 220 files, all credited |
| Final pass: scripted playthroughs and the bug list (B1-B4) | 77eac28 | no errors, warnings or leaks |
| Final audit: safer saves | 6c23db2 | save 15/15 |
| Final audit: unplugged gamepads; storm and frame-rate tests | 7099edd | input 10/10, storm 3/3 |
| Final audit: frame time (far people at 30 Hz, the uncle's baked poses, LODs, the spark warm-up), frame tools, no dev flags in release | a2140ec | two-player 72 fps |
| Final audit: a limiter on the Master bus | f219baa | peak -1.0 dBFS |
| Final audit: kite name tags, 15 px smallest text, the version on the menu | c6ba7a4 | playthrough shots |
| Final audit: Windows and macOS export presets, `tools/check_paths.py` | 4305ec2 | 399 paths, 0 missing; the pack runs |
| Final audit: a safety mission merged on the real server | 818e17a | +25 XP once |
| `docs/final-audit.md`, this summary, docs | this commit | |

**The last full run of the headless suite** (`tests/run_tests.sh`, 23 groups) passes: flight
14, line 12, cut 13, ai 6, launch 28, match 27, menus 15, prep 23, local 34, online 53, story
72, festival 46, audio 16, weather 60, chase 46, workshop 39, rivalry 25, faces 9, safety 41,
social 14, save 15, input 10, storm 3: **621 checks**. At other rates: cut, ai and match at 30
and 120 fps, cut at 120 Hz physics, local at 30 fps, all passing.

**Playthroughs** from the main menu with real input events (`tools/playthrough.sh single` and
`two`): no errors, warnings or leaks in either.

## Decisions made

All are in `docs/decisions.md` with their reasons.

- **Sprints 8 and 9 (1-51):** the server in Colima on macOS 13 and the test without clicks
  (1, 4); weather off in the story and online, the warning thresholds, kite season x1.15,
  cloud shadows, merged blocks and two shadow cascades, flags (5-10); one queue for the runs
  (11); chase mode (12-20); the workshop (21-29); the rivalry board (30-39); the UI push
  (40-43); the faces (44-51).
- **Sprint 10, safety missions (52-60):** the Safety tab in the story panel (52); a mission is a
  match of its own (53); each mission's wind leans toward its hazard (54); power lines only in
  that mission (55); "near the homes" is 30 m from a hut's walls (56); Clear Rooftop's crowd
  (57); Safe Landing's open area on the player's roof (58); XP through the profile, once (59);
  a tease animation for the rig (60).
- **Sprint 10, social (61-67):** six neighbours where the fight camera looks (61); two kind
  spectators in the field (62); two of six tease (63); the line pools, 12+ each (64); 2D
  bubbles over the 3D view (65); far people as baked-pose flipbooks (66); neighbours in single
  player, two-player and online, not the story or missions (67).
- **Sprint 10, final pass (68-71):** the English-only scan (68); the fonts (69); the credits
  list and check (70); a scripted playthrough instead of hand play, as nobody sits at this PC
  (71).
- **Sprint 10, final audit (72-79):** safe saves read forgivingly (72); release builds take no
  flags, Version 0.10.0 (73); kite name tags (74); smallest text 15 px (75); an unplugged pad
  pauses the match (76); frame time on the M1: the uncle's baked poses, LODs on baked poses, the
  spark warm-up, far people at 30 Hz (77); the export presets (78); a limiter on Master (79).

## Bugs fixed

Each has repro steps, cause and fix in `docs/bugs.md`.

| Bug | Fixed in |
|---|---|
| B1. An engine error when a match was left mid-frame | 77eac28 |
| B2. The two-player setup leaked two labels, with fonts and textures | 77eac28 |
| B3. Buttons whose text changed later were not in capitals | 77eac28 |
| B4. `--prep` with `--autopilot` skipped the gear check, and `--prep` repeated the walk | 77eac28 |
| B5. A broken save lost all progress | 6c23db2 |
| B6. A wrong-typed value in the save stopped the profile loading | 6c23db2 |
| B7. Unplugging a gamepad left the kite flying on its own | 7099edd |
| B8. A 140 ms stall at the first crossing of the lines | a2140ec |
| B9. The far neighbours drew every triangle | a2140ec |
| B10. The main menu said "Prototype", and release builds took dev flags | a2140ec, c6ba7a4 |
| B11. A festival cut could clip the output | f219baa |
| B12. Two-player ran under 60 fps on the M1 laptop | a2140ec |

The issues found while building each feature (the chase, the workshop, the neighbours, the
server test) are in their own docs: `docs/sprint8-9-report.md`, `docs/sprint6-online.md`.

## Audit findings and their status

From `docs/final-audit.md` (the reasons and next steps are there). All Critical and High
findings are fixed.

| ID | Finding | Severity | Status |
|---|---|---|---|
| S1 | A broken save lost all progress | Critical | Fixed |
| S2 | A wrong-typed value stopped the profile loading | High | Fixed |
| P1 | Two-player at 51 fps | High | Fixed (72 fps) |
| P2 | Rooftop at 54-60 fps | High | Fixed (71 fps) |
| P3 | A 140 ms stall at the first contact | High | Fixed |
| I1 | An unplugged gamepad left the kite flying | High | Fixed |
| AU1 | A festival cut could clip | High | Fixed |
| AC1 | Teams told apart by colour alone | High | Fixed |
| AC2 | Smallest text 13 px | High | Fixed (15 px) |
| B1 | No export presets | High | Fixed |
| B2 | Release builds took dev flags; "Prototype" on the menu | High | Fixed |
| P4 | Far neighbours drew every triangle | Medium | Fixed |
| PH1 | No check for strong wind or other frame rates | Medium | Fixed (no fault found) |
| CH2 | Old "prototype" wording in a doc comment | Low | Fixed |
| P5 | Rooftop festival only just over 60 fps | Medium | Open |
| P6 | The HUD costs about 2 ms | Medium | Open |
| P7 | A rare 80-140 ms frame from the macOS driver | Medium | Open |
| I2 | Keyboard ghosting in two-player | Medium | Open (hardware) |
| O1 | Parts tested only against the stand-in server | Medium | Open (owner checklist) |
| B3 | No export templates: the pack checked, not the binaries | Medium | Open |
| CH1 | Five scripts do several jobs | Medium | Open |
| P8 | Engine GPU timestamp queries on macOS | Low | Open (engine) |
| P9 | Texture memory high for Android | Low | Open |
| S3 | "Unicode parsing error ... NUL" at every start | Low | Open |
| AU2 | Loop seams and levels not yet heard by the owner | Low | Open |
| AC3 | No in-game key remapping | Low | Open |
| AC4 | A name tag can sit under a HUD card | Low | Open |

## Wind values

The wind as measured over whole matches (from `docs/sprint8-9-report.md`). Tuning: rooftop base
6.5 m/s, gust strength 0.32, 3.0 gusts a minute; field 7.0 m/s, 0.26, 2.5 a minute. Cloudy:
wind x1.2, gusts x1.35 and more often. Kite season: wind x1.15, gusts x1.15.

| Location | Weather | Season | Base m/s | Mean m/s | Gust peak |
|---|---|---|---|---|---|
| Rooftop | Clear | Off | 6.50 | 6.66 | x1.49 (9.7 m/s) |
| Rooftop | Clear | Festival | 7.47 | 7.71 | x1.58 (11.8 m/s) |
| Rooftop | Cloudy | Off | 7.80 | 8.14 | x1.70 (13.2 m/s) |
| Rooftop | Cloudy | Festival | 8.97 | 9.47 | x1.78 (16.0 m/s) |
| Field | Clear | Off | 7.00 | 7.15 | x1.40 (9.8 m/s) |
| Field | Clear | Festival | 8.05 | 8.26 | x1.44 (11.6 m/s) |
| Field | Cloudy | Off | 8.40 | 8.71 | x1.52 (12.8 m/s) |
| Field | Cloudy | Festival | 9.66 | 10.10 | x1.58 (15.3 m/s) |

The storm test flies a whole fight in 11 m/s with gust strength 0.45: no missed contact.

## Frame times

Apple M1 laptop (8 GB, macOS 13), 1600 x 900, vsync off, seconds 20-40 of a match flown by the
AI, HUD on. Target: 60 fps (16.7 ms).

| Case | Before the audit | Now | Draw calls |
|---|---|---|---|
| Rooftop, clear | 15.9-18.1 ms | **14.0 ms (71 fps)** | 457 |
| Field, clear | 14.5 ms | **13.8 ms (72 fps)** | 372 |
| Rooftop, festival sky, a cut | 18.5 ms | **16.5 ms (61 fps)** | 465 |
| Field, festival sky, a cut | 14.4 ms | **15.1 ms (66 fps)** | 373 |
| Rooftop, cloudy | 17.9 ms | **15.0 ms (67 fps)** | 474 |
| Two-player, rooftop | 23.6 ms | **13.8 ms (72 fps)** | 572 |
| Two-player, field | 18.4 ms | **13.5 ms (74 fps)** | 470 |
| Rooftop, 1280 x 720 | | 13.6 ms (73 fps) | 457 |

Memory on the rooftop: textures 131 MB, video memory 180 MB; 135k primitives a frame. The top
costs: the skinned people (macOS waits for the GPU at each skinning pass), the engine's own
timestamp queries, the HUD (2 ms), the neighbours (0.5 ms), shadows (0.4 ms).

## Unfinished, and why

- **The open audit items** above, each with its next step in `docs/final-audit.md`. The two
  biggest (fewer surfaces per character, splitting the HUD and the Flyer) are rebuilds that
  need a sprint of their own and the owner's eyes on the result, not a change at the end of
  this one.
- **Release binaries** (B3): the export templates (about 1 GB) aren't installed here, so the
  pack was exported and run instead. The Windows build also needs a Windows PC to run on.
- **For the owner's hands, eyes and ears:** the fight's feel (Phase 1's "satisfying to the
  owner"), the two-window online checklist in `docs/sprint6-online.md`, a real email account
  with "Stay logged in", the audio levels by ear, and two-player keys on the owner's own
  keyboard. Nobody sits at this PC, so these were driven by scripts instead.
- **Owner approvals still waiting:** the tail and handling tables (no new kite models until
  then); the festival kites fly on the provisional table, as the owner chose.
- **Left out by rule:** online hosting (the rivalry leaderboard hook stays off), props (fence,
  water tank, dish, clothesline), new kite models, any Bangla voice.
- **From Sprints 8 and 9:** Player 2 has no workshop row in the two-player setup (the build is
  saved per player, so it can come later), and online matches fly shop kites without builds
  until the server can check them.
- **The 13:50 auto-resume** (`tools/autorun.sh`) wasn't scheduled: the scheduling call was
  refused in this session, and the queue is now finished anyway.
