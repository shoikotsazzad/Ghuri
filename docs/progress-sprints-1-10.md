# Progress

The queue for the autonomous runs (`tools/autorun.sh`). Work down it in order and tick each
item when it is done and verified. Sprints 8 and 9 come first, then Sprint 10 (docs/decisions.md,
decision 11).
- Sprint 8-9 brief: `docs/sprint8-9-brief.md`.
- Sprint 10 brief: `tools/prompts/main.txt`.

## Before starting (25 December 2026, 10:15)

- [x] Headless checks: all 14 groups pass (flight 14, line 12, cut 13, ai 6, launch 28, match 27,
  menus 14, prep 23, local 34, online 53, story 72, festival 46, audio 16, weather 60).
- [x] Game launched: matches on the rooftop and the field in clear and cloudy weather, no errors.
- [x] Sprint 6 server test: passed against the real local Nakama server (docs/sprint6-online.md).

## Sprints 8 and 9

- [x] A. Audit (docs/sprint8-9-audit.md)
- [x] B. Wind and weather: gusts, drift, clear and cloudy, kite season, HUD warnings, weather
  card, flags, gust lean, tree LOD, frame time, tests (commit f333c79)
- [x] C. Chase mode: landing spots, guided drift, marker with distance arrow, run and bike (Shift),
  recovery prompt and re-launch, two-player markers, tuning/chase.tres, tests (chase 46/46)
- [x] D. Kite workshop: Workshop tab, frames, colours, tails, modifiers with the English effect
  line (green and red arrows), "workshop" save key, docs/workshop-balance.md, no-dominant-build test
- [x] E. Neighbourhood rivalry: weekly board (cuts, longest flight, wins, best recovery), areas at
  setup, Monday reset, week start stored, "Your area" card, Nakama leaderboard hook, tests
- [x] F. UI push: selection light sweep, workshop and chase screens in the theme, wipes
- [x] G. Faces: oval heads, almond eyes with lids, soft iris and catchlight, lips, skin variation,
  hair clumps, thinner face outline; screenshots in the walk, gear check and pull
- [x] Sprint 8-9 finish: full suite passing (single and two-player), docs/sprint8-9-report.md
  complete (balance table, assumptions, unfinished items), all requested screenshots, CLAUDE.md

## Sprint 10

- [x] Kite-safety missions (Safety tab, four missions, 25 XP in tuning, saved progress): safety
  test 41/41
- [x] Rooftop social features (six neighbours, two field spectators, cheer/tease/loss pools of 12+,
  no repeats, 8 s gap): social test 14/14, full suite passing, seen in game on both locations
- [x] Final pass: English-only scan (tools/check_english.py: all text is English)
- [x] Final pass: fonts (display font for titles, Roboto for body and HUD, unused fonts removed):
  three fonts, all used, all through the theme; the theme is also the project theme
- [x] Final pass: docs/credits.md complete and tools/check_credits script (tools/check_credits.py:
  220 shipped files, all credited; a Licences page in Settings for the engine's notice)
- [x] Final pass: full playthrough, single player and two-player, fixes committed (tools/playthrough.sh
  single and two: no errors, warnings or leaks)
- [x] Final pass: docs/bugs.md with repro steps, each bug fixed and committed (B1-B4)
- [x] Final audit: docs/final-audit.md (10 areas), every Critical and High fixed (11 of 11;
  the Medium and Low items left open each have a reason and a next step)
- [x] docs/session-summary.md (now docs/session-summary-sprints-1-10.md) written and committed
