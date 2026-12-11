# Local Nakama server (online play)

This folder runs a Nakama game server and its Postgres database on this computer, in
Docker, so two copies of the game can log in, add each other as friends and fly against
each other. It is for testing only: the keys and passwords are the development defaults,
and the ports answer only on this computer (127.0.0.1). For hosting it later, see "Hosting
later" in `docs/sprint6-online.md`.

## What you need

Docker Desktop for Mac (free for personal use), opened once so its engine is running.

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
friends, notifications, running matches and storage, and can delete them.

## Files

| File | What it does |
|---|---|
| `docker-compose.yml` | Postgres 16 and Nakama 3.42.0. Runs the database migration, then the server |
| `local.yml` | Server settings: session lengths (2 h token, 14 day "stay logged in"), keys, console login |
| `modules/ghuri.lua` | RPCs: `invite_friend` (makes a match for two friends and sends the invite) and `decline_invite` |
| `modules/ghuri_match.lua` | The match handler: lets in only the two invited players, sends START with the wind seed when both are in, relays the kite messages between them, answers pings, expires unanswered invites |

The op codes in `ghuri_match.lua` must match `src/online/net_protocol.gd`, and the
notification codes (101 invite, 102 invite gone) too.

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

A real account (email and password, from New Account) works the same way, and "Stay logged
in" keeps it across game starts.
