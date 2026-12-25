# Progress: the Sprint 3C completion run

The brief is `tools/prompts/main.txt`. The Sprints 1-10 queue is in
`docs/progress-sprints-1-10.md` and its summary in `docs/session-summary-sprints-1-10.md`.

## Before starting (25 December 2026)

- [x] Headless checks: all 23 groups pass, 621 checks (flight 14, line 12, cut 13, ai 6, launch
  28, match 27, menus 15, prep 23, local 34, online 53, story 72, festival 46, audio 16, weather
  60, chase 46, workshop 39, rivalry 25, faces 9, safety 41, social 14, save 15, input 10,
  storm 3), on commit 5348afb's code.
- [x] Game launched: the main menu, and a rooftop match flown by the AI for 30 s, with no errors
  or warnings in the console.

## Queue

- [x] Q1. Sprint 1 and 2 gap check (docs/sprint1-2-recheck.md, every fail fixed, the feel
  checklist for the owner): 7 Sprint 1 and 12 Sprint 2 items pass, none failed; the fight's
  feel needs the owner (15 values listed); launch, flight and line pass at 30 and 120 fps
- [x] Q2. Tail table and handling table (docs/tail-table.md, docs/handling-table.md, decisions
  80-86; the 3C design notes kept in docs/sprint3c-design.md)
- [x] Q3. Six kite models and their variants, one handling entry per kite, tails that change
  flight with a message after launch, ribbons and bow chain, a check that the six differ:
  KiteModel builds the six from separate parts, three colourways each, physical tails
  (tuning/tails.tres) with the after-launch message, the workshop's five tail choices, the
  `kites` group (30 checks); all 24 groups pass; decisions 87-95
- [x] Q4. Spools and hands: plain (22 cm drum, 16 cm discs, red tips), glass (darker wood,
  two brass bands, glitter, x1.25), ratchet (dark red wood, brass wheel; locked: nothing
  slips or pays out, reeling still works); the ratchet unlocks last and the shop says so;
  the hands measured after the IK in idle, walk, pull, reel in and launch (`spools` group,
  14 checks); decisions 96-98
- [x] Q5. Assembly checklist: the gear check's five rows are spine, bow, bridle, flying line and
  tail, each with an icon and a tick, in order (KiteAssembly); a part out of order is refused
  with the reason, and Match.begin_launch refuses a kite with no bridle, the wrong order or a
  part missing (launch_blocked); the kite on the ground and in the picture shows the parts
  that are on; 10 checks in the prep group; decisions 99-102
- [ ] Q6. Two new locations (the village field, the Old Dhaka rooftop) with the whole kite
  process working
- [ ] Q7. Props from Blender scripts (bamboo fence, water tanks, satellite dish, clothesline),
  docs/props.md
- [ ] Q8. Sprint 9 gaps (a Player 2 workshop row, builds sent online as handling values, checks)
- [ ] Q9. Festival kites (provisional values marked in code and docs, the winter kite's longer
  tail drawn and flying)
- [ ] Q10. Full re-check of Sprints 1 to 10 (every group, both playthroughs, three weathers'
  wind, frame times with the new rooftop, the audit updated)
- [ ] Q11. Final summary (docs/session-summary-v2.md)
