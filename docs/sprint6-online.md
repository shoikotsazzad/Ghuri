# Sprint 6: online matches with friends (Nakama)

Two friends on two PCs fight each other over the internet through a Nakama server. In this
sprint the server runs only on the dev Mac, in Docker. There is no online hosting and no paid
service; the steps to host it later are written down at the end, not carried out.

## Part A: audit and plan

### What already exists

| Area | Already there | Still missing |
|---|---|---|
| Match controller | `Match` with hooks (`_setup_gear`, `_setup_pilots`, `human_players`, `can_walk_in`, `penalty_key`, `is_two_player`); `LocalMatch` shows how a controller is added beside it | Phase changes and the clock are inside `Match._physics_process`; the spots are set in `_ready` |
| Flyer | Inputs (`pull`, `steer`, `reel`) written by `PlayerInput` or `AIPilot` every physics frame; the kite state machine; signals for launch, crash, nosedive, cut, landing, pack-up | A puppet mode: no physics, follows what the network says |
| Line | Verlet chain (36 segments), for drawing and contact only; `nudge()`, `cut_at()` | A soft pull toward points received from the network |
| Cutting | `CutManager`: contact, hooks, sawing both lines, cutting the weaker | An "own line only" mode: damage only the line this PC owns |
| Wind | `FastNoiseLite` seeded from `WindSettings.noise_seed`, time advanced every physics frame | The same seed and start time on both PCs |
| Profile | Two `PlayerRecord`s in `user://profile.cfg`; the XP formula (`xp_for_match`); unlock XP on every `KiteType` and `SpoolType`; badges | A record backed by an account, and a queue for matches played offline |
| Menus | `Game` does every scene change; the mode select (Single Player, Two Players) | Online entry, login, friends, the waiting screen |
| HUD | The rival card (name, kite icon, line health, status chip) | A connection icon and the ping |

### 1. Controller: `OnlineMatch extends Match`

Same pattern as `LocalMatch`: single player and local two-player stay untouched.

- **"You" is always `player`.** On each PC the `Player` node is the person at that PC (the boy,
  red line) and the `Rival` node is the friend (the rival kid, violet line). The camera, HUD and
  gear check keep reading `player` and work unchanged.
- **One shared world.** Both PCs use the same coordinates: the host (who invited) stands at the
  location's `player_spot` and the guest at `rival_spot`. On the guest's PC the `Player` node is
  placed at the rival spot and the `Rival` node at the player spot. Buildings, roofs and wind are
  then the same for both, so a kite that crashes into a roof does so on both screens.
- **Hooks:**

  | Hook | Online |
  |---|---|
  | `_setup_gear()` | Your kite and spool from your account; your friend's from the lobby message |
  | `_setup_pilots()` | `PlayerInput` for you; a `NetPuppet` (applies what arrives) for your friend |
  | `human_players()` | You only: one gear check panel |
  | `can_walk_in()` | false: both meet at the gear check, no walk |
  | `penalty_key()` | Player 1's record |
  | `_place_flyers()` (new) | Host at the player spot, guest at the rival spot |
  | `_advance_phase()` (new) | Phases and the clock come from the server, not from local checks |

  The two new hooks are a small refactor of `Match`: today's behaviour moves into them
  unchanged.
- **Net code stays out of the match and the menus:** `src/online/` holds the `Online` autoload
  (client, session, socket, friends, presence), `OnlineMatch`, `NetPuppet` and the snapshot
  encoder. Screens (`src/ui/online/`) only call `Online` and `Game`, as the other menus do.

### 2. Device split: who simulates what

| Thing | Your PC | Your friend's PC | Server |
|---|---|---|---|
| Your kite: rigid body, lift, drag, bridle | Simulated | A puppet, drawn from your snapshots | Relays |
| Your line: Verlet chain, reel, tension, slip, ratchet, nosedive | Simulated | Simulated between your hand and your drawn kite, pulled toward your line points | Relays |
| Your launch, helper, landing, pack-up | Simulated | Follows your kite state | Relays the helper signal |
| Kite assembly, tail, gear check | Local only | Sees "ready" | Waits for both |
| Contact and hooking | Your line against the puppet line; hook forces on your kite only | The same, the other way round | |
| Sawing and the cut of your line | **Decided here** (the owner of the cut line) and sent | Applies the cut it receives | Counts the score |
| A crash of your kite | Decided here and sent | Shows it | Respawn timing |
| Phases, clock, score, result, XP | Shown; the clock runs on between updates | Shown | **Decides** (authoritative match handler) |
| Wind | Computed from the shared seed and start time | The same | Picks the seed |

