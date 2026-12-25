extends RefCounted
## A stand-in for the server's progress module (tools/nakama/modules/ghuri_profile.lua) in the
## headless tests: each account's progress in memory, recorded with the same rules (XP,
## badges, the caps, each id once) and the same RPCs (profile_get, profile_merge). Calls and
## answers go through JSON like the real ones, and an empty list comes back as {} as it does
## from the server. Keep it in step with the Lua module.

const OUTCOMES := {"win": 0, "draw": 1, "loss": 2, "none": 3}
const MERGED_KEEP := 200
const KITES: KiteCatalog = preload("res://tuning/kites.tres")
const SPOOLS: SpoolCatalog = preload("res://tuning/spools.tres")
const PROG: ProgressionSettings = preload("res://tuning/progression.tres")
const SAFETY: SafetySettings = preload("res://tuning/safety.tres")
const BADGE_IDS := ["first_win", "first_cut", "hat_trick", "survivor", "regular", "collector"]

var match_settings: MatchSettings = preload("res://tuning/match.tres")
## User id -> progress: {xp, matches, wins, losses, draws, cuts, best_survival, total_survival,
## kite, spool, history, badges, merged}.
var store: Dictionary = {}
## The server can't be reached: every call fails.
var down := false
## Calls reach the server, but their answers are lost on the way back.
var lose_answers := false
## RPC calls made.
var calls := 0


## A ProgressSync.call_server for this user.
func caller(user_id: String) -> Callable:
	return func(rpc_name: String, payload: Dictionary) -> Dictionary:
		return call_rpc(user_id, rpc_name, payload)


func call_rpc(user_id: String, rpc_name: String, payload: Dictionary) -> Dictionary:
	calls += 1
	if down:
		return {"error": "Can't reach the server. Check that it is running, or play offline."}
	var args: Variant = JSON.parse_string(JSON.stringify(payload))
	var answer := {}
	match rpc_name:
		"profile_get":
			answer = {"profile": public(read(user_id))}
		"profile_merge":
			answer = merge(user_id, args if args is Dictionary else {})
		_:
			return {"error": "no RPC called %s" % rpc_name}
	if lose_answers:
		return {"error": "Lost the connection to the server."}
	return JSON.parse_string(JSON.stringify(answer))


func new_progress() -> Dictionary:
	return {"xp": 0, "matches": 0, "wins": 0, "losses": 0, "draws": 0, "cuts": 0,
		"best_survival": 0.0, "total_survival": 0.0, "kite": KITES.kites[0].id, "spool": SPOOLS.spools[0].id,
		"history": [], "badges": [], "missions": [], "merged": []}


func read(user_id: String) -> Dictionary:
	var p: Dictionary = (store.get(user_id, {}) as Dictionary).duplicate(true)
	var fresh := new_progress()
	for k: String in fresh:
		if not p.has(k):
			p[k] = fresh[k]
	return p


func _write(user_id: String, p: Dictionary) -> void:
	store[user_id] = p.duplicate(true)


## What the game gets: no ids of recorded matches, and an empty list as {} (as from Nakama).
func public(p: Dictionary) -> Dictionary:
	var out := p.duplicate(true)
	out.erase("merged")
	for k: String in out:
		if out[k] is Array and (out[k] as Array).is_empty():
			out[k] = {}
	return out


static func _num(x: Variant) -> float:
	return float(x) if x is float or x is int else 0.0


func _max_cuts() -> int:
	if match_settings.cuts_to_win > 0:
		return match_settings.cuts_to_win
	return floori(match_settings.duration / maxf(match_settings.respawn_delay, 1.0)) + 1


func _spool_snap_xp(id: String) -> int:
	for s in SPOOLS.spools:
		if s.id == id:
			return s.early_snap_xp
	return 0


