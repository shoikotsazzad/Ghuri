extends Node
## A stand-in for the Nakama match handler (tools/nakama/modules/ghuri_match.lua) in the
## headless tests: two LoopbackNet ends, a server clock that runs on game time, a one-way
## delay with jitter (in order on each link, as over TCP), and the same referee rules:
## prep, then the launch when both are ready, the countdown and the fight when both kites
## are up (or the launch runs out), scores from cuts, the result at time-up or on
## cuts_to_win, and no result when a player leaves. Keep it in step with the Lua module.

var match_settings: MatchSettings = preload("res://tuning/match.tres")
var online_settings: OnlineSettings = preload("res://tuning/online.tres")
## One-way delay, s, and its random spread.
var latency := 0.04
var jitter := 0.015
var ends: Array = []

var phase := "lobby"
var phase_at := 0.0
var playing_at := 0.0
var result := ""
var _ready_set: Dictionary = {}
var _up_set: Dictionary = {}
var _score: Dictionary = {}
var _cut_lives: Dictionary = {}
## The server clock, s (looks like Unix time).
var _time := 1.8e9
var _queue: Array[Dictionary] = []
## Link (from -> to) -> the last delivery time on it (keeps each link in order).
var _last_at: Dictionary = {}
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
	var start := {"seed": seed, "location": location, "server_time": _time * 1000.0,
		"host": {"id": host.user_id, "name": host.user_name, "level": 1, "kite": "", "spool": ""},
		"guest": {"id": guest.user_id, "name": guest.user_name, "level": 1, "kite": "", "spool": ""}}
	for i in 2:
		var e: Node = ends[i]
		var other: Node = ends[1 - i]
		e.referee = self
		e.current_match = {"id": "loopback", "role": "host" if i == 0 else "guest",
			"friend": {"id": other.user_id, "name": other.user_name}, "location": location, "start": start}
	_set_phase("prep", _time)


func from_client(sender: Node, op: int, data: PackedByteArray) -> void:
	_queue.append({"at": _link_time(sender.user_id, "server"), "to": null, "from": sender, "op": op, "data": data})


func left(sender: Node) -> void:
	_queue.append({"at": _link_time(sender.user_id, "server"), "to": null, "from": sender, "op": -1,
		"data": PackedByteArray()})


func _physics_process(delta: float) -> void:
	_time += delta
	_advance()
	var due: Array[Dictionary] = []
	for m in _queue:
		if float(m["at"]) <= _time:
			due.append(m)
	if due.is_empty():
		return
	due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	for m in due:
		_queue.erase(m)
		if m["to"] == null:
			_at_server(m)
		else:
			(m["to"] as Node).receive(int(m["op"]), m["data"], String(m.get("from_id", "")))


func _at_server(m: Dictionary) -> void:
	var sender: Node = m["from"]
	var uid := String(sender.user_id)
	var other: Node = ends[1] if sender == ends[0] else ends[0]
	var op := int(m["op"])
	if op == -1:
		# A player left.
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
	elif kind == "cut" and phase == "playing":
		var life := int(e.get("life", -1))
		if _cut_lives.get(uid, -2) == life:
			return
		_cut_lives[uid] = life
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
	_set_phase("finished", _time, {"result": r, "reason": reason,
		"host_cuts": _score[ends[0].user_id], "guest_cuts": _score[ends[1].user_id]})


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
