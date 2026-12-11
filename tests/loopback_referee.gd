extends Node
## A stand-in for the Nakama match handler (tools/nakama/modules/ghuri_match.lua) in the
## headless tests: two LoopbackNet ends, a server clock that runs on game time, a one-way
## delay with jitter (in order on each link, as over TCP), and the same referee rules:
## prep, then the launch when both are ready, the countdown and the fight when both kites
## are up (or the launch runs out), scores from cuts, the result at time-up or on
## cuts_to_win, and no result when a player leaves. Like the Lua module it records both
## players' match on their accounts when a match whose fight began ends (profiles, a copy of
## ghuri_profile.lua; time up from the "air" events) and sends each player still in their
## RESULT. Keep it in step with the Lua modules.

const LOOPBACK_PROFILES := preload("res://tests/loopback_profiles.gd")

var match_settings: MatchSettings = preload("res://tuning/match.tres")
var online_settings: OnlineSettings = preload("res://tuning/online.tres")
## The accounts' progress (the server's storage); tests may share one between matches.
var profiles: RefCounted = LOOPBACK_PROFILES.new()
## RESULT is never sent: the server records the match, but the answers are lost.
var lose_results := false
## One-way delay, s, and its random spread.
var latency := 0.04
var jitter := 0.015
## Wi-Fi stalls (the dev view's --stall-every and --stall-ms): every so often (at random,
## around stall_every s) one PC's link holds everything for stall_length s, then delivers it
## all at once, in order. 0 = never.
var stall_every := 0.0
var stall_length := 0.0
## How long the server takes to notice a link that dropped without a word (Nakama pings each
## socket every 15 s and gives up after 25 s of silence: socket.pong_wait_ms).
var server_notice_after := 25.0
var ends: Array = []

var phase := "lobby"
var phase_at := 0.0
var playing_at := 0.0
var result := ""
var _ready_set: Dictionary = {}
var _up_set: Dictionary = {}
var _score: Dictionary = {}
var _cut_lives: Dictionary = {}
var match_id := ""
## The server clock at START, s: the players' shared clock counts from here.
var _started_at := 0.0
## User id -> {"total" (s up in the fight), "since" (when the kite went up, or -1), "last"}.
var _air: Dictionary = {}
## User id -> cuts of their line too soon on a glass spool.
var _early: Dictionary = {}
## Users who left.
var _gone: Dictionary = {}
## The server clock, s (looks like Unix time).
var _time := 1.8e9
var _queue: Array[Dictionary] = []
## Link (from -> to) -> the last delivery time on it (keeps each link in order).
var _last_at: Dictionary = {}
## User id -> the server time their link's stall ends / the next one starts.
var _stall_until: Dictionary = {}
var _next_stall: Dictionary = {}
## User id -> the server time the server notices their dropped link (see drop()).
var _dead: Dictionary = {}
var _next_pong := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_physics_priority = -100  # before the matches
	_rng.seed = 7


func server_time() -> float:
	return _time


## Both players are in: START (with the seed, the place and both players), then the gear
## check.
func begin(host: Node, guest: Node, location: String, seed: int) -> void:
	ends = [host, guest]
	_score = {host.user_id: 0, guest.user_id: 0}
	match_id = "loopback-%d" % _rng.randi()
	_started_at = _time
	for e: Node in ends:
		_air[e.user_id] = {"total": 0.0, "since": -1.0, "last": 0.0}
		_early[e.user_id] = 0
	var start := {"seed": seed, "location": location, "server_time": _time * 1000.0,
		"host": {"id": host.user_id, "name": host.username, "level": 1, "kite": "", "spool": host.spool_id},
		"guest": {"id": guest.user_id, "name": guest.username, "level": 1, "kite": "", "spool": guest.spool_id}}
	for i in 2:
		var e: Node = ends[i]
		var other: Node = ends[1 - i]
		e.referee = self
		e.current_match = {"id": match_id, "role": "host" if i == 0 else "guest",
			"friend": {"id": other.user_id, "name": other.username}, "location": location, "start": start}
	_set_phase("prep", _time)


func from_client(sender: Node, op: int, data: PackedByteArray) -> void:
	_queue.append({"at": _link_time(sender.user_id, "server"), "to": null, "from": sender, "op": op, "data": data})


func left(sender: Node) -> void:
	_queue.append({"at": _link_time(sender.user_id, "server"), "to": null, "from": sender, "op": -1,
		"data": PackedByteArray()})


## `end`'s link drops without a word (Wi-Fi gone): nothing more goes either way and neither
## PC is told. The server notices after server_notice_after and the player leaves the match.
func drop(end: Node) -> void:
	if not _dead.has(end.user_id):
		_dead[end.user_id] = _time + server_notice_after


