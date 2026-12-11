class_name ProgressSync
extends RefCounted
## Brings Player 1's progress and their online account together (Sprint 6 D): after logging
## in, after a match played away from the server, and when the kite or spool changes. Online
## runs it; the tests run it against a stand-in server.
##
## It links the account to this PC (the first account ever also takes the progress made here
## before, once), sends the queued matches and a changed kite or spool with profile_merge
## (tools/nakama/modules/ghuri_profile.lua), drops what the server took and makes the
## account's progress Player 1's (Profile.take_account). Every queued match has an id, so one
## sent twice (when an answer is lost on the way back) counts once.

## Calls an RPC on the server: (name: String, payload: Dictionary) -> Dictionary, awaited. The
## answer's JSON, or {"error": "..."} when the call failed.
var call_server: Callable


## Syncs Player 1 with `account`. `carry`: this PC's earlier progress may go to the account
## (normal runs only). Returns true when the account answered.
func sync(account: String, carry: bool) -> bool:
	Profile.link_account(account, carry)
	var sent := Profile.queued_for(account)
	var entries: Array[Dictionary] = []
	var ids: Array[String] = []
	for e in sent:
		var copy := e.duplicate()
		copy.erase("account")
		entries.append(copy)
		ids.append(String(e.get("id", "")))
	var payload := {"entries": entries}
	var me := Profile.player(0)
	var gear := Profile.gear_dirty
	if gear:
		payload["kite"] = me.kite_id
		payload["spool"] = me.spool_id
	var answer: Dictionary = await call_server.call("profile_merge", payload)
	var progress: Variant = answer.get("profile")
	if answer.has("error") or not progress is Dictionary:
		return false
	if Profile.account_id != account:
		return false  # another account logged in meanwhile
	Profile.drop_queued(ids)
	if gear and me.kite_id == payload["kite"] and me.spool_id == payload["spool"]:
		Profile.gear_dirty = false
	Profile.take_account(progress)
	return true
