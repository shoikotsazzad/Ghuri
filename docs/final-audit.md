# Final audit (Sprint 10, 25 December 2026)

The whole game checked in ten areas, as a 3D game expert would before a release. Each finding
has a severity, the fix or the next step, and its status.

- **Critical:** loses the player's progress, crashes, or stops the game from shipping.
- **High:** a clear fault most players would meet, or a target missed (60 fps, readable text).
- **Medium:** a real fault in some cases, or a cost worth cutting later.
- **Low:** a polish item, or one that can't be changed from the game's code.

**Every Critical and High finding is fixed** (11 of them). What is left is Medium and Low, each
with a reason and a next step.

**Test machine:** Apple M1 laptop, 8 GB, macOS 13, Godot 4.7.2 (Compatibility renderer, native
OpenGL). Frame times are at 1600 x 900 (screen scale 2), vsync off, seconds 20-40 of a match
flown by the AI (`--autopilot --frame-stats=20-40`), the HUD on.

## Summary

| ID | Area | Finding | Severity | Status |
|---|---|---|---|---|
| S1 | Save | A broken save lost all progress | Critical | Fixed |
| S2 | Save | A wrong-typed value stopped the profile loading | High | Fixed |
| P1 | Performance | Two-player at 51 fps | High | Fixed (72 fps) |
| P2 | Performance | Rooftop at 54-60 fps (the uncle's skinned body) | High | Fixed (71 fps) |
| P3 | Performance | A 140 ms stall at the first contact | High | Fixed |
| I1 | Input | An unplugged gamepad left the kite flying, keys held | High | Fixed |
| AU1 | Audio | A festival cut could clip (+1.1 dBFS) | High | Fixed |
| AC1 | Accessibility | Teams told apart by colour alone | High | Fixed |
| AC2 | Accessibility | Smallest text 13 px (10 px on a 720p screen) | High | Fixed |
| B1 | Build | No export presets | High | Fixed |
| B2 | Build | Release builds took dev flags; the menu said "Prototype" | High | Fixed |
| P4 | Performance | The far neighbours drew every triangle | Medium | Fixed |
| PH1 | Physics | No check for strong wind or other frame rates | Medium | Fixed (tests added; no fault found) |
| CH2 | Code health | Old "prototype" wording in a doc comment | Low | Fixed |
| P5 | Performance | Rooftop at a festival only just over 60 fps | Medium | Open |
| P6 | Performance | The HUD costs about 2 ms | Medium | Open |
| P7 | Performance | A rare 80-140 ms frame from the macOS driver | Medium | Open |
| I2 | Input | Keyboard ghosting in two-player | Medium | Open (hardware) |
| O1 | Online | Parts tested only against the stand-in server | Medium | Open (owner checklist) |
| B3 | Build | No export templates here: the pack was checked, not the binaries | Medium | Open |
| CH1 | Code health | Five scripts do several jobs (650-1330 lines) | Medium | Open |
| P8 | Performance | The engine's GPU timestamp queries cost about a quarter of the frame on macOS | Low | Open (engine) |
| P9 | Performance | 131-136 MB of textures: fine on a laptop, high for Android | Low | Open |
| S3 | Save | "Unicode parsing error ... NUL" three times at every start | Low | Open |
| AU2 | Audio | Loop seams and levels not yet heard by the owner | Low | Open |
| AC3 | Accessibility | No in-game key remapping | Low | Open |
| AC4 | Accessibility | A name tag can sit under a HUD card | Low | Open |

## 1. Performance

**Target:** 60 fps (16.7 ms) on a laptop. **Measured** on the M1 with `--frame-stats` (mean,
p95, p99, worst, draw calls, primitives, memory). The parts were found by turning them off one at
a time (`--perf-off=people,shadows,...`, `--no-neighbours`) and by sampling the process
(`sample`), one run at a time.

### Frame times

| Case | Before the audit | After |
|---|---|---|
| Rooftop, clear | 15.9-18.1 ms (55-63 fps) | **14.0 ms (71 fps)**, p95 17.6, 457 draw calls |
| Field, clear | 14.5 ms (69 fps) | **13.8 ms (72 fps)**, p95 16.5, 372 draw calls |
| Rooftop, festival sky (with a cut) | 18.5 ms (54 fps) | **16.5 ms (61 fps)**, p95 20.5, 465 draw calls |
| Field, festival sky (with a cut) | 14.4 ms (69 fps) | **15.1 ms (66 fps)** |
| Rooftop, cloudy | 17.9 ms (56 fps) | **15.0 ms (67 fps)**, p95 18.2, 474 draw calls |
| Two-player, rooftop | 23.6 ms (42 fps) | **13.8 ms (72 fps)**, worst 30 ms, 572 draw calls |
| Two-player, field | 18.4 ms (54 fps) | **13.5 ms (74 fps)** |
| Rooftop at 1280 x 720 | | 13.6 ms (73 fps) |

Runs of the same case differ by about ±1 ms, so the field festival's change is noise. The
single-player rows were measured after P2-P4; P1's step (people far from the camera) came
last and only lowers them (rooftop 14.2 → 14.0 ms).

**Memory (rooftop):** textures 131 MB (field 136), buffers 49 MB, video memory 180 MB, 135k
primitives a frame (453k before P4).

### The top five costs (rooftop, no HUD, 15.9 ms before the fixes)

1. **The skinned people: 8.1 ms** with all of them on. On macOS the Compatibility renderer
   skins with transform feedback, and Apple's OpenGL-over-Metal waits for the GPU at every pass,
   once per surface (the characters have 8-11 each). Each flyer cost about 1.3 ms in single
   player and 4 ms in two-player; the uncle 2.4-3.4 ms.
2. **The engine's GPU timestamp queries:** about 25% of the main thread in the sample, each
   one a flush on Apple's driver (P8).
3. **The HUD: about 2 ms** (P6).
4. **The far neighbours: 0.5 ms** once their baked poses had levels of detail again (P4).
5. **Shadows: 0.4 ms.** The outline pass, trees, scatter, the lines, contact shadows, flags,
   fog and glow were each inside the noise.

### Findings

- **P1 (High, fixed): two-player ran at 51 fps.** Both flyers' skeletons (animation, arm IK,
  fingers) were stepped and skinned every frame. A person farther than `far_distance` (14 m)
  from the camera now steps the whole skeleton at `far_rate` (30 Hz). The shared two-player
  camera is always that far back, and a 30 Hz pose can't be told from a 60 Hz one at that size.
  19.7 ms → 13.8 ms. In single player the camera is closer than 14 m to the boy, so his hands
  still move every frame. Commit a2140ec; `docs/bugs.md` B12.
