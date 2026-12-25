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

## Part C: the online match (done; checked on the real server)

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

## Part D: XP and unlocks on the account (done; checked on the real server)

### What was built

- **Progress on the server** (`tools/nakama/modules/ghuri_profile.lua`): one storage object
  per account (`profile` / `progress`; its owner reads it, only the server writes it) with XP,
  stats, the last 10 matches, badges, the chosen kite and spool, and the ids of the matches
  already counted. The XP and badge rules are `PlayerRecord`'s; the numbers come from
  `ghuri_tuning.lua`, which `export_tuning.gd` now also fills with the XP rules, the badges and
  what each kite and spool needs to unlock.
  - `profile_get` reads it.
  - `profile_merge` adds matches played away from the server. Each is capped at what one
    match can give (3 cuts, the fight's length), a result that can't be right is refused (a
    win without more cuts), and each id counts once. It also takes, once per PC, the
    progress made there before it had an account (a "carry", capped by its number of
    matches), and the chosen kite and spool if they are unlocked.
- **The match handler records the match.** When a match whose fight began ends, both
  players' match goes on their accounts (once per match id) and each player still in gets
  RESULT (op 7): the outcome, cuts, time up, the XP by part, old and new XP, badges and the
  account's progress. For time up each PC sends "air" events (its kite went up or came down,
  at a time on the shared clock) and the server counts the part inside the fight. A cut sent
  with "early" (too soon on a glass spool) costs its owner the spool's penalty. A match called
  off in the gear check gives nothing; one called off after the fight began is a no contest
  (cuts and time up count).
- **The game:**
  - `Profile` links Player 1 to the account that logged in, keeps the matches waiting for
    it in `user://offline_queue.cfg`, and takes the account's progress
    (`take_account()`) with the waiting matches played on top, so none disappears from the
    screen. Reports say where the XP went. Player 2 stays on this PC.
  - `ProgressSync` (`src/online/progress_sync.gd`) does one sync: link the account, send the
    queue (and a kite or spool changed here), drop what the server took, take the account's
    progress.
  - `Online` syncs after every login, and whenever matches are waiting or the kite changes
    while online. `reconnect()` logs back in quietly when the link dropped (the main menu
    and the result screen call it), so waiting matches go up as soon as the server is back.
  - The result screen: online it waits for RESULT (up to `result_wait` past its own delay,
    `tuning/online.tres`), then saves the match on this PC with the match id. A note under
    the XP says where it went: "XP saved to your online account (NAME)", "XP saved on this PC:
    it syncs to your account when you're online", "XP saved on this PC", or why it wasn't
    saved (a demo, a test run, a fight that never started). Local two-player names both
    players.
  - The badge numbers moved into `tuning/progression.tres` (`hat_trick_cuts`,
    `survivor_seconds`, `regular_matches`) so the server reads the same ones; the badge texts
    follow them.
- **Tests** (`tests/run_tests.sh online`, now 45 checks): against `tests/loopback_profiles.gd`
  (a copy of the Lua progress rules), the first login's carry, the queue while the server is
  down and the merge when it's back, a match sent twice (its answer lost) counted once, the
  caps, a match finished during a sync, an online match saved here while its RESULT was lost,
  the kite choice (a locked one refused), a second account, the queue file and the notes. In
  the loopback matches: RESULT on both PCs with the right XP, the server's time up within
  0.07 s of each PC's own, the result screens showing it, the fallback when RESULT is lost,
  and nothing recorded when the friend leaves before the fight.

### Changes from the plan

| Plan | Now | Why |
|---|---|---|
| A `profile_choose` RPC | Folded into `profile_merge`, which carries the kite and spool only when they were changed on this PC | One call writes everything, and a stale choice isn't pushed over one made on another PC |
| The local Player 1 record is replaced by the account's | Replaced, then the matches still waiting are played on top | A match finished during a sync, or while the server is down, never vanishes from the screen |
| Merge the matches played offline | Also a one-time "carry" of the progress a PC made before its first account | Otherwise the first login would replace that progress with an empty account |
| The server writes the XP at the end of every online match | Only when the fight began | A match called off in the gear check would count as a match played |
| (not planned) | "Air" events for time up, and "early" on cuts | The server only knows what the PCs tell it; these are a few small events per match |