The server never runs physics. It is the referee: it keeps the phase, the clock and the score,
and writes XP. Each PC owns its own kite and line, and nobody else can cut them.

### 3. Synced data and rates

Nakama's realtime socket is a WebSocket over TCP: messages arrive in order and are never lost,
but they can bunch up. The interpolation buffer absorbs that.

| Data | Direction | Op | Rate | Size |
|---|---|---|---|---|
| Kite pose: position, rotation (quaternion), velocity | owner → friend | 1 STATE (binary) | 20 Hz | 40 B |
| Flyer state: kite state, pull, reel, steer, ratchet, helper on, warning, line out, line rate, tension, line health | owner → friend | in STATE | 20 Hz | 24 B |
| Line shape: 7 points along the line | owner → friend | 2 LINE (binary) | 10 Hz | 84 B |
| Events: READY (gear checked), HELPER (on/off), TUG, LAUNCHED, CUT (segment, point, kite life), CRASH (nosedive or not), RELAUNCHED, PACKED | owner → server → friend | 3 EVENT (JSON) | when they happen | < 100 B |
| PHASE (phase, start time on the server clock, time left) | server → both | 4 | on change | < 80 B |
| CLOCK (time left, server time) | server → both | 5 | 2 Hz | < 40 B |
| SCORE (both tallies) | server → both | 6 | after a cut | < 40 B |
| RESULT (outcome, XP breakdown, where it was saved) | server → each | 7 | once | < 300 B |
| LEFT (friend gone) | server → the other | 8 | once | < 40 B |
| PING / PONG (round trip, clock offset) | PC ↔ server | 9 / 10 | 1 Hz | < 30 B |
| Lobby: name, level, kite id, spool id | both | in the join message | once | < 200 B |

About 1.9 KB/s each way during a fight.

### 4. Lag plan

- **The friend's kite** is drawn about 100 ms in the past: two snapshot intervals plus the
  measured jitter, kept between 60 and 200 ms. It moves on a cubic curve between snapshots using
  their velocities. When snapshots are late it carries on with the last velocity for up to
  250 ms, then holds still and the connection icon turns amber.
- **The friend's line** is simulated on your PC (same wind) between their hand and their drawn
  kite, and pulled softly toward the 7 points they send. So it lies where their line really is,
  give or take the 100 ms delay, and contacts start at nearly the same moment on both PCs.
- **Server clock:** from PING/PONG (offset = server time − send time − round trip / 2, keeping
  the samples with the shortest round trips). A phase change is scheduled about 250 ms ahead on
  the server clock, so both PCs start the countdown and the fight together.
- **Cuts:** the owner of the cut line decides, because only it has its exact line and health.
  The other PC only applies cuts it receives. Each kite has a life number, so a cut that
  arrives for an older kite is ignored. If both lines snap at the same moment, both cuts stand
  and both score.
- **Hooks:** each PC keeps the lines on their own sides with its own copy. When the copies
  disagree for a moment, each kite feels only its own PC's view. Sawing uses the friend's line
  rate and tension from STATE.
- **Bad connection:** a round trip over 250 ms, or no packet for 1 s, turns the icon amber. No
  packet for 5 s turns it red and shows "Connection lost". After 15 s without the friend the
  server ends the match as no contest: no result XP for anyone, but survival XP is kept.

### 5. XP and unlocks on the server

- **A Lua module** in Nakama (`tools/nakama/modules/`, no build step):
  - a storage object `profile/progress` per account, written only by the server (write
    permission 0), readable by its owner;
  - RPC `profile_get` returns it (created on the first call);
  - RPC `profile_choose` sets the kite and spool, checked against the unlocks;
  - RPC `profile_merge` adds matches played offline. Each one is capped at the most a match can
    give (a win, three cuts and survival for the whole clock);
  - the online match handler works out both players' XP with the same formula when the match
    ends, writes both profiles, and sends each player their RESULT.