- **P2 (High, fixed): the rooftop dipped under 60 fps, and its festival sky stayed under.** The
  uncle on the player's roof never walks, but he was a fully skinned body with hand IK. He now
  shows the baked flipbook poses the far neighbours use (`still_when_idle`, no hand IK, 30 Hz):
  2-3 ms saved. Commit a2140ec.
- **P3 (High, fixed): one frame of 135-147 ms at the first crossing of the lines,** every run.
  The sparks' shader was built the first time it was drawn. `Match._warm_up` draws one
  invisible spark in front of the camera at the start; the same run's worst frame is now 24-44
  ms. Commit a2140ec; B8.
- **P4 (Medium, fixed): the far neighbours drew every triangle.** Baking a pose dropped the
  mesh's levels of detail, so six people 30-50 m away drew 333k triangles.
  `CharacterModel._with_lods` copies the source LOD lists onto each baked pose: 20k. Commit
  a2140ec; B9.
- **P5 (Medium, open): the rooftop at a festival is only just over 60 fps** (16.5 ms, p95 20.5).
  The festival run (its far kites, an extra ambience layer and a cut) is about 2.5 ms slower
  than the plain rooftop. Next step: fewer
  surfaces per character (one texture atlas per person in `tools/blender/make_characters.py`
  would cut the skinning passes to 2-3 per body). That is a rebuild of all four characters and
  their checks, so it is left for a sprint of its own rather than squeezed in at the end.
- **P6 (Medium, open): the HUD costs about 2 ms.** Its code-drawn widgets (scoreboard, segment
  bars, chips, the wind dial, the tags) redraw every frame. Next step: redraw a widget only
  when its value changes; split the HUD script while doing it (CH1).
- **P7 (Medium, open): a rare 80-140 ms frame.** Some runs still have one, at the launch or at a
  `--debug-cut`. It was traced away from the sparks (a visible copy of the warm-up was
  checked), the HUD (`--hide-hud`), the sounds (made at setup) and the line material, so it
  looks like the macOS GL driver compiling or syncing. ANGLE was tried and is twice as slow
  overall. Next step: run the same frame log on a Windows laptop; if it is macOS only, leave it.
- **P8 (Low, open): the engine's timestamp queries.** They are inside Godot's renderer, not the
  game. Next step: check again with the next Godot 4.x release.
- **P9 (Low, open): textures.** 131-136 MB and 180 MB of video memory are fine for a laptop.
  ETC2/ASTC import is on for Android, but the 2048 px faces and the sky photo would want
  smaller copies there. Next step when Android starts: a lower texture set.