func _xp_for(outcome: String, cuts: int, survival: float, early_snaps: int, spool_id: String) -> Dictionary:
	var from_result := 0
	match outcome:
		"win":
			from_result = PROG.xp_win
		"draw":
			from_result = PROG.xp_draw
		"loss":
			from_result = PROG.xp_loss
	var from_cuts := cuts * PROG.xp_per_cut
	var from_survival := floori(survival * PROG.xp_per_survival_second + 0.5)
	var penalty := early_snaps * _spool_snap_xp(spool_id)
	var total := maxi(from_result + from_cuts + from_survival - penalty, 0)
	return {"result": from_result, "cuts": from_cuts, "survival": from_survival,
		"snaps": -penalty if penalty > 0 else 0, "total": total}


func _award(p: Dictionary, hat_trick: bool, survivor: bool) -> Array:
	var all_kites := true
	for k in KITES.regular():
		all_kites = all_kites and int(p["xp"]) >= k.xp_required
	var checks := {"first_win": int(p["wins"]) >= 1, "first_cut": int(p["cuts"]) >= 1, "hat_trick": hat_trick,
		"survivor": survivor, "regular": int(p["matches"]) >= PROG.regular_matches, "collector": all_kites}
	var earned := []
	for id: String in BADGE_IDS:
		if checks[id] and not (p["badges"] as Array).has(id):
			(p["badges"] as Array).append(id)
			earned.append(id)
	return earned


func _add_match(p: Dictionary, e: Dictionary) -> Dictionary:
	var x := _xp_for(e["outcome"], e["cuts"], e["survival"], e["early_snaps"], e["spool"])
	var old_xp := int(p["xp"])
	p["xp"] = old_xp + int(x["total"])
	p["matches"] = int(p["matches"]) + 1
	match String(e["outcome"]):
		"win":
			p["wins"] = int(p["wins"]) + 1
		"loss":
			p["losses"] = int(p["losses"]) + 1
		"draw":
			p["draws"] = int(p["draws"]) + 1
	p["cuts"] = int(p["cuts"]) + int(e["cuts"])
	p["best_survival"] = maxf(float(p["best_survival"]), float(e["survival"]))
	p["total_survival"] = float(p["total_survival"]) + float(e["survival"])
	var history: Array = p["history"]
	history.append({"outcome": OUTCOMES[e["outcome"]], "cuts": e["cuts"], "against": e["against"],
		"survival": e["survival"], "xp": x["total"]})
	while history.size() > PlayerRecord.HISTORY_SIZE:
		history.pop_front()
	var earned := _award(p, int(e["cuts"]) >= PROG.hat_trick_cuts, float(e["survival"]) >= PROG.survivor_seconds)
	return {"xp": x, "old_xp": old_xp, "new_xp": p["xp"], "badges": earned}


func _remember(p: Dictionary, id: String) -> void:
	var merged: Array = p["merged"]
	merged.append(id)
	while merged.size() > MERGED_KEEP:
		merged.pop_front()


