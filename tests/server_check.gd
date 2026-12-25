extends Node
## The online test against the real local Nakama server (tools/nakama), run as two game
## processes, one per test account. It drives the Online autoload the way the online screen
## does (no clicks): the friend request and its acceptance, an invite the guest declines,
## an invite the guest joins, then a whole online match flown by the AI on both sides
## (--autopilot), the server's RESULT and the account's progress read back.
## Each step prints "[server <role>] ..."; the last line is "SERVER CHECK: PASS" or "FAIL".
##
##   Godot --headless --path . res://tests/server_check.tscn -- --online-login=check_a --role=host --friend=check_b --location=field --autopilot
##   Godot --headless --path . res://tests/server_check.tscn -- --online-login=check_b --role=guest --friend=check_a --autopilot
## A dropped link: add --drop-at=30 to the guest (its process dies 30 s into the fight) and
## --expect-drop to the host.

var role := "host"
var friend_name := ""
var location := "field"
var failures: Array[String] = []
var _lobby: Array[String] = []


func _ready() -> void:
	role = String(Game.flags.get("role", "host"))
	friend_name = String(Game.flags.get("friend", ""))
	location = String(Game.flags.get("location", "field"))
	# Live through the scene change into the match.
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	await get_tree().process_frame
	await get_tree().process_frame
	Online.lobby_event.connect(func(kind: String, _d: Dictionary) -> void: _lobby.append(kind))
	await _run()
	var ok := failures.is_empty()
	_say("SERVER CHECK: %s%s" % ["PASS" if ok else "FAIL", "" if ok else " (" + "; ".join(failures) + ")"])
	print("SERVER CHECK: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _say(text: String) -> void:
	print("[server %s %.1f] %s" % [role, Time.get_ticks_msec() / 1000.0, text])


func _check(ok: bool, what: String) -> void:
	_say(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		failures.append(what)


## Wait until `cond` is true or `seconds` pass. Returns whether it came true.
func _wait(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() / 1000.0 + seconds
	while not cond.call():
		if Time.get_ticks_msec() / 1000.0 > end:
			return false
		await get_tree().create_timer(0.25).timeout
	return true


func _friend_entry() -> Dictionary:
	for f in Online.friends:
		if String(f["name"]).to_lower() == friend_name.to_lower():
			return f
	return {}


func _run() -> void:
	_check(await _wait(func() -> bool: return Online.is_online(), 20.0),
		"logged in as test account %s (%s)" % [Online.username, Online.last_error if Online.last_error != "" else "ok"])
	if not Online.is_online():
		return
	if Game.flags.has("merge-check"):
		await _merge_check()
	if role == "host":
		await _host()
	else:
		await _guest()
	if failures.is_empty():
		await _play()


func _host() -> void:
	# The friend request (the guest may not have an account yet: retry until it does).
	var err := "?"
	var tries := 0
	while err != "" and tries < 40:
		await Online.refresh_friends()
		var f := _friend_entry()
		if not f.is_empty() and f["state"] in ["sent", "friend"]:
			err = ""
			break
		err = await Online.add_friend(friend_name)
		tries += 1
		if err != "":
			await get_tree().create_timer(1.0).timeout
	_check(err == "", "friend request sent to %s" % friend_name)
	var accepted := await _wait(func() -> bool:
		Online.refresh_friends()
		var f := _friend_entry()
		return not f.is_empty() and f["state"] == "friend" and bool(f["online"]), 40.0)
	_check(accepted, "%s accepted and shows as an online friend" % friend_name)
	if not accepted:
		return
	var id := String(_friend_entry()["id"])
	# First invite: the guest says no.
	_lobby.clear()
	err = await Online.invite_friend(id, location)
	_check(err == "", "invite 1 sent and the server made a match (%s)" % err)
	var declined := await _wait(func() -> bool: return "declined" in _lobby, 40.0)
	_check(declined and not Online.in_match(), "invite 1: %s said no and the host was told" % friend_name)
	await get_tree().create_timer(2.0).timeout
	# Second invite: the guest joins and the match starts.
	_lobby.clear()
	err = await Online.invite_friend(id, location)
	_check(err == "", "invite 2 sent (%s)" % err)
	var started := await _wait(func() -> bool: return "start" in _lobby, 40.0)
	_check(started, "invite 2: %s joined, START came with the wind seed %s" % [friend_name,
		str(Online.current_match.get("start", {}).get("seed", "?"))])


func _guest() -> void:
	var asked := await _wait(func() -> bool:
		Online.refresh_friends()
		var f := _friend_entry()
		return not f.is_empty() and f["state"] in ["received", "friend"], 60.0)
	_check(asked, "friend request from %s arrived (or you are friends already)" % friend_name)
	if not asked:
		return
	if _friend_entry()["state"] == "received":
		await Online.accept_friend(String(_friend_entry()["id"]))
	var friends := await _wait(func() -> bool:
		Online.refresh_friends()
		var f := _friend_entry()
		return not f.is_empty() and f["state"] == "friend", 20.0)
	_check(friends, "accepted: %s is a friend" % friend_name)
	# Invite 1: say no.
	var got := await _wait(func() -> bool: return not Online.invites.is_empty(), 60.0)
	_check(got, "invite 1 arrived (%s)" % (str(Online.invites[0].get("location", "")) if got else "-"))
	if not got:
		return
	Online.decline_invite(Online.invites[0])
	await _wait(func() -> bool: return Online.invites.is_empty(), 5.0)
	# Invite 2: join.
	got = await _wait(func() -> bool: return not Online.invites.is_empty(), 60.0)
	_check(got, "invite 2 arrived")
	if not got:
		return
	_lobby.clear()
	var err := await Online.accept_invite(Online.invites[0])
	_check(err == "", "joined %s's match (%s)" % [friend_name, err])
	var started := await _wait(func() -> bool: return "start" in _lobby, 30.0)
	_check(started, "START came")


## The match itself: both PCs load it, the AI flies both kites, the server runs the phases
## and the score, and sends RESULT at the end.
func _play() -> void:
	Game.start_online_match()
	var have_match := await _wait(func() -> bool: return get_tree().current_scene is OnlineMatch, 20.0)
	_check(have_match, "the online match loaded (%s)" % Game.selected_location)
	if not have_match:
		return
	var m := get_tree().current_scene as OnlineMatch
	var phases: Array[String] = []
	m.phase_changed.connect(func(p: Match.Phase) -> void:
		phases.append(Match.Phase.keys()[p])
		_say("phase %s (score %d-%d, clock %.0f s, ping %.0f ms)" % [Match.Phase.keys()[p], m.player_cuts, m.rival_cuts,
			m.time_left, Online.round_trip * 1000.0]))
	if Game.flags.has("drop-at"):  # this end's process dies mid-fight, without a word
		await _wait(func() -> bool: return m.phase == Match.Phase.PLAYING, 120.0)
		await get_tree().create_timer(float(Game.flags["drop-at"])).timeout
		_say("dropping out now (the process is killed)")
		OS.kill(OS.get_process_id())
		return
	var finished := await _wait(func() -> bool: return m.phase == Match.Phase.FINISHED, 400.0)
	_check(finished, "the match ran to the end (phases: %s)" % ", ".join(phases))
	if Game.flags.has("expect-server-stop"):
		_check(m.result == Match.Result.NONE and "connection" in m.end_reason.to_lower(),
			"the server stopped mid-fight: no contest (\"%s\")" % m.end_reason)
		return
	if Game.flags.has("expect-drop"):
		_check(m.result == Match.Result.NONE and m.end_reason != "",
			"the friend dropped mid-fight: no contest (\"%s\")" % m.end_reason)
		var res := await _wait(func() -> bool: return not m.server_result.is_empty(), 20.0)
		var xp: Dictionary = m.server_result.get("xp", {})
		_check(res and float(xp.get("result", -1.0)) == 0.0,
			"the server still recorded the match: no result XP, cuts and time up count (%s)" % JSON.stringify(xp))
		Online.leave_match()
		return
	_check("LAUNCH" in phases and "COUNTDOWN" in phases and "PLAYING" in phases,
		"the server ran launch, countdown and fight on both PCs")
	_say("final score %d-%d, result %s, round trip %.0f ms, clock offset %.3f s" % [m.player_cuts, m.rival_cuts,
		Match.Result.keys()[m.result], Online.round_trip * 1000.0, Online.clock_offset])
	var got := await _wait(func() -> bool: return not m.server_result.is_empty(), 20.0)
	_check(got, "the server's RESULT arrived")
	if got:
		var r := m.server_result
		_say("RESULT: %s" % JSON.stringify(r).substr(0, 600))
	var prof := await Online.call_server("profile_get", {})
	_check(prof.has("profile") and not prof.has("error"),
		"profile_get answers with the account's progress (%s)" % JSON.stringify(prof).substr(0, 300))
	await get_tree().create_timer(2.0).timeout
	Online.leave_match()


## profile_merge on the real Lua: a match played away from the server is added once (the same
## id sent again changes nothing), and one claiming more than a match can give is capped.
func _merge_check() -> void:
	var before: Dictionary = (await Online.call_server("profile_get", {})).get("profile", {})
	var xp0 := float(before.get("xp", 0.0))
	var id := "check-%d" % Time.get_unix_time_from_system()
	var entry := {"id": id, "mode": "single", "outcome": "win", "cuts": 2, "against": 1, "survival": 90.0,
		"early_snaps": 0, "spool": "plain"}
	var a: Dictionary = (await Online.call_server("profile_merge", {"entries": [entry]})).get("profile", {})
	var xp1 := float(a.get("xp", 0.0))
	var b: Dictionary = (await Online.call_server("profile_merge", {"entries": [entry]})).get("profile", {})
	var xp2 := float(b.get("xp", 0.0))
	_check(xp1 > xp0 and xp2 == xp1, "profile_merge: an offline win adds %.0f XP once; sent again, nothing (%.0f -> %.0f -> %.0f)" % [
		xp1 - xp0, xp0, xp1, xp2])
	var greedy := {"id": id + "-big", "mode": "single", "outcome": "win", "cuts": 500, "against": 0, "survival": 99999.0,
		"early_snaps": 0, "spool": "plain"}
	var c: Dictionary = (await Online.call_server("profile_merge", {"entries": [greedy]})).get("profile", {})
	var xp3 := float(c.get("xp", 0.0))
	_check(xp3 > xp2 and xp3 - xp2 <= 400.0, "profile_merge: a match claiming 500 cuts is capped (+%.0f XP)" % (xp3 - xp2))
	# A kite-safety mission (kind "mission"): its XP once per mission, never for one made up.
	var reward := float((load("res://tuning/safety.tres") as SafetySettings).xp_reward)
	var done: Variant = c.get("missions", [])
	var fresh := ""
	for m in ["power_line", "low_near_homes", "clear_roof", "safe_landing"]:
		if not (done is Array and (done as Array).has(m)):
			fresh = m
			break
	var mission := fresh if fresh != "" else "power_line"
	var d: Dictionary = (await Online.call_server("profile_merge", {"entries": [
		{"id": id + "-m1", "kind": "mission", "mission": mission}]})).get("profile", {})
	var xp4 := float(d.get("xp", 0.0))
	var e: Dictionary = (await Online.call_server("profile_merge", {"entries": [
		{"id": id + "-m2", "kind": "mission", "mission": mission},
		{"id": id + "-m3", "kind": "mission", "mission": "made_up"}]})).get("profile", {})
	var xp5 := float(e.get("xp", 0.0))
	var listed: Variant = d.get("missions", [])
	if fresh != "":
		_check(is_equal_approx(xp4 - xp3, reward) and listed is Array and (listed as Array).has(mission),
			"profile_merge: a safety mission done offline (%s) gives %.0f XP and is on the account (+%.0f)" % [mission, reward, xp4 - xp3])
	else:
		_check(is_equal_approx(xp4, xp3), "profile_merge: every mission already on the account, a repeat gives nothing")
	_check(is_equal_approx(xp5, xp4), "profile_merge: the same mission again, or one made up, gives nothing (%.0f -> %.0f)" % [xp4, xp5])

