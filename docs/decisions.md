# Decisions and assumptions

Choices made without asking, with the reason for each. Newest at the bottom.

## Owner decisions (22 December 2026)

- **Festival kites:** the five festival kites fly on the provisional handling table in
  `docs/story-festivals-audio.md` (`tuning/kite_<id>.tres`, `provisional = true`, "Handling on
  trial" in the shop). Later work builds on these values.
- **Online test:** the owner asked me to install Docker and run the Sprint 6 server test.
- **Pushing:** I commit locally; the owner pushes to GitHub.

## Sprints 8 and 9

1. **Docker on this Mac.** Docker Desktop now needs macOS 14 or newer, and this Mac runs macOS
   13.5 (Homebrew: "Required: macOS >= 14"). So the Docker engine runs in Colima instead: free
   and open source (MIT), from Homebrew, a small Linux VM with the same `docker` and
   `docker compose` commands. It needs no admin password, no account and no licence. The
   server files in `tools/nakama/` are unchanged.
2. **Reference folder names.** The brief's `reference/ui`, `reference/environment` are
   `reference/UI and HUD` and `reference/Sky and Ground` + `reference/Locations` on disk (see
   the audit).
3. **Winter Heavyweight and wind.** On the provisional table it needs 1 m/s more wind and is
   36% heavier. In the normal field wind it barely leaves the ground (2.5 m in 20 s). It is
   only unlocked during the winter festival, and the festival season's wind is stronger, so
   its test runs in its own season.
4. **The server test without clicks.** The Sprint 6 test ran against the real server, driven by
   `tests/server_check.tscn` (two headless processes calling the `Online` autoload as the
   online screen does) rather than by clicking two windows. Results: `docs/sprint6-online.md`,
   "Run on the real server": everything passed. I did not log in with a real email account or
   run the offline-queue merge on this Mac, because the first real account takes the
   progress saved here; the owner does those on purpose, with the by-hand checklist.
5. **Weather is off in the story and online.** The story teaches the wind with its own words and
   timing, and both PCs in an online match must share one wind, so both fly in clear weather on
   the location's own wind. Tests fly clear unless they ask for a weather.
6. **Warning thresholds.** Measured over 6 x 2 minutes per state: with the gust warning at x1.3
   and strong wind at 12 m/s it is up 4-7% of a clear match, 10-14% cloudy and 18-22% in a
   cloudy festival match. At the first try (x1.24, 9.5 m/s) it was up 71-84% in cloudy season,
   which would make it noise. The light-wind hint needs wind under 5 m/s, which the current
   wind tuning reaches only in a forced lull: it is tested, but rare in play.
7. **Off-season wind is the location's own** (x1.0) and kite season is x1.15: "calmer out of
   season" without changing the wind every older test was tuned on.
8. **Cloud shadows** are one noise lookup per pixel on the ground and walls, and per vertex on
   leaves, bark and people (a cloud's shadow is 70-90 m across). Per pixel everywhere cost the
   field 1.8 ms.
9. **Merged blocks and two shadow cascades.** The rooftop drew about 630 draw calls a frame
   (50 fps on the M1 laptop) before Sprint 8. Baking the blocks into one mesh per surface per
   256 m chunk (StaticMerge) and two shadow cascades instead of four took it to about 330 and
   56-59 fps, with the same look (screenshots compared). What is left is CPU time (the window
   at a quarter of the pixels is no faster): five skinned characters at about 1 ms each, and
   the HUD's ~60 2D draw calls.
10. **Flags** are the national flag (green with a red disc, no text) and plain faded cloths,
    in faded colours so kites stay the only saturated colour. The brief asked for flags; they
    are not among the banned props.
11. **One queue for the auto-resume runs.** The Sprint 10 brief says Sprints 8 and 9 are built
    in a separate run. But this session will be cut off by the usage limit, and nothing else
    would pick Sprints 8 and 9 up again; two agents in one repo would also collide. So
    `docs/progress-sprints-1-10.md` lists the rest of Sprints 8 and 9 first, then Sprint 10, and
    `tools/autorun.sh` works through it in order. It also waits while another session is still
    changing files.

## Part C: chase mode

12. **The chase is how a player gets a cut kite back.** Someone playing (single player, and
    both players in a local match) runs after their own cut kite instead of waiting out the
    respawn. The match clock keeps running, so a cut costs fight time as before, but now the
    player can win some of it back: running takes about 10-12 s from the cut to the kite in
    hand, the bike about 9 s. The AI keeps its respawn, as the brief says. Story and online
    matches keep the respawn too: the story's chapters teach other things, and online the
    friend's PC would need the runner's position (online code changes only for hooks).
13. **A guided glide, not a steered physics drift.** The cut kite tumbles free on the wind for
    1.3 s, then follows a smooth curve (a cubic Bezier that starts along its drift and comes
    down from above the spot) with a falling-leaf swing and rock. Steering the free rigid body
    toward a spot left it stuck on roofs and parapets now and then; the curve always lands,
    and every glide is checked against the world with rays and lifted until nothing is in the
    way. The kite stays out of the debris list, so it is never faded or freed while chased.
14. **Landing spots are markers in the location scenes** (`Chase/LandingSpots` on the rooftop:
    seven in the street at x 10.6-11.4, z -16 to -58, clear of the lamp posts; `LandingSpots`
    in the field: ten on the open playground downwind). The kite takes the spot nearest its
    ground point plus 8 m downwind; a second chase never takes the first one's spot.
15. **Routes.** Rooftop: back past the clothesline to the stair door, a wipe, out of a street
    door on the ground floor of the same house, along the street. The two street doors (both
    houses, on the street side) are new: a door is part of the building, not one of the banned
    props. Player 2 in a local match uses their own roof's stair room and their own street
    door. Field: straight there.
16. **The bike.** Holding `bike` rides it in the street (rooftop) and anywhere on open ground
    (the field has no road on the way). It is a placeholder from simple shapes (frame, swept
    bar, saddle, rear carrier, spoked wheels: three meshes). The characters have no sitting
    animation, so the boy stands on the pedals with both fists on the grips, as boys often
    ride. Keys: Shift and pad B in single player; player 1 left Shift and pad 1 B; player 2
    Slash and keypad period and pad 2 B (right Shift is already player 2's helper).
17. **Catching.** A runner already waiting catches the kite out of the air once it is within
    2.2 m of the spot, and the loose line comes in with it (the reel-in step is skipped). This
    is what makes the bike worth holding: the glide is tuned so a runner on foot arrives a
    couple of seconds after the kite lands, and a rider is there first.
18. **Recovery.** Holding pull for 2.4 s works through reel in the loose line, pack the kite
    (it goes into the hand, carried as on the walk) and ready to launch; letting go pauses it.
    Then a wipe back to the spot, where the same kite goes down at the feet with the line tied
    on and the launch starts again (`ground_kite()`). The recovery time (cut to ready) is kept
    per match for the rivalry board's best recovery.
19. **Two players share one screen,** so there are no full-screen wipes: a runner going
    through a door is out of sight for 0.45 s. The shared camera keeps framing both spots
    while a player is away (following a runner down into the street would pull it far back
    and lose the other player's fight); each player follows their own chase by their marker
    and their status line.
20. **A safety net.** A chase still going after 45 s ends as if the kite were picked up, so a
    bug can never leave a player without a kite for the rest of the match.

## Part D: kite workshop

21. **The workshop builds the kite you fly, not a separate kite.** One build per player (frame,
    paper, tail) goes on whichever shop kite they choose, as percent changes of that kite's own
    values: "the same baseline for every kite". A kite chosen in the Kites tab keeps its
    unlock; the workshop never unlocks anything.
22. **Better and worse.** Lighter, quicker in the wind and sharper in a duel count as better
    (green); heavier, slower and blunter as worse (red). The card stats only said heavier is
    "steadier, slower to turn"; a lighter fighter kite climbs and turns sooner, so lighter is
    the better direction. The arrow always points the way the value moves; only its colour says
    better or worse, so "Weight -8%" has a green down arrow.
23. **Zero-sum parts.** Each frame and tail that changes anything has one strength and one
    weakness of the same size (8% for frames, 6% for tails), so every build's gains and losses
    add up to zero. That makes "no build wins on all three" true by construction, and the test
    checks it over every build anyway. Two of the fifteen builds stack to 14% on one value
    (a frame and a tail pulling the same way); each single choice stays within 10%.
24. **Frames are builds of the Classic shape.** No new kite models: a frame changes only the
    spine and bow's colour and thickness, and the gear check's assembly line.
25. **Paper from the approved colourways.** The paper choices are the regular shop kites'
    own colourways (each with its second colourway for player 2), and each opens with its
    kite, so the workshop doesn't give away locked looks. Festival kites' colours stay theirs.
    Paper is looks only.
26. **Tails drawn simply.** Ribbons are two streamers and the bow chain is five paper bows on
    a string, both in the kite's tail colour and in the kite mesh's tail surface, so the far
    festival kites and every other user of the mesh are unchanged. They are drawn, not
    simulated: physics and cutting stay the same. The gear check's tail line names the workshop
    tail; the paper flap keeps the advice from the wind.
27. **What a percent does.** Weight scales mass and turning inertia; wind response scales lift
    slope, both steering rates and the roll response; cut strength multiplies the line's
    manja sharpness (`Flyer.sharpness_scale` = spool x kite). The build is applied to a copy of
    the kite and its settings, so `tuning/*.tres` never change.
28. **Online flies the shop kites without builds.** Each PC wears the other's line using the
    puppet's sharpness, and the lobby (and the Lua referee) carry only the kite and spool ids,
    so a build's cut strength would count on one PC and not the other. Sending the build needs
    a server change, which is outside "online code changes only for hooks"; the hook is noted in
    `OnlineMatch._setup_gear`.
29. **Saved on this PC.** The build is kept under each player's `workshop` key in
    `user://profile.cfg` and not on the online account (the server's profile has no field for
    it), like the seen unlocks. The shop edits Player 1's build; Player 2's stays standard until
    the two-player setup gets a workshop row.

## Part E: neighbourhood rivalry

30. **Eight English area names** (`tuning/rivalry.tres`): Riverside, Old Town, Station Road,
    Mill Colony, Canal Side, Market Lane, Brick Kiln, Mango Grove. They are made up, so no real
    place is ranked, and in plain English.
31. **A player's own week stands for their area.** Each player's numbers this week (matches,
    cuts, wins, longest flight, best recovery) are kept per player and shown under the area
    they picked; changing area takes the week's numbers along. Two players in one area count
    together. This keeps the board honest on one PC: nothing is shared with other players
    until there is a server.
32. **The categories.** Most cuts and most wins add up over the week. Longest flight is the
    longest one kite stayed up without a break in a fight (new: `Match.longest_flight`). Best
    recovery is the shortest chase from the cut to the kite back in hand (`Match.best_recovery`).
    An area with no recovery yet goes to the bottom of that board and shows "-".
33. **AI neighbourhoods** fill the other areas. Their numbers are seeded from the week's
    Monday and the area's name, so they are the same all week and new each week. Their cuts
    and wins grow from 20% on Monday to all of it by Sunday night, so the board fills up as the
    week goes on. Each row says AI, and the screen's footer says what that means.
34. **Overall rank and title.** The overall rank is the sum of an area's places on the four
    boards (ties go to more cuts, then more wins). The title comes from that rank: Kings of the
    Sky, Sharp Strings, Rising Kites, Steady Hands, Rooftop Regulars, Loose Lines, Tangled
    Strings, New on the Roofs.
35. **The week** starts on Monday 00:00 by this PC's date (with any `--date` pretend, through
    `Festivals.now()`). When the Monday changes, the board starts again with the new week's
    start date. Each player's place from the week before is kept for the "Your area" card, if
    they played that week.
36. **Where areas are picked:** on the Rivalry Board screen (Player 1 and Player 2) and in the
    two-player setup (a third row, "area", under kite and spool). Until a player picks one,
    Player 1 is in Riverside and Player 2 in Old Town (Player 2 isn't shown until they pick or
    play).
37. **What counts:** every match whose fight began, recorded by the result screen. That covers
    single player, both players in a local match, and your side of an online match. Not the
    story, and nothing under autopilot or in tests (the same rule as XP).
38. **Kept on this PC** in the profile's `rivalry` section. The online hook is
    `RivalryLeaderboard` (`src/online/`): `submit()` after each match and `fetch()`, both off
    (`enabled` false). Its notes give the plan for Nakama leaderboards with a Monday reset and a
    server-checked submit, for when the game is hosted.
39. **The main menu** gets a Rivalry Board button (trophy icon) between Kite Shop and Profile.
    The menu's buttons are a little shorter so all eight fit.

## Part F: UI push

40. **A light sweep on selection.** Focus and hover already sweep a sheen across a button.
    Now a button that becomes the chosen one pops (x1.05, cards x1.03) and a brighter light
    sweeps across it: a kite or spool card, a workshop choice, a toggled tab. "Chosen" means a
    `...Selected` theme variation or a toggle button turned on, so screens need no code. While
    it stays chosen the light crosses again every 4.5 s, gently. The brighter colours are in the
    theme (`ButtonFx`: `select_color`, `card_select_color`).
41. **More energy, same look:** hover lifts a little more (x1.045, cards x1.022), a press
    squashes a little more (x0.955, cards x0.98) and springs back past its size.
42. **Changes inside a screen settle in** (`UiFx.settle_in`: a fade up from a touch smaller):
    the kite shop's tabs, a new area on the rivalry board, and the chase's recovery prompt.
    Changes between screens keep the diagonal slash wipe that every `Game` scene change already
    uses, the new Rivalry Board included.
43. **The new screens use the one theme:**
    - The workshop has choice buttons (`ChoiceButton`, `ChoiceButtonSelected`,
      `ChoiceButtonLocked`), the effect line's `BetterLabel` and `WorseLabel`, and
      `EffectArrow` colours.
    - The rivalry board has `BoardRowPanel` and `BoardRowMinePanel` rows, with the existing
      badges for AI, YOU and P2.
    - The chase prompt is a `CalloutPlate` with a `SegmentBar`.
## Part G: faces

44. **Faces: the shape follows the expression sheet** (`docs/sprint8-9-audit.md`, section 3).
    The kids' skulls are narrower (0.073 m half-width, was 0.081), taper more toward the jaw
    and end in a longer lower face with a small, rounded chin. The jaw runs low across the chin
    and rises late toward the ears, so the face is a U and not a V. Measured on the face mesh,
    the kids are now 0.65-0.69 as wide as they are tall, counting the underside. The uncle
    stays broader (0.88): the audit asks for an older, broader face.
45. **Eyes:** larger almond eyes, set about one eye width apart, with a hooded upper lid that
    cuts the top of a large iris (radius 5.0 deg, was 3.8). The iris has a darker rim and a
    lighter ring round the pupil. There is one small, soft catchlight toward the light instead
    of two hard discs, and the whites are warmer and less bright. The brows are heavier and
    sit closer to the eyes.
46. **Expression lines are painted, not sculpted.** A crease the outline could see would fold
    the inverted hull, so each character has a second face texture, `face_lines_*.png`
    (2048 x 1024; the same UVs, an even 5.7 px per degree). Red holds the happy lines (smile
    folds, the cheeks pushing up under the eyes, crinkles at the outer corners). Green holds the
    focused lines (two furrows between the brows, a crease over the bridge). Blue holds the sad
    lines (folds across the forehead, the pushed-up chin, lines down from the mouth corners).
    The toon shader multiplies each in by its shape key's weight (`expression_lines`).
47. **The happy face grins.** The texture can't open a mouth, so the grin (upper teeth and the
    dark inside of the mouth) is painted in the lines texture's alpha. Inside the grin, red says
    teeth or mouth. It fades in with the happy weight while the shape key parts the lips and
    lifts the corners. The teeth are a dim ivory (`grin_teeth` in the shader), so they never
    glow.
48. **Each CharacterModel has its own face material** (a copy of the cached one; the outline
    pass stays shared). So two helper boys on one roof keep their own expressions. There are
    four faces at most on screen, so the cost doesn't show: the frame time is the same as
    before (rooftop 17.5 ms, field 15.0 ms).
49. **A thinner, warmer outline on skin.** The face's outline is half the body's
    (`face_outline_scale` 0.5). All bare skin (face, ears, arms, legs, hands) is outlined in a
    warm dark brown (`skin_outline_color` 4a302a) instead of the purple-black on clothes. The
    jaw line no longer reads like a sticker's edge.
50. **Hair:** every clump has a crease along its outer face, so it reads as two strands.
    - **Main boy:** a fuller mop of 72 narrower clumps standing off further, with flatter clumps
      at the crown so it doesn't rise into a lump. The fringe is longer (9 locks), with four
      loose strands over the ears.
    - **Helper:** short hair combed from a side parting, and a face 4.5% longer than the main
      boy's (`head_shape`).
51. **The three looks stay:** focused, happy and sad shape keys (now with their lines), checks
    and stripes with folds, the toon shading and the hand IK are unchanged. The bodies are the
    same, so the walk, launch, pull and chase poses need no new work.

## Sprint 10: kite-safety missions

52. **The Safety tab lives in the story panel.** The main menu's column is full (eight buttons),
    so its Story button now reads "Story & Safety" and opens a panel with two tabs: Story (the
    chapters) and Safety (the four missions). Missions are all open from the start and none is
    needed for anything: a normal match never looks at them.
53. **A mission is a match of its own (`SafetyMatch`, like the story).** One flyer on the
    player's own kite and spool, no rival (his flyer is hidden and switched off), no clock, no
    score, no result screen, no rivalry board, no nosedive penalty carried out, clear weather.
    The launch is as usual; the attempt starts once the kite is up. A crash in the attempt ends
    it ("Your kite crashed. Try again."); a crash while launching only costs a new kite.
54. **Each mission's wind leans toward its hazard** (`SafetyMission.wind_turn_deg`, through a new
    Match hook `_wind_for`): Power Line Warning 38 degrees toward the street, Keep Low Near Homes
    62 degrees toward the huts. Without it the kite would never come near either. The
    location's own wind file is not changed.
55. **Power lines exist only in that mission.** Two wires per span hang from the ends of the
    existing poles' cross-arms with a 0.6 m sag (`PowerLines`, one mesh). Normal matches keep
    bare poles, so nothing changes in the fight. The "power line zone" is 4 m round any wire,
    measured from the kite and from every point of its line: a line lying on the wires is the
    real danger, not only the kite. The plate warns from 9 m.
56. **"Near the homes" is within 30 m (flat) of a hut's walls**, and the height is the kite's
    height above the ground at the flyer's spot. Only time near the homes counts toward the 30
    seconds, so the player must bring the kite over toward them, low, rather than fly far off.
57. **Clear Rooftop:** the uncle already up there counts as one. Once 20 m of line is out,
    people come up the stairs (12 s, then every 12 s, three in all); the stair door swings open
    for the first and stays open. Landing (or catching) the kite before a fourth person stands
    within 20 m is the success. The brief's fail line ("Find a quieter roof.") is kept word for
    word, though the mission doesn't move the player.
58. **Safe Landing's open area is the player's roof floor in front of the clothes line**, kept
    1 m from the parapets (`Safety/OpenAreaA` and `OpenAreaB` in the rooftop scene), outlined
    in teal. With 25 m of line let out first, any touch off that floor (a wall, a parapet, the
    stair room, the tank, another roof) ends it with "You touched a roof or wall. Bring it down
    in the open."; a landing in the street is a miss; a hard landing is a crash ("Too hard.
    Bring it down gently."); a kite caught in the hand counts as landed in the open.
59. **XP goes through the profile.** `Profile.complete_mission()` gives `xp_reward` (25, in
    `tuning/safety.tres`) once per mission, kept in the player's record (`missions` in the
    profile's player1 section). On an online account it waits in the queue as a "mission"
    entry; the server's `profile_merge` got a "mission" kind (refused if unknown, once per
    mission) and a carry from before the account brings its missions. This is a hook only: no
    other online code changed. The loopback copy in the tests does the same.