func _physics_process(delta: float) -> void:
	_time += delta
	_advance()
	_stalls()
	_pongs()
	for uid: String in _dead:
		if _time >= float(_dead[uid]) and not _gone.has(uid):
			var e: Node = ends[0] if ends[0].user_id == uid else ends[1]
			_at_server({"from": e, "op": -1, "data": PackedByteArray()})
	var due: Array[Dictionary] = []
	for m in _queue:
		if float(m["at"]) <= _time and _time >= float(_stall_until.get(_link_user(m), 0.0)):
			due.append(m)
	if due.is_empty():
		return
	due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	for m in due:
		_queue.erase(m)
		if _dead.has(_link_user(m)):
			continue  # lost with the link
		if m["to"] == null:
			_at_server(m)
		else:
			(m["to"] as Node).receive(int(m["op"]), m["data"], String(m.get("from_id", "")))


## The player whose link a message travels on.
func _link_user(m: Dictionary) -> String:
	return String((m["from"] as Node).user_id) if m["to"] == null else String((m["to"] as Node).user_id)


func _stalls() -> void:
	if stall_every <= 0.0 or stall_length <= 0.0:
		return
	for e: Node in ends:
		var uid := String(e.user_id)
		if not _next_stall.has(uid):
			_next_stall[uid] = _time + stall_every * _rng.randf_range(0.5, 1.5)
		elif _time >= float(_next_stall[uid]):
			_stall_until[uid] = _time + stall_length
			_next_stall[uid] = _time + stall_length + stall_every * _rng.randf_range(0.5, 1.5)


## The server answers each PC's pings (the game pings every 1 / ping_rate s): here a PONG to
## each, so a PC can tell its own link from a quiet friend.
func _pongs() -> void:
	if ends.is_empty() or _time < _next_pong:
		return
	_next_pong = _time + 1.0 / maxf(online_settings.ping_rate, 0.1)
	for e: Node in ends:
		_send(e, NetProtocol.PONG, {"s": _time * 1000.0})


func _at_server(m: Dictionary) -> void:
	var sender: Node = m["from"]
	var uid := String(sender.user_id)
	var other: Node = ends[1] if sender == ends[0] else ends[0]
	var op := int(m["op"])
	if op == -1:
		# A player left.
		_gone[uid] = true
		if phase != "finished":
			_send(other, NetProtocol.LEFT, {"user_id": uid})
			_finish("none", "left")
		return
	if op == NetProtocol.STATE or op == NetProtocol.LINE or op == NetProtocol.EVENT:
		_relay(other, op, m["data"], uid)
	if op == NetProtocol.EVENT:
		var v: Variant = JSON.parse_string((m["data"] as PackedByteArray).get_string_from_utf8())
		if typeof(v) == TYPE_DICTIONARY:
			_on_event(uid, v)


func _on_event(uid: String, e: Dictionary) -> void:
	var kind := String(e.get("kind", ""))
	if kind == "ready" and phase == "prep":
		_ready_set[uid] = true
		if _ready_set.size() == 2:
			_set_phase("launch", _time + online_settings.phase_lead)
	elif kind == "up" and phase == "launch":
		_up_set[uid] = true
		if _up_set.size() == 2:
			_countdown(maxf(_time, phase_at) + online_settings.phase_lead)
	elif kind == "air" and phase in ["launch", "countdown", "playing"]:
		_air_event(uid, bool(e.get("up", false)), float(e.get("t", 0.0)))
	elif kind == "cut" and phase == "playing":
		var life := int(e.get("life", -1))
		if _cut_lives.get(uid, -2) == life:
			return
		_cut_lives[uid] = life
		if bool(e.get("early", false)):
			_early[uid] = int(_early[uid]) + 1
		var attacker := String(ends[1].user_id) if uid == ends[0].user_id else String(ends[0].user_id)
		_score[attacker] = int(_score[attacker]) + 1
		_broadcast(NetProtocol.SCORE, {"host": _score[ends[0].user_id], "guest": _score[ends[1].user_id],
			"victim": uid, "attacker": attacker})
		if match_settings.cuts_to_win > 0 and int(_score[attacker]) >= match_settings.cuts_to_win:
			_finish("host" if attacker == ends[0].user_id else "guest", "cuts")


