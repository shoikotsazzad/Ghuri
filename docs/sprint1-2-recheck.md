# Sprint 1 and 2 recheck (25 December 2026)

The Phase 1 brief's scope and done-when list (Sprint 1) and the launch and landing brief's
list (Sprint 2), checked against the current build: commit 5348afb's code, Godot 4.7.2.

**How:** the headless suite (23 groups, 621 checks, all passing), the Sprint 1-2 groups again
at 30 and 120 fps (`tests/run_tests.sh launch@30 launch@120 flight@30 flight@120 line@30`:
all passing), and real game runs for what the tests don't drive (the restart key, the HUD).

**Result:** every item passes, except "the fight feels satisfying", which needs your hands.
Nothing failed, so nothing needed fixing. The feel checklist below lists the values to adjust.

## Sprint 1: the Phase 1 prototype

| Item | Result | Evidence |
|---|---|---|
| One rooftop and one field | Pass | Both locations load and play (`match` on each). They are now textured scenes, not placeholder shapes (Sprint 3A). |
| One kite as a rigid body that responds to wind, with lift and drag | Pass | `flight`: idle 20 s in the field wind without crashing (lowest 32.7 m); flat-plate normal force and drag in `kite.gd` |
| Hold a key to pull the line, release to let it out | Pass | `flight` hold: 44.1 → 26.1 m in 4 s, 40 N; `flight` rhythm and `launch` hand: line pays out on release (12.6 m as it climbs) |
| The string is a chain of segments that bends with the wind | Pass | `line`: 37 points pinned to the hand and the bridle, bows 3.9 m when taut and 4.3 m when slack |
| Cutting when two strings intersect; the cut kite drifts away | Pass | `cut`: first contact 1.8 s, cut 4.4 s; the kite drifts 40 m downwind in 5 s, free of the line. At 30, 60, 120 fps and 120 Hz physics the same (Sprint 10) |
| An AI opponent that flies, approaches the player's line, pulls and tries to cut | Pass | `ai`: cuts an idle player in 17.9 s (rooftop) and 28.5 s (field) without crashing; AI against AI, a cut in 32.7 s |
| A 2-minute timer, a win condition, a restart key and HUD text | Pass | `match`: the clock (120 s, `tuning/match.tres`) waits for the launch, the match ends on time or 3 cuts, the result matches the score. Restart: a rooftop run with `--dev-press=restart@30` went from 1:47 back to 2:00 with both kites on the ground. HUD: scoreboard, clock, wind, line and rival cards |
| Every physics and tuning value exported | Pass | All the values in the feel checklist below are exported fields on resources in `tuning/` |
| **Done when:** a 2-minute match plays through | Pass | `match` on both locations, the single-player and two-player playthroughs (Sprint 10) |
| **Done when:** the kite responds to wind and input | Pass | `flight` dive, steer (22 m right, 33 m left) and hold |
| **Done when:** cuts work reliably | Pass | `cut` at four rates; `storm`: 185 close frames in an 11 m/s gusty wind, 0 missed |
| **Done when:** the fight feels satisfying to the owner | **Needs human judgement** | Not claimed. See the feel checklist |

## Sprint 2: launch and landing

