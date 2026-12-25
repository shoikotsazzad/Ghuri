class_name RivalryLeaderboard
extends RefCounted
## The hook for an online rivalry board. Not in use yet: the rivalry board is kept on this PC
## (RivalryBoard, in the profile), and the Nakama server only runs locally for testing.
## Profile.record_rivalry() calls submit() after every match it records, and a board screen
## can call fetch(); both do nothing while `enabled` is false.
##
## When the game is hosted, the plan is:
## - four Nakama leaderboards made by a server module at start-up: "rivalry_cuts" and
##   "rivalry_wins" (operator "incr"), "rivalry_flight" (operator "best", descending) and
##   "rivalry_recovery" (operator "best", ascending), each with the reset schedule
##   "0 0 * * 1" (Monday 00:00), so Nakama keeps the week start for us;
## - an RPC, "rivalry_submit", that the client calls with the match id. The server writes the
##   records from the numbers it already holds for that match (as profile_merge caps a match's
##   XP), so a client can't post any number it likes. The player's area goes in the record's
##   metadata;
## - area totals come from the records grouped by that metadata; the AI neighbourhoods stay
##   for areas with no players.

## Turn on once the server has the leaderboards above.
static var enabled := false


## Sends a player's week to the online board. False: not sent (always, for now).
static func submit(board: RivalryBoard, slot: int) -> bool:
	if not enabled or board == null or slot != 0:
		return false
	return false


## This week's online rows for one category ({} each: area, value), best first. Empty for now.
static func fetch(_week_start: String, _category: String) -> Array[Dictionary]:
	return []
