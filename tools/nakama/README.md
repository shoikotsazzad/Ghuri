# Local Nakama server (online play)

This folder runs a Nakama game server and its Postgres database on this computer, in
Docker, so two copies of the game can log in, add each other as friends and fly against
each other, and keep each player's XP and unlocks on their account. It is for testing only: the keys and passwords are the development defaults,
and the ports answer only on this computer (127.0.0.1). For hosting it later, see "Hosting
later" in `docs/sprint6-online.md`.

## What you need

Docker Desktop for Mac (free for personal use), opened once so its engine is running. It
needs macOS 14 or newer. On macOS 13 (the dev Mac) use Colima instead, also free:

```
brew install colima docker docker-compose
# so `docker compose` finds its plugin (if ~/.docker/config.json exists, add the key to it instead)
mkdir -p ~/.docker && echo '{"cliPluginsExtraDirs": ["/opt/homebrew/lib/docker/cli-plugins"]}' > ~/.docker/config.json
colima start --vm-type vz --cpu 2 --memory 3 --disk 20   # once per boot; `colima stop` ends it
```

Then the `docker compose` commands below work the same way.

## Start and stop

Run these in this folder (`tools/nakama`):

```
docker compose up -d        # start; the first start downloads the images (about 300 MB)
docker compose ps           # both services should say "healthy" after about 20 s
docker compose logs -f nakama   # the server log (Lua errors show up here)
docker compose restart nakama   # after changing a .lua file or local.yml
docker compose down         # stop; accounts, friends and progress are kept
docker compose down -v      # stop and delete every account
```

The game connects to `127.0.0.1:7350` with the server key `defaultkey`
(`tuning/online.tres`, Server group).

## Developer console

http://127.0.0.1:7351, log in as `admin` / `ghuri-local-admin`. It lists accounts,
friends, notifications, running matches and storage, and can delete them. Each player's
progress is the storage object `profile` / `progress` under their account (XP, stats, recent
matches, badges, kite and spool, and the ids of the matches already counted).

## Files

| File | What it does |
|---|---|
| `docker-compose.yml` | Postgres 16 and Nakama 3.42.0. Runs the database migration, then the server |
| `local.yml` | Server settings: session lengths (2 h token, 14 day "stay logged in"), keys, console login |
| `modules/ghuri.lua` | RPCs: `invite_friend` (makes a match for two friends and sends the invite) and `decline_invite` |
| `modules/ghuri_match.lua` | The match handler and referee. It lets in only the two invited players and sends START with the wind seed when both are in. It runs the phases on the server clock (prep, then the launch when both gear checks are done, the countdown when both kites are up, the fight, the end). It counts the cuts, relays the kite messages between the players, answers pings, expires unanswered invites, and ends the match with no result if a player leaves. When a match whose fight began ends, it records both players' match on their accounts and sends each their RESULT (XP, new progress); time up comes from each player's "air" events |
| `modules/ghuri_profile.lua` | Player progress on the account (storage `profile` / `progress`, written only by the server). RPCs: `profile_get`, and `profile_merge` (matches played away from the server, capped at what a match can give and counted once per id; once per PC, the progress made before it had an account; the chosen kite and spool if unlocked) |
| `modules/ghuri_tuning.lua` | The numbers the server uses: the match rules (fight length, countdown, launch time limit, cuts to win, respawn delay), the phase lead, the XP rules and badges, and what each kite and spool needs to unlock. Written by `export_tuning.gd`; don't edit it by hand |
| `export_tuning.gd` | Writes `ghuri_tuning.lua` from `tuning/match.tres`, `online.tres`, `progression.tres`, `kites.tres`, `spools.tres` and the badges in `src/core/player_record.gd` |

The op codes in `ghuri_match.lua` must match `src/online/net_protocol.gd`, and the
notification codes (101 invite, 102 invite gone) too. The XP and badge rules in
`ghuri_profile.lua` must match `PlayerRecord` (`src/core/player_record.gd`). The headless
tests run the match against `tests/loopback_referee.gd` and the progress against
`tests/loopback_profiles.gd`, GDScript copies of the Lua rules: change them together.

After changing any of those tuning files, from the project folder:

```
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script tools/nakama/export_tuning.gd
docker compose -f tools/nakama/docker-compose.yml restart nakama
```

## Two players on one Mac

Test accounts log in with a device id instead of an email, and nothing is saved on the PC
(no stored session, no profile writes). The first login makes the account.

```
# Window 1 and window 2 (two terminals, from the project folder):
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/ui/online/online_menu.tscn -- --online-login=test1
/Applications/Godot.app/Contents/MacOS/Godot --path . res://src/ui/online/online_menu.tscn -- --online-login=test2
```

Then:

1. In test1, type `test2` under the friends list and press Add Friend. test2 sees a request.
2. In test2, press Accept. Both lists now show the other as a friend, online.
3. In test1, pick Rooftop or Field and press Join Friend. test1 waits; test2 gets an invite.
4. In test2, press Join (both see "... is here!" and the match loads) or No (test1 is told).
5. Each window ticks its gear check (Space) and presses Start; the first one waits for the
   other. The launch, the countdown and the fight then start on both at once.

6. At the end each result screen shows the XP the server recorded, with "XP saved to your
   online account (TEST1)" under it. The console's Storage page shows each account's
   `profile` / `progress`.

Add `--autopilot` to both commands to have the AI fly both kites (there is no gear check
to tick). Their matches still count on the test accounts.

Without clicking, `tests/server_check.tscn` runs the same flow as two headless processes
(friend request, a declined invite, a joined one, a whole match flown by the AI, RESULT and
the account's progress; options for a dropped link, the server stopping and profile_merge).
The commands are at the top of `tests/server_check.gd`.

The full test, with a disconnect mid-match and the merge on reconnect, is the checklist in
`docs/sprint6-online.md` ("Testing"). For that, window 1 logs in with a real account, because
test accounts never save.

## Progress without the server

1. Log in once (a real account with "Stay logged in"), then stop the server
   (`docker compose stop nakama`).
2. Play a single-player match: the result screen says "XP saved on this PC: it syncs to your
   account when you're online", and the match waits in `user://offline_queue.cfg`.
3. Start the server again (`docker compose start nakama`) and go back to the main menu (or
   finish another match): the game logs back in and merges the queue. The console shows the
   XP on the account, and the next result screen says "XP saved to your online account".

The first account that logs in on a PC also takes the progress made there before (once).
Test accounts never do, and never save anything on the PC.

To look at an online match without the server, see `tests/online_view.tscn` (Running in
`CLAUDE.md`).

A real account (email and password, from New Account) works the same way, and "Stay logged
in" keeps it across game starts.