60. **A "tease" animation for the rig** (point and laugh, the left hand on the belly), built by
    `make_characters.py` for all four models, for the rooftop neighbours next. And an
    `outfit_tint` on CharacterModel, so the same model can come up the stairs in other colours.

## Sprint 10: rooftop social features

61. **Six neighbours stand where the fight camera looks.** They are on four roofs downwind of the
    player's, 30-55 m away (`Social/People` markers in `rooftop_town.tscn`): two on the low
    block straight ahead, two on the block to the left, one on the tall block behind them and
    one on the block to the right. The first placement (round the player's roof, some lower and
    some behind) was checked from the real camera: five of six were hidden by parapets or behind
    the camera, so they were moved to roofs a probe found in sight. Each marker says the model
    (the four existing rigs), an outfit tint and whether that person teases. No new models or
    props.
62. **The field has two spectators** (the uncle and the helper boy, tinted) on the grass ahead of
    the flyers, off the landing spots. They never tease: the field crowd is the player's
    village. They cheer a cut or a win and look sad at a loss, with kind lines.
63. **Who teases:** two of the six rooftop neighbours (the rival kid's rig, in other colours) are
    the rival's friends. When the player loses a kite (a cut, or a crash during the fight) or the
    match, they point and laugh and the others sulk; the bubble is a tease line half the time
    (from a teaser) and a loss line otherwise. A teaser also taunts once per hook ("Your kite is
    in trouble now.") when the lines are crossed and the player's line health is under 45%
    (`trouble_health`).
64. **The line pools** (`tuning/social.tres`): 16 cheer, 14 tease, 14 loss lines, all short
    English, with the brief's examples word for word. Each pool is a shuffle bag (`LineBag`):
    no line comes again until the whole pool has been used, and a new round never starts with
    the line that ended the last one. One bubble at a time across the whole crowd, and at least
    8 s (`bubble_gap`) between bubbles; a reaction inside the gap is shown by the bodies only.
65. **Bubbles are 2D, drawn over the 3D view** (a CanvasLayer under the HUD, the SpeechBubble
    and SpeechLabel theme types: a cream panel with a tail, Roboto). A world-space label would
    be unreadable at 30-55 m. The speaker is picked among people on screen and in sight: a ray
    from the camera against the world, plus a segment test against the blocks that have no
    collision (139 on the rooftop, which the ray can't see), so a bubble never points at a wall.
    It stays inside the screen with its tail sliding to keep pointing at the speaker.
    `--hide-hud` hides them.
66. **Far people are cheap: a flipbook of baked poses.** Each neighbour has no hand IK, no cast
    shadow (only the soft foot blob), an animation stepped at 20 Hz and no processing off
    screen. Standing, it shows baked still poses instead of the skinned body: idle, the cheer's
    crouch, jump and wide jump, the sulk, and the tease's point and laugh, flipped in the
    animation's own order and timing. They are baked once per model file at the start (over
    about 14 frames, the first person of each model hidden meanwhile) and shared by everyone
    with that model. Only a walk brings the skinned body back. Measured on the rooftop (clear,
    autopilot, 25-50 s, macOS OpenGL, 1600x900 at scale 2): without neighbours 16.6-16.9 ms
    (p95 19.4 ms); six skinned ones 21.1 ms; still copies with skinned reactions 18.2-18.3 ms
    (p95 25-30 ms, as everyone reacts at once after a cut); the flipbook 17.6 ms (p95 21.9 ms),
    112 more draw calls. Headless runs have no renderer to bake with, so there they stay
    skinned. The 140 ms worst frame shows up with and without neighbours (for the audit).
67. **Where the neighbours are:** single player, local two-player and online matches (they side
    with the player's roof: Player 1 in two-player, "you" online). Not in the story (its own
    cast) or the safety missions (the crowd mission brings its own people). `--no-neighbours`
    turns them off for frame-time comparisons.

## Sprint 10: final pass

68. **English-only scan** (`tools/check_english.py`, run on 25 Dec 2026): no Bengali script in
    any tracked file, and the only non-ASCII character in game files is the middle dot used as
    a separator (Roboto has it). Kept on purpose: the title GHURI, "Pohela Boishakh" and
    "Boishakh Sun" (the festival's name as English writing uses it) and "manja" (the kite
    fighter's word for glass-coated string, as the brief uses it). Clothes words (panjabi,
    lungi, gamcha) appear only in comments and docs. The crowd recordings are French markets,
    low-passed, with no Bangla speech. The script fails on Bengali script, any other non-ASCII
    character and a watch list of transliterated words in quoted strings.
69. **Fonts pass:** three fonts ship and all are used, all through the theme: Shrikhand (the
    logo, screen titles, headings, banners), Bebas Neue (the clock, scores, numbers, card titles
    and the short all-caps plates: warnings, tasks, the speaker's name) and Roboto in four
    weights for all body and HUD text (labels, buttons, chips, toasts, dialogue, bubbles). The
    brief's "display font for titles, Roboto for body and HUD" holds; Bebas stays on numbers as
    the project's rule says. No font is loaded outside `make_theme.gd`, no scene or script
    overrides a font or a font size, and code-drawn widgets read their font from the theme. As a
    safety net the theme is now also the project's theme (`gui/theme/custom`), so a control
    that misses it still gets Roboto rather than Godot's default font. No unused fonts to
    remove.
70. **Credits:** `docs/credits.md` is now the full list (it held only the audio): fonts,
    textures, skies, music, ambience, code (the Nakama client, Apache 2.0, and Godot Engine
    itself, MIT), everything made for the game (characters, textures, icons, the game icon...)
    and the tools that don't ship. `assets/CREDITS.md` stays the shipped copy of the
    third-party part. `tools/check_credits.py` matches every tracked file under `assets/` and
    `addons/` (and `icon.svg`) to a row: 220 files, all credited. Godot's MIT licence wants its
    notice with the game, so Settings got a Licences page (`LicencesPanel`): the engine's
    licence and copyright, the engine's third-party parts from `Engine.get_copyright_info()`,
    the asset credits and the full licence texts. The export presets (audit) must include
    `assets/CREDITS.md` and the licence texts, which are not resources.
71. **The playthrough is scripted, not hand-played:** nobody sits at this PC, so
    `tools/playthrough.sh` drives the real menus and the gear checks with real input events
    (`--dev-press`) and lets the AI fly (`--autopilot`), with screenshots every 5 s and the
    console checked for errors, warnings and leaks at exit. To make that possible `--prep` now
    gives the first match its walk and gear check even under `--autopilot`, and keeps the
    players' seats so the gear check waits for their presses. The by-hand feel (the fight
    satisfying the owner) still needs the owner's hands.

## Sprint 10: final audit

72. **Saves are written safely and read forgivingly:** the profile and the offline queue go to
    a `.new` file first; the old file, if it reads back, becomes the `.bak`; then the new file
    takes its place. A file that won't read (or reads as nothing) is copied to `.broken` and the
    backup is read instead, so one bad write never costs a player their progress. Every value
    is read by type (`PlayerRecord.whole`, `number`, `flag`, `text`): a wrong one keeps its
    default, counts can't go below zero, volumes stay 0-1. A broken version field with players
    in it is read as version 2, not migrated. The version field and the v1 migration stay.
73. **Release builds take no command-line flags:** `--dev-xp`, `--debug-cut`, `--autopilot`
    and the rest are for development; `Game._parse_args` ignores them all when
    `OS.is_debug_build()` is false. The main menu's "Prototype · v0.3.0" became "Version
    0.10.0" (Sprint 10).
74. **Kite name tags:** red and violet are told apart by most colour-blind players, but not
    all, and lines and kites carry no other cue. Each kite in the air gets a small tag: YOU
    (a filled plate in team colour) and RIVAL (an outlined plate), P1 / P2 in two-player, the
    friend's name online. On by default; "Name tags over the kites" in Settings turns them off.
    The HUD already names both sides in words.
75. **Smallest text 15 px:** the caption size (chips, small capitals over values, key caps)
    was 13 px at the 1600 x 900 base, about 10 px on a 720p laptop. It is now 15 (12 px at
    720p). Chips and key caps size themselves to the text; screens were checked in the
    playthrough shots.
76. **A gamepad unplugged pauses the match:** everything it held is let go and the pause menu
    opens with "Gamepad N disconnected - plug it back in, then Resume". The note goes when it
    is back; play resumes only on Resume. Online the menu opens as usual (the world can't stop,
    the hands come off the line).
77. **Frame time on the M1 laptop:** the cost was the skinned people. On macOS, Godot's
    Compatibility renderer skins with transform feedback, and Apple's OpenGL-over-Metal waits
    for the GPU at every one of those passes, so each skeleton update costs a sync per
    surface. The uncle (on the player's roof, never walking) now shows the baked flipbook poses
    like the far neighbours (`still_when_idle`, no hand IK, 30 Hz): 2-3 ms saved. The baked
    poses also get the source mesh's levels of detail (baking drops them): 333k primitives
    became 20k. The spark shader is drawn once at the start (`Match._warm_up`), which removed
    a 140 ms stall at the first contact. ANGLE was tried and is twice as slow. Two-player was
    still at about 51 fps (both flyers skinned every frame), so a person farther than
    `far_distance` (14 m) from the camera steps the whole skeleton (animation, arm IK,
    fingers) at `far_rate` (30 Hz) instead of every frame: the shared two-player camera is
    always that far back, and 30 Hz poses can't be told apart at that size. Two-player went
    from 19.7 ms to 13.8 ms (72 fps). The single-player camera is closer than 14 m to the
    boy, so his hands still move every frame. Fewer surfaces per character (an atlas in the
    Blender script) would save more, but it is a character rebuild and is left for later.
78. **Export presets:** Windows Desktop (x86_64, embedded pack) and macOS (universal,
    ad-hoc signed), both leaving out `tests/`, `tools/`, `docs/`, `reference/` and CLAUDE.md
    and adding the licence texts that aren't resources (`assets/CREDITS.md`, the fonts' OFL
    files, the Nakama client's licence). Export templates aren't installed on this PC; the pack
    was exported and run on its own to check that every resource is in it.
79. **A limiter on the Master bus:** at a festival the crowd's cheer, the snap and the music
    together peaked at +1.1 dBFS (two clipped frames). A hard limiter at -1 dBFS on Master
    (`default_bus_layout.tres`) holds every case under the ceiling; it does nothing below it,
    so the mix and the sliders are unchanged. Turning the cheer down instead would have made
    the festival quieter all the time for a peak that lasts two frames.

## Sprint 3C completion run

80. **The 3C descriptions are approved, and kept in the repo.** The owner approved the open 3C
    decisions in advance (`tools/prompts/main.txt`). The kite, tail, spool and prop
    descriptions written for Sprint 3C were only in an old chat message, so they are now
    `docs/sprint3c-design.md`, with the owner's 3C rulings (locked spool, scale, rival kite,
    hands). The tail table is the one drafted in Sprint 3C step 2, unchanged
    (`docs/tail-table.md`), plus a row for the festival kites (the Classic's ranges).
81. **The handling table** (`docs/handling-table.md`): the Classic Fighter keeps the values the
    game was tuned on and is the reference. Each other kite changes only what its feel calls
    for: size and sail area (sail area scales with paper area), mass, launch wind, steering,
    self-righting, slack spin, trim and the new cut strength. Changes stay within about 30% of
    the Classic, so the AI and the fight still work with every kite; the Night Hawk's line
    bites 30% more but it is the hardest to hold still. The shop's stat bars are worked out
    from the physics by fixed formulas, so they can't drift from it.
82. **Cut strength is part of a kite's physics:** `KiteSettings.cut_scale` multiplies the
    line's manja sharpness with the spool's and the workshop build's. It lives in the kite's
    own handling file, so both PCs in an online match agree on it from the kite id alone.
83. **Tails have real physics, and the standard tail is matched to the wind.** A tail adds
    weight and drag, slows the steering and steadies the kite (`tuning/tails.tres`). The wind
    sets how much tail it needs; too little and the kite wobbles in the gusts, too much in
    light air and the tail holds it down. If every kite flew the paper flap alone, the default
    kite would wobble in every rooftop match and the fight the game was tuned on would change
    for everyone. So the standard choice is "Matched to the wind": at the gear check the flyer
    ties the tail that suits the day, as a real flyer would, and the gear check's "Tail
    matched to the wind" becomes true. Flown that way, a kite flies as its table says. A
    player who picks a tail by hand gets its trade, and the message after the launch.
84. **The tail's effects are measured from the paper flap**, so a Classic with the flap alone
    flies exactly as before; the steering and spin changes and the extra drag start above
    the flap's own strength. The bow chain is the steadiest and slowest tail for its length
    (a bow catches more air than a ribbon), as the design notes say.
85. **The rival flies the matched tail too**, not the flap alone as the 3C draft said: with the
    flap alone it would wobble in the gusty rooftop wind and the AI would get worse without
    anyone choosing it.
86. **The Winter Heavyweight's long white tail** is two 2.0 m white ribbons, its own standard
    tail (the festival notes agreed a 2 m tail).
87. **One mesh per kite, coloured in its vertices.** Each of the six models is built in code
    (`KiteModel`) from separate parts (sail, spine, bow, patches, marks, bridle, border,
    tail), but they go into one surface with the colours in the vertices and one shader
    (`kite_paper.gdshader`). On the Compatibility renderer one draw call per kite matters more
    than separate materials, and the tail's flutter lives in the same shader (its distance
    down the tail in UV.x). The preview in the shop and the kite in the match use the same
    builder, so they never differ.
88. **Colourways replace the second colourway.** Each regular kite has three (`variants`), the
    festival kites keep their two. The workshop's paper is now one of the kite's own
    colourways instead of another kite's colours, so every paper fits the kite's marks (eyes,
    quarters, corners). Player 2 in a local match wears the next colourway only when both
    players fly the same kite in the same colours; otherwise each keeps what they chose.
89. **The workshop's tails are physical**, with five choices: matched to the wind (the
    standard), the paper flap only, ribbons (count and length), a bow chain (count) and none
    (the Night Hawk only). The old percent table for tails is gone; their effect line shows
    the tail's own costs (its mass against the kite's, the steering it costs). Old saves with
    the "flap" tail, or a paper named after a kite, load as the standard build.