| Item | Result | Evidence |
|---|---|---|
| The player stands with the wind at their back | Pass | `prep`: at the spot they face downwind (rooftop and field) |
| A wind direction indicator on the HUD | Pass | The wind card's arrow follows the live heading (in every playthrough shot; `weather`: the heading drifts smoothly) |
| Holding a key lifts the kite to chest height; releasing lets the wind fill it | Pass | `launch` hand: lifted to 1.35 m, then up to 10.6 m on 12.6 m of line |
| The kite climbs only with enough wind and enough line out | Pass | `launch`: in 1.8 m/s it never climbs (0.1 m) and shows WIND TOO WEAK; on a short line it stays under 1.9 m above the hand |
| A helper launch, with the start distance and tug strength exported | Pass | `launch` helper: walked out 15.6 m, the tug lifts it to 12.3 m. `helper_distance` and `tug_strength` in `tuning/launch.tres` |
| Letting out line with no tension drops the kite; the threshold exported | Pass | `launch` slack: lift falls to 0.30 and the kite drops 37.7 → 32.0 m. `drop_tension_threshold` |
| An exported bridle height: low sinks, high dives or spins | Pass | `launch` bridle: 0.20 sinks, 0.85 spins (0.33 against 0.06 rad/s) and dives |
| A HUD hint when sinking or diving | Pass | `launch`: the SINKING and DIVING warnings; the DIVING chip shows in the two-player playthrough |
| A reel key winds in with light tension, so the kite settles gently | Pass | `launch` land: down in 20 s, at most 12 N, no crash, at the flyer's feet |
| Reeling too fast nosedives: a visible crash and a handling penalty next match, exported | Pass | `launch` nosedive: tips over in 0.27 s, crashes, throws up dust. `match`: last match's penalty applies once (handling 0.85). `nosedive_handling_penalty` |
| After the match the kite lands and the line winds onto the spool | Pass | `launch` pack: lands and winds on in 15 s. `match`: both kites pack away 12 s after the end |
| **Done when:** launch, fly, fight, land and pack up without jumping, stalling or tangling | Pass | `launch`: the largest step 0.12-0.16 m a frame in every launch and landing (no jumps); no crash while packing (`match`); same at 30 and 120 fps |

## The feel checklist (needs the owner's check)

Play three matches on each location, then change one value at a time in the Inspector. Every
value is an exported field; where the `.tres` doesn't set it, it uses the class default shown,
and setting it in the `.tres` overrides that.

| Feel | Value (file) | Now | What it changes |
|---|---|---|---|
| How fast the kite turns when you let it go slack | `steer_rate_slack_deg` (`tuning/kite.tres`) | 320 deg/s | The fighter kite's spin; higher is twitchier |
| How it turns while pulled taut | `steer_rate_taut_deg` (`kite.tres`) | 140 deg/s | Control while dashing |
| How hard a pull dashes it toward its nose | `trim_angle_deg` (`kite.tres`) | 18° | The "pull to dash" punch; higher dashes harder |
| How strongly it climbs and pulls | `lift_slope`, `sail_area` (`kite.tres`) | 3.2, 0.36 m² | Line tension in the hand, climb speed |
| Reel speed | `pull_speed` (`tuning/line_player.tres`) | 5.0 m/s | How fast pulling brings the kite in |
| How much the hand can hold before the line slips | `hand_max_tension` (`line_player.tres`) | 40 N | Strength in a duel |
| How easily the kite takes line when you let go | `payout_tension`, `payout_max_speed` (`line_player.tres`) | 5 N, 9 m/s | Letting out (dheel) feel |
| Line springiness | `stiffness`, `damping` (`line_player.tres`) | 70, 3.0 | How the line answers a tug |
| How long a duel lasts | `base_cut_rate` (`tuning/cut.tres`) | 0.08 | First contact to cut is about 2.6 s in the cut test; lower makes longer duels |
| Pulling against letting out in a duel | `pull_spread_weight`, `payout_spread_weight`, `tension_reference`, `slack_cut_factor` (`cut.tres`) | 1.0, 0.6, 8 N, 0.3 | How much moving line spreads the wear, and how much a slack line is spared |
| The cut's punch | `cut_slowmo_scale`, `cut_slowmo_seconds` (`cut.tres`) | 0.35, 0.45 s | The slow motion at a cut |
| How good the rival is | `reaction_time`, `aim_error_deg` (`tuning/ai_rival.tres`) | 0.25 s, 8° | The AI cuts an idle player in 18-29 s now |
| Match length and pace | `duration`, `cuts_to_win`, `respawn_delay` (`tuning/match.tres`) | 120 s, 3, 3 s | |
| The wind | `base_speed`, `gust_strength` (`tuning/wind_rooftop.tres`, `wind_field.tres`) | 6.5 / 7.0 m/s, 0.32 / 0.26 | How lively the sky is |
| Line at the launch | `start_length` (`line_player.tres`, `line_rival.tres`) | 40 m | How soon the kites can reach each other |

**Status:** waiting for the owner. The fight is not marked as satisfying until you say so.