- **One source of truth:** a tool script exports the XP numbers, level curve, badges and unlock
  thresholds from `tuning/progression.tres`, `kites.tres` and `spools.tres` to a JSON file the
  module reads. Change the `.tres`, rerun the export.
- **Offline fallback:** when the server can't be reached, the game plays as now with the local
  profile. Finished matches also go into a queue (`user://offline_queue.cfg`). At the next login
  the queue is merged (`profile_merge`) and the local Player 1 record is replaced by the
  account's. Player 2 (local two-player) stays local.
- **The result screen says where the XP went:** "Saved to your online account" or "Saved on this
  PC, it will sync when you're online".

### 6. Nakama versions

- **Client:** nakama-godot `master` at commit `6dc7b39` (21 Sep 2026). The last tagged release,
  v3.4.0 (19 Mar 2024), predates the Godot 4.4 update merged in February 2025; `master` also has
  the newer request timeouts and device id. Checked on Godot 4.7.2: every script compiles, a
  client and a socket are created, and a call with no server fails cleanly after its retries.
  Apache 2.0, GDScript only. The C# helpers and the Satori live-ops SDK are left out. It goes in
  `addons/com.heroiclabs.nakama/` with its licence, as the `Nakama` autoload.
- **Server:** Nakama 3.42.0 (3 Nov 2026) with PostgreSQL 16, from
  `tools/nakama/docker-compose.yml`. Ports are bound to 127.0.0.1 and it keeps the default
  development keys: local testing only.
- **Docker:** the owner picked Docker Desktop (free for personal use). It is not installed on
  the dev Mac yet, so every server run waits for it; until then the headless tests run the
  match against a GDScript copy of the referee (see Part C).

### Testing plan

- Start the server with `docker compose up` in `tools/nakama/`. Run two Godot instances on the
  same Mac, each with its own test account (a dev flag picks a device id per instance).
- Walk through: login, add a friend by username, accept and decline, online status, Join Friend
  → waiting → both in, both gear checks, launches with and without the helper, a fight, a cut
  each way, a crash, respawns, time-up, the result with XP saved on the server; stop the server
  mid-match (offline fallback), start it again (merge).
- A headless test for what needs no server: packet encoding, interpolation, the clock offset,
  the offline queue.
- Every issue goes in this file with steps to reproduce it and the fix.

## Part B: accounts and friends (done)

The local server (`tools/nakama/`, see its README), the `Online` autoload, the online screen
(login, friends, invites, the waiting screen) and test accounts (`--online-login=NAME`).

## Part C: the online match (done; the server run waits for Docker Desktop)

### What was built