## 2. Physics at 30, 60 and 120 fps

**Checked:** the cut, AI, match and two-player test groups at other frame rates, and physics at
120 Hz (`tests/run_tests.sh cut@30 cut@120 cut@60:120 ai@30 ai@120 match@30 match@120
local@30`), plus a new storm test (`storm`): an AI-against-AI fight in an 11 m/s wind with
strong, frequent gusts, counting every frame the two strings come closer than half the contact
radius without a contact.

| Run | Result |
|---|---|
| cut at 30, 60, 120 fps and at 120 Hz physics | 13/13 each; first contact at 1.8 s and the cut at 4.3 s every time (4.4 s at 120 Hz) |
| ai at 30 and 120 fps | 6/6; the AI's cuts land within 0.1 s of the 60 fps run |
| match at 30 and 120 fps | 27/27 |
| local (two players) at 30 fps | 34/34 |
| storm (11 m/s, gust strength 0.45, 5 gusts a minute) | 3/3; strings within 0.15 m on 185 frames, **0 without a contact**; the kites stay finite; a cut at 17.2 s |

Physics is fixed at 60 Hz, so a slow display (30 fps) runs two physics steps a frame and the
simulation is the same. The side-flip test in `CutManager` (a direction-stable common normal)
catches crossings that happen between two frames.

- **PH1 (Medium, fixed): nothing checked strong wind or other rates.** No fault was found, but
  there was no test to keep it so. The storm group and the `name@FPS[:HZ]` runner are now part
  of the suite. Commit 7099edd.

## 3. Input

**Checked:** gamepads unplugged and plugged back in, pausing while the lines are hooked, pausing
on the frame of a cut, and the two-player layouts (`tests/run_tests.sh input`, 10 checks, and
`local`, 34).

- **I1 (High, fixed): an unplugged gamepad left the kite flying.** Nothing listened for
  `Input.joy_connection_changed`; on some systems pull stayed held and the kite reeled in until
  the line slipped. The pause menu now lets go of every action and opens with "Gamepad N
  disconnected - plug it back in, then Resume". The note goes when the pad is back; play waits
  for Resume. Online the menu opens as usual (the world can't stop there; the hands come off
  the line). Commit 7099edd; B7.
- **Pausing while hooked** freezes both lines' health, the kites and the clock, and the hook
  holds; after Resume the duel goes on. **Pausing on the frame of a cut** ends the cut's slow
  motion, so the menu runs at full speed, and play resumes at full speed. Both work; now tested.
- **I2 (Medium, open): keyboard ghosting in two-player.** Cheap keyboards drop some three- and
  four-key chords. The two layouts sit at opposite ends of the keyboard, player 2 also has keypad
  keys (Enter, 4, 6, 2, 0), and both players can use gamepads (`docs/sprint5-local-multiplayer.md`).
  Ghosting depends on the keyboard and can't be tested in code. Next step: the owner tries the
  two-player keys on their own keyboard; if a chord drops, move that action to the keypad set.

## 4. Save

**Checked:** `tests/run_tests.sh save` (15 checks): a missing file, a file cut short, rubbish
bytes, a file of NUL bytes, wrong-typed values, a broken version field, the version-1 file, the
backup after a broken write, and the offline queue. The profile has a version field (2) and the
version-1 migration.

- **S1 (Critical, fixed): a broken save lost all progress.** A file cut short (a crash or a full
  disk during a save) loaded as defaults, and the next save wrote over it, so nothing could be
  got back. `Profile.safe_write` now writes `.new`, keeps the last good file as `.bak`, and only
  then swaps. `safe_read` keeps a broken file as `.broken` and reads the backup. The offline
  queue does the same. Commit 6c23db2; B5.
- **S2 (High, fixed): a wrong-typed value stopped the profile loading.** `kite = 5` gave
  `Nonexistent 'String' constructor`, and everything after it kept its default. Every value now
  goes through `PlayerRecord.whole`, `number`, `flag` or `text`, which keep the default when the
  type is wrong; counts can't go below zero, volumes stay 0-1, the rivalry board keeps only
  values of the right type. A broken version field with players in it is read as version 2,
  not migrated over them. Commit 6c23db2; B6.
- **S3 (Low, open): "Unicode parsing error, some characters were replaced with (U+FFFD):
  Unexpected NUL character", three times at every start.** It comes before any game code runs,
  and it stays with a fresh profile, a rebuilt UID cache, the old logs moved away and the export
  presets moved aside, so it is not the save. It does nothing else. Next step: start the editor
  with `--verbose` to see which file the engine is reading, or let it go with the next Godot
  update.