func _advance() -> void:
	if phase == "launch" and _time >= phase_at + match_settings.launch_time_limit:
		_countdown(_time + online_settings.phase_lead)
	elif phase == "countdown" and _time >= playing_at:
		phase = "playing"
		phase_at = playing_at
	elif phase == "playing" and _time >= phase_at + match_settings.duration:
		var h := int(_score[ends[0].user_id])
		var g := int(_score[ends[1].user_id])
		_finish("host" if h > g else ("guest" if g > h else "draw"), "time")


func _countdown(at: float) -> void:
	_set_phase("countdown", at)
	playing_at = at + match_settings.countdown
	_broadcast(NetProtocol.PHASE, {"phase": "playing", "at": playing_at * 1000.0, "duration": match_settings.duration})


func _finish(r: String, reason: String) -> void:
	if phase == "finished":
		return
	result = r
	for uid: String in _air:
		var a: Dictionary = _air[uid]
		if float(a["since"]) >= 0.0:
			_count_air(uid, float(a["since"]), _time)
			a["since"] = -1.0
	_set_phase("finished", _time, {"result": r, "reason": reason,
		"host_cuts": _score[ends[0].user_id], "guest_cuts": _score[ends[1].user_id]})
	_record_results(r)


## Adds the part of [from, to] (server s) inside the fight to a player's time up.
func _count_air(uid: String, from: float, to: float) -> void:
	if playing_at <= 0.0:
		return
	var lo := maxf(from, playing_at)
	var hi := minf(to, playing_at + match_settings.duration)
	if hi > lo:
		_air[uid]["total"] = float(_air[uid]["total"]) + (hi - lo)


## A player's kite went up or came down at `t` (s on the shared clock).
func _air_event(uid: String, up: bool, t: float) -> void:
	var a: Dictionary = _air[uid]
	var at := maxf(minf(_started_at + t, _time + 1.0), float(a["last"]))
	a["last"] = at
	if up and float(a["since"]) < 0.0:
		a["since"] = at
	elif not up and float(a["since"]) >= 0.0:
		_count_air(uid, float(a["since"]), at)
		a["since"] = -1.0


func _entry(uid: String, r: String) -> Dictionary:
	var outcome := "none"
	if r == "draw":
		outcome = "draw"
	elif r == "host" or r == "guest":
		outcome = "win" if uid == String((ends[0] if r == "host" else ends[1]).user_id) else "loss"
	var other := String(ends[1].user_id) if uid == ends[0].user_id else String(ends[0].user_id)
	var against := int(_score[other])
	var spool := ""
	for e: Node in ends:
		if e.user_id == uid:
			spool = String(e.spool_id)
	return {"outcome": outcome, "cuts": int(_score[uid]), "against": against,
		"survival": minf(float(_air[uid]["total"]), match_settings.duration),
		"early_snaps": mini(int(_early[uid]), against), "spool": spool}


## Both players' match on their accounts, and RESULT to each one still in.
func _record_results(r: String) -> void:
	if playing_at <= 0.0 or _time < playing_at:
		return
	for e: Node in ends:
		var uid := String(e.user_id)
		var entry := _entry(uid, r)
		var saved: Dictionary = profiles.record(uid, match_id, entry)
		if saved["report"] == null or _gone.has(uid) or lose_results:
			continue
		var report: Dictionary = saved["report"]
		_send(e, NetProtocol.RESULT, {"match_id": match_id, "outcome": entry["outcome"], "cuts": entry["cuts"],
			"against": entry["against"], "survival": entry["survival"], "early_snaps": entry["early_snaps"],
			"xp": report["xp"], "old_xp": report["old_xp"], "new_xp": report["new_xp"], "badges": report["badges"],
			"profile": profiles.public(saved["progress"])})


func _set_phase(p: String, at: float, extra := {}) -> void:
	phase = p
	phase_at = at
	var msg := {"phase": p, "at": at * 1000.0}
	msg.merge(extra)
	_broadcast(NetProtocol.PHASE, msg)


func _broadcast(op: int, d: Dictionary) -> void:
	for e: Node in ends:
		_send(e, op, d)


func _send(to: Node, op: int, d: Dictionary) -> void:
	_relay(to, op, JSON.stringify(d).to_utf8_buffer(), "")


func _relay(to: Node, op: int, data: PackedByteArray, from_id: String) -> void:
	_queue.append({"at": _link_time("server", to.user_id), "to": to, "op": op, "data": data, "from_id": from_id})


## When a message sent now on this link arrives: the delay plus jitter, never before the last
## message on the same link.
func _link_time(from: String, to: String) -> float:
	var key := from + ">" + to
	var at := maxf(_time + latency + _rng.randf_range(-jitter, jitter), float(_last_at.get(key, 0.0)))
	_last_at[key] = at
	return at
