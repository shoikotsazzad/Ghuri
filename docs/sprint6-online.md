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
- **Docker** is not installed on the dev Mac yet. Colima (free, open source, through Homebrew)
  gives the `docker` command without Docker Desktop.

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