- The online session file (`user://online.cfg`, the login token) is a plain read: a broken one
  means logging in again, never a crash. Left as it is (online code changes only for hooks).

## 5. Online

**Checked:** the online screen with no server running (an OFFLINE chip and "Can't reach the
server. Check that it is running, or play offline."; no crash, single player and two-player
still work); the offline queue and its merge; and the real Nakama 3.42.0 server in Colima,
twice: on 25 December for Sprint 6 (`docs/sprint6-online.md`) and again today with
`tests/server_check.tscn --merge-check`. Both ends: `SERVER CHECK: PASS`. Today's run added a
safety mission merged offline: +25 XP once; the same mission again and a made-up mission give
nothing (commit 818e17a). The server and Colima were stopped afterwards.

- **No missing-server crash, and an offline fallback:** matches finished away from the server
  wait in `user://offline_queue.cfg` (now with a backup, S1) and are merged, counted once, at the
  next login.
- **O1 (Medium, open): tested only against the stand-in server** (`tests/loopback_*.gd`, the
  dev view `tests/online_view.tscn`), never against the real one:
  - real latency, jitter, Wi-Fi stalls and a link that dies without a word (the loopback's
    `--latency`, `--jitter`, `--stall-every`, `--drop-at`);
  - the online screens clicked by hand (login, friends, the waiting screen, the result screen's
    "XP saved to your online account");
  - a real email account with "Stay logged in", and the offline queue merging after a restart
    on that account (both write the owner's own profile on this Mac, so they are left for the
    owner to do on purpose);
  - two PCs on different networks: hosting and NAT (no online hosting this sprint, by rule).
  Next step: the owner runs the two-window checklist in `docs/sprint6-online.md`.

## 6. Audio

**Checked:** the Master bus peak over 20 s of every frame-stats case (now printed by
`--frame-stats`), the sliders (`tests/run_tests.sh audio`, 16 checks: 50% is -6 dB, 0 is -80
dB and the effects stay put), the loops, and every file's licence.

| Case | Master peak |
|---|---|
| Field, festival, with a cut (before) | **+1.1 dBFS, 2 frames over -1** |
| Same run with the limiter | -1.0 dBFS |
| Rooftop, festival, with a cut | -1.8 dBFS |
| Rooftop, cloudy | -2.6 dBFS |
| Rooftop and field, clear | -10.1 / -16.2 dBFS |
| Two-player | -12.1 to -15.6 dBFS |

- **AU1 (High, fixed): a festival cut could clip.** The cheer starts on top of the crowd layer,
  the snap and the music. A hard limiter at -1 dBFS on Master catches it and does nothing below
  that, so the mix and the sliders are unchanged. Commit f219baa; B11.
- **Loops:** the music streams loop in the engine (`loop = true`); each ambience layer plays two
  copies that overlap at the loop (`loop_overlap`), so a recording's ends never click; the line
  scrape is a looped buffer made in code. No file carries a loop point to get wrong.
- **Sudden loud sounds:** the loudest one-shots are the snap and the cheer, and they peak at or
  under -1.8 dBFS everywhere but the clipped case above. Volumes are read back clamped to 0-1.
- **AU2 (Low, open): the loop seams and the levels have not been heard by the owner.** Headless
  runs play nothing, so this is for ears. Next step: the owner listens to a festival match and
  a story chapter; the levels are all in `tuning/audio.tres`.

## 7. Accessibility

**Checked:** the smallest text in every screen (playthrough shots in single player and
two-player), how the two sides are told apart, and the story's text.

- **AC1 (High, fixed): red and violet were the only way to tell the kites apart.** Most
  colour-blind players can tell those two, but not all, and the kites and lines carried no other
  cue. Each kite in the air now has a small tag: YOU on a filled plate in team colour, RIVAL on
  an outlined plate (a shape difference as well as a colour one), P1 and P2 in two-player, the
  friend's name online. On by default; "Name tags over the kites" in Settings turns them off.
  The HUD cards were already named in words. Commit c6ba7a4.
- **AC2 (High, fixed): the smallest text was 13 px** at the 1600 x 900 base, about 10 px on a
  720p laptop. The caption size is now 15 (12 px at 720p): chips, small capitals over values,
  key caps. They size themselves to the text; the screens were checked in the playthrough shots.
  Commit c6ba7a4.
- **Story subtitles:** the story has no voice. Every line is text in the dialogue box with the
  speaker's name, it holds the game until a press, and the story test checks that all 82 lines
  fit two rows with no key left unfilled. The neighbours' lines are speech bubbles. Nothing is
  said only in sound: a cut has the CUT banner, a crash the CRASHED banner, the hook the "LINES
  CROSSED - PULL!" plate.
