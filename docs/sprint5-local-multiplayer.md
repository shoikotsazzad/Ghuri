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

- **Camera:** upwind of the two flyers. It frames both flyers and both kites, and pulls back
  and widens smoothly as the kites spread. A ray from the flyers to the camera keeps it out
  of walls and roofs.
- **HUD:**
  - The scoreboard shows PLAYER 1 and PLAYER 2, each with a colour dot and a kite icon.
  - Player 1's line card is at the bottom left and player 2's at the bottom right; there is
    no rival card.
  - Each player's prompts and warnings sit above their own card. Their control hints show
    only at their own launch.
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

Filled in during Part E.
