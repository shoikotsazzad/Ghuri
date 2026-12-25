# Bugs

Bugs found in the Sprint 10 final pass and audit, each with how to make it happen, what caused
it and the fix. Every fix is committed; the commit is named under each.

## The playthrough (25 Dec 2026)

Scripted with real input events (`tools/playthrough.sh`): single player on the rooftop from
the main menu (Start Game, Single Player, Town Rooftop, the walk up the stairs, the gear check
ticked item by item, the launch, the fight, a forced cut and a bike chase to the street, the
recovery, the relaunch, a real cut later, the finish, the pack-up, the result screen, Play
Again) and two players in the field from the main menu (Two Players, Village Field, both
players ready on the setup screen, both gear checks ticked with their own keys, the launch,
the fight, a crash, Player 1's chase, the result with a column each, Play Again), plus the
field's walk out of the hut on its own. The AI flies (`--autopilot`), nothing is saved
(`--dev-xp`). The console, the screenshots every few seconds and the exit were checked.

### B1. An engine error when a match is left mid-frame

- **Repro:** play a match to the result screen and press Play Again (or Restart Match from the
  pause menu). The console prints `ERROR: Condition "!is_inside_tree()" is true` from
  `get_global_transform`, with `_on_skeleton_updated (character_model.gd)` in the backtrace.
- **Cause:** the flyer's skeleton sends one last `skeleton_updated` while the old scene is
  being freed; the handler then reads the skeleton's global transform outside the tree.
- **Fix:** `CharacterModel._on_skeleton_updated` returns when the skeleton is no longer in the
  tree. Nothing is drawn by then anyway.

### B2. The two-player setup leaked two labels, with fonts and textures

- **Repro:** open Two Players, pick a place, then quit from the setup screen. At exit:
  `WARNING: 8 ObjectDB instances were leaked`, `RID allocations of type FontAdvanced were
  leaked`, `Texture with GL ID ... leaked`, `Resource still in use: Roboto-Variable.ttf`
  (`--verbose` names two Labels with no node path).
- **Cause:** each player's area row built an "about" label like the kite and spool rows, but
  only the kite and spool rows added it to the panel. The two orphan labels kept the theme's
  font, style boxes and the icons alive.
- **Fix:** the area row adds its label too, hidden (`local_setup.gd`). The exit is clean.

### B3. Buttons whose text changed later were not in capitals

- **Repro:** in a two-player gear check, tick an item: the button reads "Ready" (then
  "Ready!") while every other button is in capitals. The same on the online screen after
  switching to Make an Account ("Create Account") and on the waiting screen ("Cancel",
  "Back").
- **Cause:** UiFx capitalises a button's text once, when the button comes in; these scripts
  set new text afterwards.
- **Fix:** those texts are written in capitals (`gear_check.gd`, `online_menu.gd`).

### B4. `--prep` with `--autopilot` skipped the gear check, and `--prep` repeated the walk

- **Repro:** `Godot --path . -- --autopilot --prep`, start a match: the walk plays, then the
  gear check passes by itself (no panel). Or run `match.tscn -- --prep` and press R: the walk
  plays again, unlike the game.
- **Cause:** under `--autopilot` nobody counted as a player at the keys, so the gear check had
  no panel; and `--prep` applied to every match.
- **Fix:** `--prep` gives the first match its walk and gear check even under `--autopilot`,
  and keeps the players' seats (`Game.no_players()`), so the gear check waits for their
  presses while the AI flies. A restart or Play Again then goes straight to the launch, as in
  the game. Dev flags only; no player sees this.

All four: commit "Playthrough fixes".

## The final audit (25 Dec 2026)

Found while going through the ten areas of `docs/final-audit.md`.

### B5. A broken save lost all progress

- **Repro:** cut `user://profile.cfg` short or write rubbish into it (a crash or a full disk
  during a save), then start the game: level 1, no badges, no kites. Play one match and the
  rubbish is overwritten with the fresh profile, so nothing can be got back.
- **Cause:** a file that didn't load gave the defaults, the file was written in place, and
  there was no copy of the last good one.
- **Fix:** `Profile.safe_write` writes `.new`, keeps the last good file as `.bak` and only then
  swaps; `safe_read` keeps a broken file as `.broken` and reads the `.bak`. The offline queue
  does the same. Commit "Safer saves".

### B6. A wrong-typed value in the save stopped the profile loading

- **Repro:** in `profile.cfg` set `kite = 5` or `badges = "first_win"` under `[player1]`. On
  start: `SCRIPT ERROR: Invalid call. Nonexistent 'String' constructor`, and everything after
  that value keeps its default.
- **Cause:** `String(v)` doesn't take a number; `int()` and `float()` were used on whatever
  came back.
- **Fix:** every value goes through `PlayerRecord.whole`, `number`, `flag` or `text`, which
  keep the default when the type is wrong; the rivalry board keeps only values of the right
  type. Commit "Safer saves".

### B7. Unplugging a gamepad left the kite flying on its own

- **Repro:** hold pull on a gamepad and pull the cable (or let a wireless pad die). The match
  goes on; on some systems pull stays held, and the kite reels in until the line slips.
- **Cause:** nothing listened for `Input.joy_connection_changed`.
- **Fix:** the pause menu lets go of every action and opens with "Gamepad N disconnected - plug
  it back in, then Resume". Commit "Input and physics checks".

### B8. A 140 ms stall at the first crossing of the lines

- **Repro:** `match.tscn -- --location=rooftop --autopilot --frame-stats=20-40
  --frame-log=90`: one frame of 135-147 ms at the first contact, every run.
- **Cause:** the sparks' shader is built the first time it is drawn, and on macOS OpenGL that
  stalls the frame.
- **Fix:** `Match._warm_up` draws one invisible spark in front of the camera at the start;
  the worst frame of the same run is now 24-38 ms. (The dust puffs share the shader.) Commit
  "Frame time".

### B9. The far neighbours drew every triangle

- **Repro:** `--frame-stats` on the rooftop: 453k primitives with the neighbours, 120k without.
- **Cause:** `bake_mesh_from_current_skeleton_pose` drops the mesh's levels of detail, so the
  baked poses drew the full body at 30-50 m.
- **Fix:** `CharacterModel._with_lods` gives each baked pose the source mesh's LOD index lists
  (a bake keeps the vertex order): 142k primitives with all six. Commit "Frame time".

### B10. The main menu still said "Prototype", and release builds took dev flags

- **Repro:** the main menu's corner read "Prototype · v0.3.0". `Game._parse_args` read the
  command line in every build, so an exported game started with `-- --dev-xp=99999
  --debug-cut=5` would take both (found by reading the code; no release template is installed
  here to run one).
- **Fix:** the corner reads "Version 0.10.0" (`config/version`); `Game._parse_args` takes no
  flags in a release build. Commit "Frame time" (game.gd) and "Accessibility".

### B11. A festival cut could clip the output

- **Repro:** `match.tscn -- --location=field --weather=clear --date=2027-04-16 --autopilot --debug-cut=24
  --frame-stats=20-40`: "audio: Master peak +1.1 dBFS, 2 frames over -1 dBFS".
- **Cause:** the festival cheer starts on top of the crowd layer, the snap and the music, and
  nothing on Master caught the sum.
- **Fix:** a hard limiter at -1 dBFS on the Master bus; the same run peaks at -1.0 dBFS.
  Commit "Audio: a limiter on the Master bus".

### B12. Two-player ran under 60 fps on the M1 laptop

- **Repro:** `local_match.tscn -- --location=rooftop --autopilot --frame-stats=20-40`:
  19.7 ms mean (51 fps) after the B9 fix.
- **Cause:** both flyers' skeletons (animation, arm IK, fingers) were stepped and skinned every
  frame, and on macOS each skinning pass waits for the GPU.
- **Fix:** a person farther than `far_distance` (14 m) from the camera steps the skeleton at
  `far_rate` (30 Hz); the shared camera is always that far back. 13.8 ms (72 fps) on the
  rooftop, 13.5 ms (74 fps) in the field. Commit "Frame time".