### Issues found

1. **A saved session was forgotten when the server was down.**
   - Found in review (Part B code).
   - Repro: log in with Stay logged in, quit, stop the server, wait out the 2 h token and
     start the game. The token refresh fails because nothing answers, and `restore()` erased
     the saved session, so the player had to log in again once the server was back.
   - Fix: only a refusal from the server forgets it (`Online._unreachable()`).
2. **The Lua hasn't run.**
   - There is no Lua on the dev Mac, and a Lua runtime in a scratch Python environment wasn't
     allowed, so `ghuri_profile.lua` and the new parts of `ghuri_match.lua` are checked by
     reading only. The tests run the GDScript copies. See below.
3. **The online dev view runs both PCs on one Profile.**
   - In `tests/online_view.tscn` both result screens take their RESULT, so Player 1 ends
     up with whichever came last (in memory only; the view saves nothing). The tests let only
     the host's screen record.

### Still to check on the real server (Docker Desktop)

1. The server log after `docker compose up -d`: `ghuri_profile.lua` and `ghuri_match.lua` load,
   and `profile_get` and `profile_merge` are registered.
2. A full match in two windows: both result screens say "XP saved to your online account",
   and the console shows both accounts' `profile` / `progress` with the same numbers.
3. A match ending on 3 cuts, one ending at time-up, a Leave Match after the fight began (no
   contest, cuts and time up count) and one in the gear check (nothing recorded).
4. Stop the server mid-match: the result screen saves the match on the PC with its match id;
   start it again: it is merged, and counted once.
5. The offline steps in `tools/nakama/README.md` ("Progress without the server"), and a
   first login with progress already on the PC (the carry, once).

## Testing

The prompt's test is two Godot windows on the dev Mac with two test accounts: login, add a
friend, join, a full match, a disconnect in the middle, a reconnect, and XP saved. It ran on
25 December 2026 against the real server (see "Run on the real server" below), driven by a
script instead of clicks. The window-by-window checklist after it is still the way to see the
screens by hand.

### Run on the real server (25 December 2026)

The dev Mac runs macOS 13, and Docker Desktop needs macOS 14 or newer. So the server runs in
Colima instead (free, from Homebrew: `brew install colima docker docker-compose`), with the
same `docker-compose.yml`; see `tools/nakama/README.md`.

- **The server:** Nakama 3.42.0 and Postgres 16 came up healthy. The log shows all four modules
  (`ghuri.lua`, `ghuri_match.lua`, `ghuri_profile.lua`, `ghuri_tuning.lua`) and the four RPCs
  (`invite_friend`, `decline_invite`, `profile_get`, `profile_merge`). No Lua errors, only the
  expected warnings about the development keys.
- **The driver:** `tests/server_check.tscn` runs as two headless game processes, one per test
  account. It calls the `Online` autoload exactly as the online screen does: no new code in
  the online system. Both ends print each step and finish with `SERVER CHECK: PASS` or `FAIL`.
  The commands are at the top of `tests/server_check.gd`.

| Run | What happened | Result |
|---|---|---|
| Friends and invites | check_a sends a friend request; check_b accepts; both show online. Invite 1: check_b says no, and check_a is told within 0.3 s. Invite 2: check_b joins and START arrives with the server's wind seed | PASS |
| Full match (field, AI on both sides) | Launch, countdown and fight started on both PCs at the same server time (3 s apart in each log, because the processes started 3 s apart). The fight ran its 120 s and ended 2-0; the host sees PLAYER_WIN, the guest RIVAL_WIN. Round trip 35-115 ms, clock offset under 0.1 s | PASS |
| XP on the account | RESULT came to both: host +220 XP (100 win, 60 for 2 cuts, 60 time up; First Win, First Cut, Survivor), guest +69 (15 loss, 54 time up; Survivor). `profile_get` returns the same progress | PASS |
| Friend drops mid-fight (rooftop) | The guest's process was killed 30 s into the fight. The host ended within 0.2 s: NO CONTEST, "Check_b left the match". The server still recorded the match: no result XP, cuts and time up count (30 + 15 XP) | PASS |
| Server stopped mid-fight | `docker compose stop nakama` 15 s into the fight: both PCs ended at once with NO CONTEST, "The connection to the server dropped". The server started again cleanly | PASS |
| `profile_merge` | An offline win sent with an id adds 205 XP; the same id sent again adds nothing; a match claiming 500 cuts is capped (+250 XP) | PASS |

