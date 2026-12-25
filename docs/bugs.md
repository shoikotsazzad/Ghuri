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
