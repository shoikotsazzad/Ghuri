# Decisions and assumptions

Choices made without asking, with the reason for each. Newest at the bottom.

## Owner decisions (22 December 2026)

- **Festival kites:** the five festival kites fly on the provisional handling table in
  `docs/story-festivals-audio.md` (`tuning/kite_<id>.tres`, `provisional = true`, "Handling on
  trial" in the shop). Later work builds on these values.
- **Online test:** the owner asked me to install Docker and run the Sprint 6 server test.
- **Pushing:** I commit locally; the owner pushes to GitHub.

## Sprints 8 and 9

1. **Docker on this Mac.** Docker Desktop now needs macOS 14 or newer, and this Mac runs macOS
   13.5 (Homebrew: "Required: macOS >= 14"). So the Docker engine runs in Colima instead: free
   and open source (MIT), from Homebrew, a small Linux VM with the same `docker` and
   `docker compose` commands. It needs no admin password, no account and no licence. The
   server files in `tools/nakama/` are unchanged.
2. **Reference folder names.** The brief's `reference/ui`, `reference/environment` are
   `reference/UI and HUD` and `reference/Sky and Ground` + `reference/Locations` on disk (see
   the audit).
3. **Winter Heavyweight and wind.** On the provisional table it needs 1 m/s more wind and is
   36% heavier. In the normal field wind it barely leaves the ground (2.5 m in 20 s). It is
   only unlocked during the winter festival, and the festival season's wind is stronger, so
   its test runs in its own season.
4. **The server test without clicks.** The Sprint 6 test ran against the real server, driven by
   `tests/server_check.tscn` (two headless processes calling the `Online` autoload as the
   online screen does) rather than by clicking two windows. Results: `docs/sprint6-online.md`,
   "Run on the real server": everything passed. I did not log in with a real email account or
   run the offline-queue merge on this Mac, because the first real account takes the
   progress saved here; the owner does those on purpose, with the by-hand checklist.