90. **The story's tails are real tails** (short: the flap; medium: one 1.0 m ribbon; long: one
    1.5 m ribbon), and the right one is the nearest strength to the wind's need, so the lesson
    and the physics agree (long on the rooftop's 6.5 m/s, as before).
91. **The tail message after the launch** shows after the first launch of a match, and after
    later launches only when the tail is wrong, so a good tail isn't repeated at every respawn.
92. **The AI calls its helper after two failed hand launches** (`helper_after_failed_launches`).
    The bigger and heavier kites (Green Corners, the Winter Heavyweight) sometimes can't be
    hand-launched in the field's ground wind; the trace showed the same with the flap alone,
    so it isn't the tail. A real flyer would ask a friend to hold it up. Their handling table
    values stay as approved.
93. **A heavy tail costs up to 15% lift** in light air (`heavy_lift_loss`), on top of its
    weight and drag: enough to see the kite sit lower (about 3 degrees with two 2.5 m ribbons
    at 4.6 m/s), not enough to stop it flying.
94. **`tail_wind_steps` is gone** from the prep settings: the gear check's tail line now reads
    the tail actually tied on and says how it suits the wind.
95. **The standard frame's bamboo is #C9A86A**, the colour the 3C notes give for the bamboo of
    every kite; the other frames keep their own colours.
96. **Each spool type carries its own wood** (`SpoolType.wood_color`, `brass_bands`): plain
    brown, the glass-coated spool a darker wood with a brass band round the rim of each disc
    (the two bands of the 3C notes, where the eye reads them at a glance), the ratchet spool a
    dark red wood with its brass wheel on one disc. The red handle tips stay on all three.
97. **The ratchet spool says plainly that it unlocks last.** The shop adds "This spool unlocks
    last, after every other spool: at level 8 (3,500 XP)." from the catalog (worked out, so it
    follows the tuning), and a locked spool can now be picked to read it (before, a locked
    spool could only shake), its Use button reading "UNLOCKS AT LEVEL 8". The XP price is
    unchanged, so the server's numbers stay as they were.