- **`OnlineMatch`** (`src/online/online_match.gd`; `src/match/online_match.tscn` inherits
  `match.tscn`, and the friend's line uses `line_player.tres`). It talks only to `net`, the
  `Online` autoload in the game and a loopback stand-in in the tests.
- **Match refactor** (behaviour unchanged for single player and local two-player): the phase
  checks moved into `_advance_phase()`, the spots into `_place_flyers()`, the prep choice into
  `_take_prep()` and the end into `_end()`. New hooks with plain defaults: `is_online()`,
  `can_restart()`, `rival_title()`, `connection()`, `set_menu_open()`, `waiting_text()`.
- **Packets** (`NetSnapshot`, little-endian, with a version byte):
  - STATE, 72 B at 20 Hz: time, kite life, kite state, flags (pull, reel, ratchet, helper,
    packing, controls, launching, nosedive, line), steer, kite position, rotation (four 16-bit
    numbers), velocity, line out, line rate, tension, line health, lift and pack-up shrink (a
    byte each), the helper's position and heading.
  - LINE, 92 B at 10 Hz while the line is out: time, kite life and 7 points along the line.
  - About 2.4 KB/s of payload each way, plus the socket's envelope.
- **The friend's flyer is a puppet** (`Flyer.puppet`): no physics or input. `NetPuppet`
  plays it back:
  - Playback runs a little in the past: one send interval plus how late snapshots arrive
    plus twice their jitter, kept between 60 and 200 ms and changing slowly.
  - Between snapshots the kite follows a cubic curve through their velocities. Past the
    newest one it carries on for up to 250 ms, then holds.
  - The friend's line is simulated here between their hand and their drawn kite, and pulled
    toward their 7 points (`KiteLine.pull_toward`).
  - Cuts and crashes are events stamped with the shared clock, applied when playback reaches
    them. A cut kite's life number is never shown again.
- **Ownership:** `CutManager` wears and cuts only lines this PC owns. Your cut goes out as an
  event; the friend's cut arrives as one (`apply_remote_cut`), and their kite drifts away here
  from where it was drawn.
- **The referee** (`tools/nakama/modules/ghuri_match.lua`):
  - The phases are prep, launch (both ready), countdown (both kites up, or the launch time
    limit runs out), playing and finished.
  - Each phase change carries its time on the server clock, `phase_lead` ahead, so both PCs
    change on the same frame.
  - It counts one point per cut (a repeated life is ignored) and ends the match at
    `cuts_to_win` or time-up.
  - If a player leaves, it ends the match with no result.
  - Its numbers come from `ghuri_tuning.lua`, written from the `.tres` files by
    `tools/nakama/export_tuning.gd`.
- **One clock and one wind:** the shared clock is the server clock minus the START time. Each
  PC counts the fight down from the playing phase's start and length. The wind uses the
  server's seed, and its time follows the shared clock every frame.
- **Screens:**
  - **HUD:** the friend's name on the scoreboard and their card. A connection chip shows the
    ping, turns amber ("Slow") over `slow_round_trip` or after `quiet_after` of silence, and
    red ("Connection lost") after `lost_after`. The friend's status comes from their STATE.
    "NO CONTEST" shows with the reason.
  - **Gear check:** "Waiting for NAME" after Start, and Leave Match instead of Main Menu.
  - **Pause menu:** it doesn't stop the world; your hands come off the line. It has Resume,
    Leave Match and Quit.
  - **Result screen:** Friends instead of Play Again, no Change Kite, the friend's name, and
    No contest with the reason.
- **No contest** (`PlayerRecord.Outcome.NO_CONTEST`) gives no result XP, but cuts and time up
  still count.
- **Tests:** the `online` group (23 checks):
  - packets, playback, the clock offset and own-line sawing;
  - a whole match between two PCs, each in its own world, wired through
    `tests/loopback_net.gd` and `tests/loopback_referee.gd` (40 ms each way with jitter, each
    PC's clock a little off);
  - a friend leaving mid-match.
  - **Dev view:** `tests/online_view.tscn` shows the same pair in a window, for looking at
    online play without a server.

### Changes from the plan

| Plan | Built | Why |
|---|---|---|
| CLOCK message at 2 Hz | None | The playing phase carries its start and length on the server clock; each PC counts down from that, so the clock never jumps |
| Events for HELPER, TUG, LAUNCHED, RELAUNCHED and PACKED | In STATE | The helper (shown, where, facing) and the kite's state and life ride in every STATE, so nothing is missed; the only events are ready, up, cut and crash |
| The server times respawns | Each PC respawns its own kite | The friend's new kite shows when a new life number arrives |
| The server ends the match after 15 s without the friend | It ends at once when a player leaves; each PC ends it after `friend_gone_after` (15 s) of silence | No rejoin this sprint |
| The wind shares a seed and start time | Its time follows the shared clock every frame | Nothing drifts over a long match |
| Slow motion on a cut | Off online | One PC can't slow down the other's world |
| Pause | The world keeps going | Your hands come off the line; the friend keeps flying |

### Issues found

Most were found by the headless loopback test (`tests/run_tests.sh online`) and the dev view
(`tests/online_view.tscn`). Two were found in review (6 and 7).

1. **The server never left prep when both PCs ran under `--autopilot`.**
   - Repro: before the fix, run `tests/run_tests.sh online`. Both PCs reach LAUNCH at
     0.02 s, but the server says "prep" for the whole 300 s.
   - Cause: `Game.take_prep()` returns NONE under autopilot, so the match skipped the gear
     check and never sent "ready".
   - Fix: a `Match._take_prep()` hook. Online there is always a gear check, and with nobody at
     the keys the match sends "ready" itself.
2. **The friend's kite slid toward the middle of the field for a moment when their line was
   cut.**
   - Repro: in the loopback fight before the fix, the puppet's error jumped from about 0.3 m
     to between 5.9 and 10 m in the frames just before a cut.
   - Cause: after a cut the owner's STATE has no kite (state NONE, position at the world
     origin) but the same life number, and playback blended into it.
   - Fix: never blend between a snapshot with a kite and one without. Hold or extrapolate the
     last pose until the cut event arrives.
3. **"All packed" never came.**
   - Repro: before the fix, wait 90 s after the result in the loopback fight; `all_packed`
     stays false on both PCs.
   - Cause: the friend's kite went to PACKED from a snapshot, but nothing emitted
     `kite_packed`.
   - Fix: `Flyer.mirror()` emits it on the change to PACKED.
4. **The friend's kite hung in the sky after they left.**
   - Repro: `tests/online_view.tscn -- --autopilot --friend-leaves=34` before the fix.
   - Fix: when the friend leaves, the link drops or the friend goes quiet, their kite and
     helper are put away (`Flyer.puppet_pack()`) and their playback stops.
5. **The connection chip stretched across the screen.**
   - Repro: `tests/online_view.tscn -- --autopilot --screenshot=36` before the fix.
   - Cause: `set_anchors_preset()` keeps a control in place by rewriting its offsets, so the
     chip's left edge stayed at x = 0.
   - Fix: set all four offsets, giving an empty rect at the right edge that grows left to the
     chip's size.
6. **A cut arriving in the server tick where the fight starts would have been dropped.**
   - Found in review.
   - Fix: the referee advances its phases before it reads that tick's messages.
7. **A nosedive by the friend would have cost your next match handling.**
   - Found in review.
   - Fix: the puppet's crash shows dust and the crash, but the handling penalty stays on the
     friend's PC.
8. **Online, the screens offered things that don't exist.**
   - The control hints offered "R: restart", the result screen named the friend "RIVAL", and
     the gear check offered Main Menu.
   - Fix: restart is listed only when `can_restart()`, the result screen shows the friend's
     name, and the gear check has Leave Match.
9. **The winning cut never showed on the winner's PC, and that PC never finished packing up.**
   - Repro: before the fix, a loopback fight that ends 3-0 on a cut (the full suite hit it
     once, `tests/run_tests.sh`). The host's puppet showed only 2 of the guest's 3 cuts, and
     `all_packed` stayed false on the host for 90 s. Every time: the new check "a cut wins the
     match" (first to one cut, the guest's line cut on the guest's PC).
   - Cause: the server sends the finish right behind the cut (cut first, same link). The
     finish takes effect at once, but playback runs about 0.1 s behind, so it hadn't reached
     the cut yet. The friend's later snapshots (no kite, then PACKED) kept the cut kite's life
     number, and the "a cut kite never shows again" rule turned PACKED into NONE, so
     `kite_packed` never came.
   - Fix: at the finish the puppet plays every cut and crash that has already arrived, before
     the result (`NetPuppet.play_pending_events()`). The same order as a local match: the cut,
     then the result in the same frame. The rule now hides only snapshots that still show a
     kite.

### Still to check on the real server (Docker Desktop)

The Lua referee hasn't run yet: the tests use a GDScript copy of its rules.

1. Start the server (`docker compose up -d` in `tools/nakama`) and read its log for Lua errors.
2. Two windows (`--online-login=test1` and `test2`):
   1. invite and join;
   2. both gear checks (with the waiting text);
   3. a full match, plus one with `--autopilot` on both;
   4. a cut each way, a crash, time-up;
   5. Leave Match mid-fight;
   6. closing a window mid-fight;
   7. stopping the server mid-match.
3. Check the ping and the clock offset on a real socket.