- **AC3 (Low, open): no key remapping in the game.** Every control goes through the Input Map
  (two layouts, and gamepads), but changing a key needs the editor. Next step: a Controls page
  in Settings that rewrites the Input Map and saves it in the profile.
- **AC4 (Low, open): a tag can sit under a HUD card** when its kite flies behind the wind card
  (seen once in the two-player playthrough). The tags are drawn under the HUD on purpose, so
  they never cover the score. Next step: push a tag below a card's edge when they overlap.

## 8. Build and export

**Checked:** the presets, what goes in the pack, every `res://` path, and dev flags and prints
in a release build.

- **B1 (High, fixed): there were no export presets.** `export_presets.cfg` now has Windows
  Desktop (x86_64, the pack embedded, `build/windows/Ghuri.exe`) and macOS (universal, ad-hoc
  signed, `build/macos/Ghuri.zip`), both version 0.10.0. Both leave out `tests/`, `tools/`,
  `docs/`, `reference/` and CLAUDE.md, and add the licence texts that aren't resources
  (`assets/CREDITS.md`, the three fonts' OFL files, the Nakama client's LICENSE and
  VERSION.md). Commit 4305ec2.
- **The pack checked:** `--export-pack "macOS" build/pack/ghuri.pck` (103 MB, no templates
  needed), then `Godot --main-pack build/pack/ghuri.pck`: the main menu opens with no errors and
  reads "Version 0.10.0". Its file list has the credits, the OFL texts and the Nakama licence,
  and nothing from `reference/`, `tests/`, `tools/` or `docs/` (`reference/` also has a
  `.gdignore`, so Godot never imports it).
- **Every `res://` path is valid:** `python3 tools/check_paths.py` reads the shipped scripts,
  scenes, resources, shaders and settings: 399 paths, 0 missing.
- **B2 (High, fixed): release builds took dev flags, and the menu said "Prototype".**
  `Game._parse_args` read the command line in every build, so an exported game started with
  `-- --dev-xp=99999` would take it. It now returns at once when `OS.is_debug_build()` is
  false. The menu's corner reads "Version 0.10.0" from `config/version`. The game's prints are
  all behind dev flags (`--frame-stats`, `log_events`, the AI's `debug`), so a release build
  prints nothing of its own. Commits a2140ec and c6ba7a4; B10.
- **B3 (Medium, open): no export templates on this Mac,** so the Windows and macOS binaries
  weren't built or run; the pack was. The binaries are Godot's stock templates around that
  pack. Next step: install the 4.7.2 templates (free, from the editor's Export Template
  Manager, about 1 GB), export both, and run the Windows one on a Windows PC. The macOS build
  is ad-hoc signed only: Gatekeeper blocks the first start until the player allows it
  (right-click, Open). Notarising needs a paid Apple
  developer account, which this project doesn't use.

## 9. Licences

**Checked:** `python3 tools/check_credits.py`: 220 shipped files, every one listed in
`docs/credits.md` with its source, author and licence (third-party ones in
`assets/CREDITS.md` too), and every licence one we may ship: CC0 (Poly Haven, ambientCG,
BigSoundBank), CC BY 4.0 (the music, credited in Settings), OFL (the three fonts, texts shipped),
Apache 2.0 (the Nakama client, licence shipped), MIT (Godot, its notice and its parts' notices
on the Licences page in Settings). Everything else was made for the game by its own scripts.
`python3 tools/check_english.py`: all game text is English. No finding.

## 10. Code health

**Checked:** every script for prints, TODOs, dead debug code and placeholder text, and the
largest scripts for too many jobs. No TODO or FIXME in `src/`. The prints are all behind dev
flags. The bike is called a placeholder in its doc comment, which is true: it is a simple shape
built in code, and new props are out of scope.

- **CH1 (Medium, open): five scripts do several jobs.** `flyer.gd` 1334 lines (reel, launch,
  landing, pack-up, chase travel, puppet), `hud.gd` 1119 (every card, banner and plate),
  `character_model.gd` 951 (shading, animation, IK, expressions, baked poses), `online_menu.gd`
  757 and `online.gd` 701; `match.gd` 667 and `profile.gd` 656 are near the line. They work and
  are tested, and splitting them now would be a large change at the end of a sprint with no
  owner check. Next step, in this order: the HUD's cards into their own scripts (with P6), then
  the Flyer's launch and landing into a helper node, then the character's baked poses.
- **CH2 (Low, fixed):** `Sfx`'s doc comment still said "so the prototype ships no audio files";
  it now says what it makes and where the recordings are.