**Not run by the script (for the owner, with the checklist below):**
- the screens themselves, clicked by hand (the online screen, the waiting screen, the result
  screen's "XP saved to your online account" line);
- a real email account with "Stay logged in", and the offline queue merging after a restart.
  Both write the owner's own profile on this Mac (the first real account takes the progress
  already made here), so they are left for the owner to do on purpose.

### What ran without the server

- **Headless tests** (`tests/run_tests.sh online`, 53 checks): packets, playback, the clock,
  own-line cuts, the offline queue and the merge (against `tests/loopback_profiles.gd`), a
  whole match between two PCs (40 ms each way with jitter), a cut that wins, the friend
  leaving before the fight, and the host's link dropping mid-fight (below).
- **Stress runs of the dev view** (`tests/online_view.tscn`, the friend in an inset). The
  loopback now also has Wi-Fi stalls and a link that drops without a word:

  | Run | What happened |
  |---|---|
  | `--location=rooftop --autopilot --friend-view --drop-at=34` (your link dies mid-fight) | 5 s later your chip says CONNECTION LOST and the friend's kite holds still; at 15 s NO CONTEST, "The connection to the server dropped". The friend's screen says "Nothing heard from rafi for 15 seconds". Both pack up; no errors |
  | `--location=field --autopilot --friend-view --friend-drops=34` (the friend's link dies during the launch) | Your chip says WAITING FOR ARIF; at 15 s NO CONTEST. The fight never began, so nothing counts (issue 3) |
  | `--location=rooftop --autopilot --friend-view --latency=150 --jitter=60 --stall-every=5 --stall-ms=800 --match-seconds=60` | The whole match plays; the chip shows SLOW 300 MS; both screens show the same result (0-1 / 1-0) and the server's XP |

### Issues found in testing

1. **A dead link of your own blamed the friend.**
   - Found while adding the dropped link to the loopback.
   - Repro: `--drop-at=34` (above). Your own link is gone, but the chip only read the friend's
     silence, and after 15 s the match said "Nothing heard from arif for 15 seconds".
   - Fix: the server answers the pings every second, so silence from the server too means
     your own link (`server_quiet_time()` on `Online` and the loopback). Your chip says
     CONNECTION LOST, or WAITING FOR NAME when only the friend went quiet, and the end says
     "The connection to the server dropped".
2. **"Sinking - pull to climb" during the pack-up.**
   - Seen in the friend's inset of the first run, after the match ended. It affects every
     mode.
   - Repro: finish any match and watch the kite during the automatic pack-up. When it sinks,
     the plate tells you to pull, but the controls are locked.
   - Fix: no flight warnings while packing (`Flyer._update_warning`).
3. **A no contest before the fight said the cuts still count.**
   - Repro: `--friend-drops=34 --location=field` (the field's launch is longer, so the drop
     comes before the fight). The result screen said "No result, but your cuts and time up
     still count" over a +0 XP breakdown.
   - Fix: "... The fight never began, so nothing counts." and "The fight never began." under
     time survived. A test checks it.
4. **Matches waiting after a silent drop weren't sent when the server came back.**
   - Found by reading the code.
   - Repro (real server): mid-match, turn Wi-Fi off for 20 s. The socket may never close, so
     the game still thinks it is online, and the result screen's sync fails. Turn Wi-Fi back
     on and go to the main menu: `reconnect()` returned at once (only offline counts), so
     nothing was sent until the next match or login.
   - Fix: while still online, `reconnect()` sends whatever is waiting.

### Two-window test on the real server (by hand)

Start the server (`colima start` on this Mac, then `cd tools/nakama && docker compose up -d`, then `docker compose logs nakama`:
no Lua errors, and `invite_friend`, `decline_invite`, `profile_get` and `profile_merge`
registered). Then open two windows:

```
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/ui/online/online_menu.tscn
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/ui/online/online_menu.tscn -- --online-login=test2
```

- **Window 1** logs in with a real email account. It is the one that saves, so it is the
  only one that can show the offline save and the merge.
- **Window 2** is a test account. Test accounts never save, because both windows share one
  `user://` folder.
- **Before you start:** the first real account to log in on this Mac takes the progress
  already made here, once. Use the account you mean to keep, or first back up
  `~/Library/Application Support/Godot/app_userdata/Ghuri/` and put it back afterwards.

| Step | Do | Expect |
|---|---|---|
| Login | Window 1: Make an account (email, password, a username such as `tester1`), Stay logged in. Window 2 starts logged in | The friends list. A wrong password says "Wrong email or password"; with the server stopped, "Can't reach the server" |
| Add friend | Window 1: Add Friend → `test2`. Window 2: Accept | Both lists show the other as a friend, online. Quit window 2: window 1 shows them offline within a few seconds |
| Join | Window 1: Join Friend on test2, pick the rooftop. Window 2: the invite → Join | Window 1's waiting screen names test2; both load the match at the gear check |
| Full match | Tick both gear checks, launch, fight to 3 cuts or time-up | Both start together; the friend's kite moves smoothly; a cut each way; both screens show the same score and result |
| XP saved | Read both result screens; then the console (http://127.0.0.1:7351, admin / ghuri-local-admin) → Storage → `profile` / `progress` | "XP saved to your online account (TESTER1)" and "(TEST2)"; the stored XP matches each screen |
| Disconnect in the middle | Another match; mid-fight, close window 2. Then a third match where you stop the server (`docker compose stop nakama`) mid-fight | Window 1: NO CONTEST "Test2 left the match" at once. With the server stopped: NO CONTEST "The connection to the server dropped" (at once if the socket closes; after 15 s of silence if it doesn't, with CONNECTION LOST meanwhile), then "XP saved on this PC: it syncs to your account when you're online". No crash |
| Reconnect | `docker compose start nakama`, then go to window 1's main menu | It logs back in by itself and sends the waiting match: merged once (the console's `merged` list has its id, and the XP doesn't double). Restart window 1: still logged in, same XP |

The longer lists in "Still to check on the real server" under Parts C and D go with it.

## Hosting later (steps only: nothing here is done)

The local server answers only on the dev Mac (127.0.0.1) and keeps Nakama's development keys.
Before friends on other networks can play, it needs a host of its own. These are the steps for
when that day comes. Nothing below is set up, and nothing costs money until a host is picked.

1. **A host.** A small Linux machine with a public address: 2 GB of memory runs Nakama and
   PostgreSQL together comfortably (1 GB with swap is enough for a few friends), with Docker
   Engine and the Compose plugin. Some cloud providers have a free tier that fits. Heroic
   Cloud (Heroic Labs' managed Nakama) is the paid alternative that does all of this for you.
   Bandwidth is small: a STATE is 72 bytes at 20 Hz and a LINE 92 bytes at 10 Hz, so about
   2.4 KB/s from each player (roughly 6 KB/s with the WebSocket and base64 overhead), relayed
   to the other. A 4-minute match moves about 5 MB through the server.
2. **A domain name** pointing at the host (an A record), for example `ghuri.example.com`.
   TLS certificates need one.
3. **Secrets out of the files.** Keep them in `tools/nakama/.env` on the host (`chmod 600`,
   and add `.env` to `.gitignore`), never in git. Make a long random value for each
   (`openssl rand -hex 32`):
   - the database password;
   - `session.encryption_key` and `session.refresh_encryption_key` (the defaults let anyone
     forge a session);
   - `runtime.http_key`;
   - `console.username`, `console.password` and `console.signing_key`;
   - `socket.server_key`. The game ships this one in `tuning/online.tres`, so it isn't
     secret, but it shouldn't be `defaultkey`.

   Pass them to Nakama as command-line flags in a `docker-compose.prod.yml` next to the local
   one (Compose fills `${NAME}` from `.env`), for example
   `--session.encryption_key ${SESSION_KEY}`. Start it with
   `docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d`. Add
   `restart: unless-stopped` to both services there.
4. **Ports.** Keep the compose file's `127.0.0.1` bindings as they are; only the reverse
   proxy faces the internet.
   - Firewall: allow 22 (SSH with keys only, no passwords), 80 and 443. Close everything
     else.
   - The developer console (7351) stays private: reach it with
     `ssh -L 7351:127.0.0.1:7351 you@ghuri.example.com`, then open http://127.0.0.1:7351.
   - PostgreSQL (5432) is never published.
5. **TLS with a reverse proxy.** Caddy gets and renews Let's Encrypt certificates on its own
   and passes WebSockets through. Its whole `Caddyfile`:
   ```
   ghuri.example.com {
       reverse_proxy 127.0.0.1:7350
   }
   ```
   Check it from any PC with `curl https://ghuri.example.com/healthcheck`: it should answer
   `{}`.
6. **The game.** In `tuning/online.tres` set `host` to the domain, `port` to 443, `scheme`
   to `https` (the realtime socket then uses `wss` by itself) and `server_key` to the new
   key, then export the build.
   - Release builds should ignore the dev flags (`--online-login`, `--online-demo`):
     check `OS.is_debug_build()`.
   - Send the game's version in the match-join metadata and have `ghuri_match.lua` refuse a
     mismatch, so old and new builds never meet in one match.
7. **Server modules.** Copy `tools/nakama/modules/` to the host with every release. Rerun
   `export_tuning.gd` first if any tuning changed, because `ghuri_tuning.lua` must match the
   build players have.
   - Refuse device logins on the public server. They are for test accounts and would let
     anyone make accounts without an email. Add a before-hook in `ghuri.lua`:
     `nk.register_req_before(function() return nil end, "AuthenticateDevice")`.
   - Rate-limit the RPCs.
     - `profile_merge`: a match takes at least about 2 minutes, so refuse more matches than
       the real time since the last merge allows, and cap the entries per call (the client
       sends its whole queue).
     - `invite_friend`: a few invites a minute.
   - Matches played away from the server can't be checked (single-player progress is trusted
     by design), and each PC decides the cuts of its own line. That's fine among friends.
     Public matchmaking with strangers would need the server to check cuts too.
8. **Backups.** Every night, dump the database to storage off the host and keep two weeks:
   `docker compose exec -T postgres pg_dump -U postgres nakama | gzip > nakama-$(date +%F).sql.gz`.
   Try a restore into a scratch database once, so you know it works.
9. **Updates.** Before a new Nakama version: read its release notes, back up, change the image
   tag, and `docker compose up -d`. The entrypoint runs `nakama migrate up` first.
10. **Watching it.**
    - Logs: `docker compose logs -f nakama`.
    - An uptime check on `/healthcheck`.
    - Nakama's Prometheus metrics (`metrics.prometheus_port`) if you want graphs; keep that
      port private too.
11. **Accounts and privacy.** The server keeps each player's email, username, friends and
    progress.
    - Publish a short privacy policy saying so, and how to delete an account (the console can
      do it; a `delete_account` RPC would let players do it themselves).
    - The game is about kids flying kites, so if children may sign up, check the rules on
      children's data first (COPPA in the US, GDPR in the EU) before opening sign-ups.
12. **Test it like this one.** Run the two-window checklist above with the two PCs on
    different networks (one on a phone's hotspot):
    - watch the ping chip from each place;
    - restart the server mid-match;
    - restore a backup into a scratch database.