## A match the game sent, checked and capped; {} when it can't be right.
func _checked(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not OUTCOMES.has(raw.get("outcome", "")):
		return {}
	var top := _max_cuts()
	var e := {"outcome": String(raw["outcome"]),
		"cuts": floori(clampf(_num(raw.get("cuts")), 0, top)),
		"against": floori(clampf(_num(raw.get("against")), 0, top)),
		"survival": clampf(_num(raw.get("survival")), 0.0, match_settings.duration),
		"spool": String(raw.get("spool", ""))}
	e["early_snaps"] = floori(clampf(_num(raw.get("early_snaps")), 0, e["against"]))
	var c: int = e["cuts"]
	var a: int = e["against"]
	if (e["outcome"] == "win" and c <= a) or (e["outcome"] == "loss" and c >= a) or (e["outcome"] == "draw" and c != a):
		return {}
	return e


func _add_carry(p: Dictionary, raw: Dictionary) -> int:
	var n := floori(clampf(_num(raw.get("matches")), 0, 100000))
	var top := _max_cuts()
	var most_xp := PROG.xp_win + top * PROG.xp_per_cut + floori(match_settings.duration * PROG.xp_per_survival_second + 0.5)
	var wins := floori(clampf(_num(raw.get("wins")), 0, n))
	var losses := floori(clampf(_num(raw.get("losses")), 0, n - wins))
	var draws := floori(clampf(_num(raw.get("draws")), 0, n - wins - losses))
	var cuts := floori(clampf(_num(raw.get("cuts")), 0, n * top))
	var total_survival := clampf(_num(raw.get("total_survival")), 0.0, n * match_settings.duration)
	var best := clampf(_num(raw.get("best_survival")), 0.0, minf(match_settings.duration, total_survival))
	var claimed_missions: Array[String] = []
	var raw_missions: Array = raw["missions"] if raw.get("missions") is Array else []
	for m in SAFETY.missions:
		if raw_missions.has(m.id) and not (p["missions"] as Array).has(m.id):
			claimed_missions.append(m.id)
	var xp := floori(clampf(_num(raw.get("xp")), 0, n * most_xp + claimed_missions.size() * SAFETY.xp_reward))
	for m in claimed_missions:
		(p["missions"] as Array).append(m)
	p["xp"] = int(p["xp"]) + xp
	p["matches"] = int(p["matches"]) + n
	p["wins"] = int(p["wins"]) + wins
	p["losses"] = int(p["losses"]) + losses
	p["draws"] = int(p["draws"]) + draws
	p["cuts"] = int(p["cuts"]) + cuts
	p["total_survival"] = float(p["total_survival"]) + total_survival
	p["best_survival"] = maxf(float(p["best_survival"]), best)
	var claimed: Array = raw["badges"] if raw.get("badges") is Array else []
	_award(p, claimed.has("hat_trick") and cuts >= PROG.hat_trick_cuts, claimed.has("survivor") and best >= PROG.survivor_seconds)
	return xp


## An online match on an account, once per id: {"report" (null when it was there), "progress"}.
func record(user_id: String, id: String, e: Dictionary) -> Dictionary:
	var p := read(user_id)
	if (p["merged"] as Array).has(id):
		return {"report": null, "progress": p}
	var report := _add_match(p, e)
	_remember(p, id)
	_write(user_id, p)
	return {"report": report, "progress": p}


func merge(user_id: String, args: Dictionary) -> Dictionary:
	var entries: Array = args["entries"] if args.get("entries") is Array else []
	var p := read(user_id)
	var results := []
	for raw: Variant in entries:
		var id := String(raw.get("id", "")) if raw is Dictionary else ""
		var r := {"id": id, "xp": 0}
		if id == "":
			r["status"] = "refused"
		elif (p["merged"] as Array).has(id):
			r["status"] = "repeat"
		elif String(raw.get("kind", "")) == "carry":
			r["status"] = "carried"
			r["xp"] = _add_carry(p, raw)
			_remember(p, id)
		elif String(raw.get("kind", "")) == "mission":
			var mission := String(raw.get("mission", ""))
			if SAFETY.find(mission) == null:
				r["status"] = "refused"
			elif (p["missions"] as Array).has(mission):
				r["status"] = "repeat"
			else:
				(p["missions"] as Array).append(mission)
				p["xp"] = int(p["xp"]) + SAFETY.xp_reward
				r["status"] = "added"
				r["xp"] = SAFETY.xp_reward
			_remember(p, id)
		else:
			var e := _checked(raw)
			if e.is_empty():
				r["status"] = "refused"
			else:
				r["status"] = "added"
				r["xp"] = _add_match(p, e)["xp"]["total"]
			_remember(p, id)
		results.append(r)
	if args.get("kite") is String:
		for k in KITES.kites:
			if k.id == args["kite"] and int(p["xp"]) >= k.xp_required:
				p["kite"] = k.id
	if args.get("spool") is String:
		for s in SPOOLS.spools:
			if s.id == args["spool"] and int(p["xp"]) >= s.xp_required:
				p["spool"] = s.id
	_write(user_id, p)
	return {"profile": public(p), "results": results}
