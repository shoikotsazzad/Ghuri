# Sprint 5: local two-player (one PC)

Two people fight on one computer and one screen: one on the left of the keyboard (or the
first gamepad), the other on the right of the keyboard (or the second gamepad). No
networking in this sprint. The local match code stays separate from the single-player
match so that online play can be added in Sprint 6 without changing it.

## Part A: audit (what already exists)

Sprint 4 already laid most of the groundwork:

| Area | Already there | Still missing |
|---|---|---|
| Input | `p1_*` and `p2_*` actions in the Input Map (`tools/setup_input_map.gd`); `PlayerInput.prefix` reads a player's own actions | `menu` and `restart` on the gamepad answer only the first pad |
| Profile | Two `PlayerRecord`s (Player 1, Player 2) in one save; `record_for(index, ...)`, `select_kite(k, index)`, `select_spool(s, index)`, nosedive penalty per slot; `Game.player_index("Player2") == 1` | Per-player kite and spool getters in `Game` |
| Kites | Every `KiteType` has a second colourway (`second_*`, `colours(second)`) | Using it for player 2 |
| Theme | `PlayerOnePanel` / `PlayerTwoPanel`, Team colours (`player_one`, `player_two` and their text colours), `KeyCap`, `TealButton`, `CardButton` | |
| Gear check | Builds one panel per entry of `Match.human_players()`; in two-player it shows "PLAYER 1" / "PLAYER 2" panels, each ticked by its own pull key, with Ready buttons and no keyboard focus | A match that returns two players |
| Match | One controller (`Match`) with a human player and an AI rival; `flyers()` and `human_players()` are the extension points | A local controller, a shared camera, a two-player HUD and results |
| Physics | `tuning/line_player.tres` and `tuning/line_rival.tres` are identical | Both players use `line_player.tres` (one shared data file) |

## Inputs

| Action | Player 1 | Player 2 |
|---|---|---|
| Pull | Space, gamepad 1 A / right trigger | Enter (or keypad Enter), gamepad 2 A / right trigger |
| Steer | A / D, gamepad 1 left stick / d-pad | Left / Right arrows (or keypad 4 / 6), gamepad 2 left stick / d-pad |
| Reel in | S, gamepad 1 left trigger | Down arrow (or keypad 2), gamepad 2 left trigger |
| Helper launch | H, gamepad 1 Y | Right Shift, gamepad 2 Y |
| Ratchet (brass spool only) | E, gamepad 1 X | Right Ctrl, Right Alt / Option or keypad 0, gamepad 2 X |
| Restart (shared) | R, Back on either gamepad | |
| Pause (shared) | Esc, Start on either gamepad | |

Single player keeps its own actions (`pull`, `steer_left`...), which also take the arrow keys
and the left mouse button. A two-player match never reads them.

### Conflicts and ghosting (checked in Part E)

1. **Space and Enter are also `ui_accept`.** A focused button would be clicked by a pull.
   The two-player gear check and setup screen therefore give their buttons no keyboard
   focus and read each player's keys themselves. A match has no focused control.
2. **The arrows are also `ui_left/right/up/down`.** Player 2's steering would move the menu
   focus. Same fix as 1.
3. **One gamepad is always device 0,** so a single pad is player 1's. Player 2 then plays on
   the keyboard. Godot numbers pads in the order they were connected.
4. **`menu` and `restart` were on gamepad 1 only,** so player 2 could not pause or restart
   from their pad. They now answer every pad.
5. **The mouse** pulls only in single player. In two-player, clicking the menus never pulls.
6. **Keyboard ghosting:** cheap keyboards drop some three- and four-key chords, usually
   inside one area of the key matrix. The two layouts sit at opposite ends of the keyboard,
   which helps. Player 2 also has keypad keys (Enter, 4, 6, 2, 0) for keyboards that ghost
   on the arrows, and both players can use gamepads. Ghosting depends on the keyboard and
   can't be tested in code.
7. **Mac keyboards have no Right Ctrl,** so player 2's ratchet also sits on Right Alt / Option
   and keypad 0.
8. **Left and right Shift:** player 2's helper key must be the right Shift only (the event's
   key location is checked), so player 1's Shift does nothing.

## Decisions

- **Screen:** one shared screen, with one camera that keeps both kites in view.
- **Player 2's kite** always wears the kite's second colourway, so two Classic Fighters never
  look the same. Lines keep the team colours: red for player 1, violet for player 2.
- **XP:** each player earns XP into their own profile slot (Player 1, Player 2). The results
  show both totals.
- **Before the match:** two-player matches skip the walk. Both players pick a kite and spool
  on the setup screen, then each runs their own gear check at the spot. Play Again goes
  straight to the launch, like single player.
- **Who plays whom:** player 1 is the boy on the player's spot, and player 2 is the rival
  kid on the rival's spot. Each has their own helper, spool and hands.