98. **The hands:** the left fist holds the spool and the right fist pinches the line just
    above it whenever a line is tied: before the launch, at the release, flying, pulling and
    reeling in (the `spools` test measures them after the IK). Two moments have no line in
    the right hand by design: the walk to the spot (the line is tied at the gear check, so the
    right hand carries the kite by its spine) and the hand launch's lift (the right hand holds
    the kite up by its spine until the release). Both keep the spool in the left fist.
99. **The assembly checklist is the gear check's five rows**, in the brief's order: spine,
    bow, bridle, flying line, tail. "Spool loaded" became part of the flying line row (the line
    comes off the spool, which the row names), so there are still five, and the presses that
    tick them (the playthrough scripts, the story, the tests) stay the same. The story's
    chapter 2 teaches spine, bow, bridle and the flying line in that order.
100. **The order is a rule of the kite, not of the screen** (`KiteAssembly` on each Flyer): a
    part goes on only after the one before it, and only the last part on can come off.
    `Match.begin_launch()` itself refuses a kite with no bridle, with its parts on out of
    order, or with a part missing, and says why in plain words (`launch_blocked`), so no path
    (a click, a pull, the online ready) can launch a kite that isn't put together. Pull always
    fits the next part, so it never makes the order wrong; a click out of order is refused
    with the reason.
101. **The kite comes apart at the gear check**: on the ground and in the panel's picture
    only the parts that are on are drawn, so the checklist is something you see happen. The
    walk still carries it whole (it was put together at home); the paper and its flap stay,
    being the kite itself.
102. **A kite lying on the ground lays its tail along the floor** (`lie_flat` in the paper
    shader): its tail trails behind the sail in flight, which for a kite lying face up was
    under the floor, so the tail tied on at the gear check couldn't be seen.