- **No AI** in a two-player match. With `--autopilot` (demos and screenshots), the AI flies
  both kites.

## Part B: menus

- **Main menu:** a "Two Players" button under Start Game. Start Game opens a mode select:
  Single Player, Two Players (local), Back. Both two-player routes go through the location
  choice ("Where do you want to fly?"), then the setup screen.
- **Setup screen** (`src/ui/local_setup.tscn`): a PLAYER 1 panel on the left and a PLAYER 2
  panel on the right. Each has its own level, a kite and a spool from that player's
  unlocks, its control layout drawn as key caps from the Input Map, and a Ready button.
  Each player drives their own panel: steer changes the item, reel moves between kite and
  spool, and pull says ready. The mouse works too. When both are ready, the match starts
  with the gear check. Esc goes back.

## Part C: local match

- `src/match/local_match.gd` (`LocalMatch extends Match`) and `local_match.tscn`, which
  inherits `match.tscn`. `Match` gains small hooks (pilots, kites, penalty key) that the
  local match overrides. Online play in Sprint 6 can add its own controller the same way.
- Each flyer gets a `PlayerInput` with its own prefix (`p1_`, `p2_`). Kites come from each
  player's profile slot, player 2 in the second colourway. Both lines use
  `tuning/line_player.tres`.
- The rules, timer, respawns, restart and cutting (`CutManager`, between any two lines) are
  the single-player ones.
- `Match` counts air time and early snaps for both flyers, so each player gets their own XP.

## Part D: camera, HUD and results

- **Camera** (`CameraRig`, the Two players group in `tuning/camera.tres`):
  - It sits upwind of the two flyers and keeps both flyers and both kites in view.
  - First it widens the view (50° to 74°), then it pulls back (up to 30 m) as the kites
    spread.
  - A ray from the flyers to the camera keeps it out of walls and roofs. A wall close beside
    either edge of the view makes it rise until both edges see past it.
  - A flyer standing over their line card keeps their feet above it (0.26 of the screen).
    Anywhere else they stay above the toasts (0.17). The room eases in across the card's
    edge, so the view doesn't jump.
  - It widens quickly when a kite heads out of frame and narrows slowly.
- **HUD:**
  - The scoreboard shows PLAYER 1 and PLAYER 2, each with a colour dot and a kite icon.
  - Player 1's line card is at the bottom left and player 2's at the bottom right; there is
    no rival card.
  - Each player's prompts sit beside their own card, along the bottom edge. Their warnings
    and states are chips on the card, and their control hints show only at their own launch.
  - "LINES CROSSED - PULL!" shows under the scoreboard, clear of the players.
  - The banners name the players.
- **Results:** the winner, the score, and for each player the time their kite survived, the XP
  earned with a level bar, and any level-ups, unlocks and badges. The buttons are Play Again,
  Change Kite (back to the setup screen, for both players), Main Menu and Quit.

## Part E: testing

A headless `local` test covers:

- the full cycle for both players (gear check, launch, fight, cut, respawn, result,
  pack-up);
- simultaneous inputs reaching only their owner;
- each player's helper moving only their own kite;
- both players pausing;
- keyboard and gamepad routing by device.

The single-player tests must still pass. The conflicts above are listed with their repro
steps and fixes below.

### Conflict log

Each entry gives how to reproduce it, what was done and what checks it.

1. **A pull clicks the focused button** (Space and Enter are also `ui_accept`).
   - **Repro:** in a match, press Esc and press Space at the same moment: the pause menu
     opens with Resume focused, and the Space press resumes at once. At the end of a match,
     press Space or Enter just as the result screen appears: Play Again restarts the match.
     The local test found it: a scripted pull restarted the scene under it and the test
     stopped with `SCRIPT ERROR: Invalid access to property or key 'physics_frame' on a
     base object of type 'null instance'`.
   - **Fix:** the pause menu and the result screen give keyboard focus to a button only
     after `focus_delay` (0.5 s and 1.0 s), and nothing has focus before then. The setup
     screen and the gear check have no focusable buttons. Single player had the same
     problem (Space is its pull too) and gets the same fix.
   - **Checked by:** "a pull pressed as the pause menu opens doesn't take Resume" (local
     test).
2. **Player 2's arrows move the menu focus** (they are also `ui_left/right/up/down`).
   - **Repro:** on the setup screen, player 2 presses Left or Right to change their kite;
     with focusable buttons, the focus would jump between both panels.
   - **Fix:** the setup buttons take no focus. Each panel reads only its own player's
     actions. In the pause menu and on the result screen, the arrows move between buttons
     for either player, as menus should.
3. **One gamepad is always player 1's** (Godot numbers pads 0, 1... in the order they are
   connected).
   - **Repro:** plug in one pad and start a two-player match. The pad flies player 1 (as do
     player 1's keys), so player 2 has to use the keyboard.
   - **Decision:** kept, as the brief asks (gamepad 1 is player 1's, gamepad 2 is player
     2's). Each setup panel says "OR GAMEPAD n" and adds "· CONNECTED" when that pad is
     there.
4. **Only the first pad could pause or restart.**
   - **Repro (before Part B):** in a two-player match, press Start on gamepad 2: nothing
     happens.
   - **Fix:** `menu` (Start) and `restart` (Back) answer every pad (`ALL_PADS`, device -1).
   - **Checked by:** "Esc and Start on either gamepad pause and resume the match" and the
     routing check.
5. **The mouse** pulls in single player only. `p1_pull` has no mouse button, so clicking a
   menu or the setup screen never pulls a kite. Checked by the routing check (the left
   mouse button reaches no two-player action).
6. **Keyboard ghosting.**
   - **Repro:** depends on the keyboard. On a cheap keyboard, player 1 holds Space + A + S
     while player 2 holds Enter + Left; some of the presses may not arrive.
   - **Mitigation:** the two layouts sit at opposite ends of the keyboard. Player 2 also has
     keypad keys (Enter, 4, 6, 2, 0), and both players can use gamepads. Ghosting is a
     property of the keyboard's wiring, so it can't be tested in code.
   - **Checked by:** the routing check, which shows that every keypad key reaches player 2.
7. **Mac keyboards have no Right Ctrl.** Player 2's ratchet also sits on Right Alt /
   Option and on keypad 0. Checked by the routing check.
8. **Left Shift must not launch player 2's helper.**
   - **Repro:** player 1 presses the left Shift; if the key's location weren't checked,
     player 2's helper would walk out.
   - **Fix:** `p2_helper_launch` is the right Shift only (`KEY_LOCATION_RIGHT`). The same
     goes for the right Ctrl and Alt on the ratchet.
   - **Checked by:** the routing check (left Shift and left Alt reach nobody).
9. **Both players share pause and restart.** Either player's Esc or Start pauses for both,
   and either player's R (or Back) restarts the match for both, as the brief asks ("same
   restart").
   - **Repro:** player 1 reaches for E (ratchet) or D (steer right) and catches R: the match
     restarts for both players.
   - **Decision:** kept as the brief asks. The pause menu's Restart is the safe way. If it
     bites in play, a hold-to-restart in two-player is a small change.
10. **Helpers.** One player's helper must never move the other's kite.
    - **Checked by:** "player 2's helper takes out only player 2's kite; player 1's stays
      put", "the helper holds it on player 2's side", and on the field "both helpers out,
      each with their own kite". No conflict found: each helper only knows its own flyer,
      and they stand on the far sides from each other.

Other problems found while testing two-player:

- **A false "Reeling too fast" warning while packing up** (single player too).
  - **Repro:** finish a match. While the kites wind in by themselves (4.0 m/s), the HUD
    warns "REELING TOO FAST" because the warning starts at 80% of the 4.5 m/s nosedive
    speed.
  - **Fix:** the Flyer doesn't raise that warning during the automatic pack-up.
- **The shared camera jumped and cut kites off.**
  - **Repro:** in an autopilot field match, the zoom swung between 46° and 68° within a
    second, and a climbing kite left the top of the frame. The foot room switched between
    0.26 and 0.08 of the screen as a flyer crossed a card's edge, and the camera then
    followed slowly (1.6/s).
  - **Fix:** the foot room eases in across the edge, and the narrowest view that fits is
    found by bisection. The camera widens at 6/s and narrows at 1.6/s.
- **A wall beside the camera filled a side of the screen.**
  - **Repro:** rooftop, both kites high. The camera pulls back about 10 m and ends up beside
    a tall building, which covers the right quarter of the screen. The ray from the flyers
    to the camera passes it, so nothing caught it.
  - **Fix:** two short probes (12 m) along the edges of the view. While either hits a wall,
    the camera rises in 1 m steps (up to 12 m). In autopilot rooftop matches it rises 3–4 m
    when pulled back; on the field it never does.
- **A relaunching player's legs were behind their toast.**
  - **Repro:** rooftop, after a cut. The new kite's prompts showed beside the card while
    the flyer, outside the card column, stood at the very bottom of the frame.
  - **Fix:** feet keep 0.17 of the screen below them (above the toasts) wherever they stand.
- **Crash shake:** in single player only the player's own crash shakes the camera. In
  two-player either player's crash shakes the shared camera.

Screenshots: `screenshots/sprint5_1_mode_select.jpg`, `sprint5_2_setup.jpg`,
`sprint5_3_gear_check.jpg`, `sprint5_4_shared_camera.jpg`, `sprint5_5_hud_fight.jpg` and
`sprint5_6_results.jpg`.

Single player is unchanged apart from the two fixes that also apply to it (the focus delay
and the pack-up warning). The `flight`, `line`, `cut`, `ai`, `launch`, `match`, `menus`
and `prep` tests (137 checks) all pass, as do the 34 checks of the `local` test.
