extends Node
## Online play with friends (Sprint 6, autoload "Online"): the Nakama client, the login
## session and the realtime socket, the friends list, invites and the match lobby. The online
## screens and the online match only talk to this; it never changes a scene itself. Where the
## server is and the network timings: tuning/online.tres.
##
## Join Friend: invite_friend() asks the server (ghuri.lua) to make a match for the two of
## you and joins it; the friend gets an invite (invites) and accept_invite() joins it too.
## When both are in, lobby_event "start" carries the wind seed, the place and both players.
##
## Progress: after logging in, and whenever Player 1 has matches waiting for the account or
## a new kite or spool, it syncs them with the account (ProgressSync). reconnect() logs back
## in quietly after the link dropped, so waiting matches go up as soon as the server is back.

## Logged in or out, connecting, or an error (last_error).
signal status_changed
## The friends list changed.
signal friends_changed
## An invite came in or went away.
signal invites_changed
## The match being joined: "start" (both in; data from the server), "declined", "expired",
## "left" (the friend left), "lost" (our connection dropped), "lobby" (who is in).
signal lobby_event(kind: String, data: Dictionary)
## A message inside a match (NetProtocol STATE, LINE, EVENT, PHASE...) from user_id ("" from the server).
signal match_message(op: int, data: PackedByteArray, user_id: String)
## A ping came back: the round trip, s.
signal pinged(round_trip: float)
## Player 1's progress was synced with the account (true), or the server couldn't take it.
signal progress_synced(ok: bool)

enum Status { OFFLINE, CONNECTING, ONLINE }

const SETTINGS: OnlineSettings = preload("res://tuning/online.tres")
const SAVE_PATH := "user://online.cfg"

var status := Status.OFFLINE
## The last thing that went wrong, in words for the player ("" when nothing did).
var last_error := ""
var user_id := ""
var username := ""
## Friends and requests: {id, name, state ("friend", "sent", "received"), online}.
var friends: Array[Dictionary] = []
## Invites to fly: {notification_id, match_id, from_id, from_name, location}.
var invites: Array[Dictionary] = []
## The match being joined or played (empty when none): "id", "role" ("host" or "guest"),
## "friend" ({id, name}), "location", and "start" (the server's START, once both are in).
var current_match: Dictionary = {}
## The last measured round trip to the server, s (-1 before the first ping).
var round_trip := -1.0
## Server clock minus this computer's clock, s (from the pings with the shortest round trips).
var clock_offset := 0.0
## True while Player 1's progress is being synced with the account.
var syncing := false

var _client: NakamaClient
var _session: NakamaSession
var _socket: NakamaSocket
var _best_trip := INF
var _ping_left := 0.0
## When the server was last heard from in the match (any message: pongs come every second), s
## on the ticks clock.
var _heard_at := 0.0
var _sync := ProgressSync.new()
## Something changed during a sync: sync again when it ends.
var _sync_again := false


func _ready() -> void:
	_client = Nakama.create_client(SETTINGS.server_key, SETTINGS.host, SETTINGS.port, SETTINGS.scheme,
		SETTINGS.request_timeout, NakamaLogger.LOG_LEVEL.ERROR)
	_sync.call_server = call_server
	Profile.changed.connect(_on_profile_changed)
	# Log back in quietly with the saved session (normal runs only, never in tests or demos).
	if Game.flags.has("online-login"):
		login_test_account.call_deferred(String(Game.flags["online-login"]))
	elif _may_save() and has_saved_session():
		restore.call_deferred()


func _process(delta: float) -> void:
	# While in a match (the lobby or the game), ping now and then: the round trip for the
	# connection icon, and the server clock that times the phases and the snapshots.
	if not in_match():
		return
	_ping_left -= delta
	if _ping_left <= 0.0:
		_ping_left = 1.0 / SETTINGS.ping_rate
		ping()


func is_online() -> bool:
	return status == Status.ONLINE


func in_match() -> bool:
	return not current_match.is_empty()


# --- Logging in and out --------------------------------------------------------------

## Log in with an email and password. Returns "" or what went wrong.
func login(email: String, password: String, stay := true) -> String:
	if not _begin():
		return last_error
	var session: NakamaSession = await _client.authenticate_email_async(email.strip_edges(), password, null, false)
	if session.is_exception():
		return _fail(_explain(session.get_exception()))
	return await _start(session, stay)


## Make a new account (and log in). Returns "" or what went wrong.
func sign_up(name: String, email: String, password: String, stay := true) -> String:
	name = name.strip_edges()
	if name.length() < 3:
		return _fail("Pick a username of at least 3 letters.")
	if password.length() < 8:
		return _fail("The password needs at least 8 characters.")
	if not _begin():
		return last_error
	var session: NakamaSession = await _client.authenticate_email_async(email.strip_edges(), password, name, true)
	if session.is_exception():
		return _fail(_explain(session.get_exception()))
	return await _start(session, stay)


## Dev and tests (--online-login=NAME): a test account kept by this name, with no password and
## nothing saved, so two game windows on one computer can be two players.
func login_test_account(name: String) -> String:
	if not _begin():
		return last_error
	var device := ("ghuri-test-%s-000000" % name).left(64)
	var session: NakamaSession = await _client.authenticate_device_async(device, name, true)
	if session.is_exception():
		return _fail(_explain(session.get_exception()))
	return await _start(session, false)


## Log back in with the saved session. Returns "" or what went wrong.
func restore() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return _fail("")
	var token := String(cfg.get_value("session", "token", ""))
	var refresh := String(cfg.get_value("session", "refresh_token", ""))
	if token == "":
		return _fail("")
	var session := NakamaSession.new(token, false, refresh)
	if session.is_refresh_expired():
		_forget_session()
		return _fail("")
	if not _begin():
		return last_error
	if session.is_expired():
		session = await _client.session_refresh_async(session)
		if session.is_exception():
			var e: NakamaException = session.get_exception()
			if not _unreachable(e):
				_forget_session()  # the server refused it; a server that is down keeps it
			return _fail(_explain(e))
	return await _start(session, true)


## Logs back in quietly after the link dropped (with the session kept in memory) or with the
## saved session; then the progress syncs. While still online it only sends what is waiting;
## it does nothing while connecting, or with no session (after logging out).
func reconnect() -> void:
	if status == Status.ONLINE:
		# Still logged in: a link that dropped without a word may never have closed the socket,
		# so a sync may have failed meanwhile. Send whatever is still waiting.
		_on_profile_changed()
		return
	if status != Status.OFFLINE:
		return
	if _session == null:
		if _may_save() and has_saved_session():
			await restore()
		return
	if _session.is_refresh_expired() or not _begin():
		return
	var session := _session
	if session.is_expired():
		session = await _client.session_refresh_async(session)
		if session.is_exception():
			_fail(_explain(session.get_exception()))
			return
	await _start(session, _may_save() and has_saved_session())


func has_saved_session() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(SAVE_PATH) == OK and String(cfg.get_value("session", "token", "")) != ""


## The email last used to log in (to fill in the login screen).
func last_email() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return ""
	return String(cfg.get_value("login", "email", ""))


func remember_email(email: String) -> void:
	if not _may_save():
		return
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("login", "email", email.strip_edges())
	cfg.save(SAVE_PATH)


func logout() -> void:
	if in_match():
		leave_match()
	if _session != null and status == Status.ONLINE:
		_client.session_logout_async(_session)
	_close_socket()
	_forget_session()
	_session = null
	user_id = ""
	username = ""
	friends.clear()
	invites.clear()
	_set_status(Status.OFFLINE)
	friends_changed.emit()
	invites_changed.emit()


func _begin() -> bool:
	if status == Status.CONNECTING:
		last_error = "Already connecting..."
		return false
	last_error = ""
	_set_status(Status.CONNECTING)
	return true


func _start(session: NakamaSession, stay: bool) -> String:
	_session = session
	_close_socket()
	_socket = Nakama.create_socket_from(_client)
	_socket.received_notification.connect(_on_notification)
	_socket.received_match_state.connect(_on_match_state)
	_socket.received_status_presence.connect(_on_status_presence)
	_socket.closed.connect(_on_socket_closed)
	var res = await _socket.connect_async(_session, true, SETTINGS.request_timeout)
	if res.is_exception():
		_close_socket()
		return _fail(_explain(res.get_exception()))
	var account = await _client.get_account_async(_session)
	if account.is_exception():
		_close_socket()
		return _fail(_explain(account.get_exception()))
	user_id = account.user.id
	username = account.user.username
	if stay:
		_save_session()
	_set_status(Status.ONLINE)
	refresh_friends()
	refresh_invites()
	sync_progress()
	return ""


func _fail(message: String) -> String:
	last_error = message
	_set_status(Status.OFFLINE)
	return message if message != "" else "Not logged in."


func _set_status(s: Status) -> void:
	status = s
	status_changed.emit()


func _save_session() -> void:
	if not _may_save() or _session == null:
		return
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("session", "token", _session.token)
	cfg.set_value("session", "refresh_token", _session.refresh_token)
	cfg.save(SAVE_PATH)


func _forget_session() -> void:
	if not _may_save():
		return
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK and cfg.has_section("session"):
		cfg.erase_section("session")
		cfg.save(SAVE_PATH)


## Normal runs keep the session; tests, demos and test accounts never write it.
func _may_save() -> bool:
	return Profile.can_save() and DisplayServer.get_name() != "headless"


func _close_socket() -> void:
	if _socket != null:
		for s: Array in [[_socket.received_notification, _on_notification],
				[_socket.received_match_state, _on_match_state],
				[_socket.received_status_presence, _on_status_presence], [_socket.closed, _on_socket_closed]]:
			if (s[0] as Signal).is_connected(s[1]):
				(s[0] as Signal).disconnect(s[1])
		_socket.close()
		_socket = null


## The request never got an answer (no server, no network), as opposed to a refusal.
static func _unreachable(e: NakamaException) -> bool:
	return e == null or e.status_code <= 0 or e.message.contains("HTTPRequest failed") or e.message.contains("connect")


## A request's failure in words for the player.
static func _explain(e: NakamaException) -> String:
	if e == null:
		return "Something went wrong."
	match e.grpc_status_code:
		3:  # INVALID_ARGUMENT: the server says what is wrong
			return e.message
		5:
			return "No player found."
		6:
			return "That username or email is already taken."
		16:
			return "Wrong email or password."
	match e.status_code:
		401:
			return "Wrong email or password."
		404:
			return "No player found."
		409:
			return "That username or email is already taken."
	if _unreachable(e):
		return "Can't reach the server. Check that it is running, or play offline."
	return e.message if e.message != "" else "Something went wrong."


# --- Progress --------------------------------------------------------------------------

## Calls a server RPC with a JSON payload. Returns the JSON answer, or {"error": "..."}.
func call_server(rpc_name: String, payload: Dictionary) -> Dictionary:
	if _session == null or status != Status.ONLINE:
		return {"error": "Not logged in."}
	var res = await _client.rpc_async(_session, rpc_name, JSON.stringify(payload))
	if res.is_exception():
		return {"error": _explain(res.get_exception())}
	var answer: Variant = JSON.parse_string(res.payload) if res.payload != "" else {}
	return answer if typeof(answer) == TYPE_DICTIONARY else {"error": "The server's answer couldn't be read."}


## Sends Player 1's waiting matches (and a new kite or spool) to the account and takes the
## account's progress. Returns true when it worked. A call during a sync runs once more after it.
func sync_progress() -> bool:
	if not is_online():
		return false
	if syncing:
		_sync_again = true
		return false
	syncing = true
	# Test accounts and test runs never hand this PC's own progress to an account.
	var ok: bool = await _sync.sync(user_id, Profile.can_save())
	syncing = false
	progress_synced.emit(ok)
	if _sync_again:
		_sync_again = false
		sync_progress()
	return ok


## A match finished away from the server, or a new kite or spool: sync it when online.
func _on_profile_changed() -> void:
	if not is_online() or Profile.account_id != user_id:
		return
	if Profile.gear_dirty or not Profile.queued_for(user_id).is_empty():
		sync_progress()


# --- Friends ---------------------------------------------------------------------------

## Reload the friends list from the server.
func refresh_friends() -> void:
	if not is_online():
		return
	var list = await _client.list_friends_async(_session, null, 100)
	if list.is_exception():
		last_error = _explain(list.get_exception())
		return
	var out: Array[Dictionary] = []
	var follow := PackedStringArray()
	for f in list.friends:
		var state := ""
		match int(f.state):
			0:
				state = "friend"
				follow.append(f.user.id)
			1:
				state = "sent"
			2:
				state = "received"
			_:
				continue
		out.append({"id": f.user.id, "name": f.user.username, "state": state, "online": bool(f.user.online)})
	# Requests first, then friends who are online, then the rest, by name.
	var rank := func(f: Dictionary) -> int:
		match f["state"]:
			"received":
				return 0
			"friend":
				return 1 if f["online"] else 2
		return 3
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = rank.call(a)
		var rb: int = rank.call(b)
		return ra < rb if ra != rb else String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
	friends = out
	friends_changed.emit()
	if not follow.is_empty() and _socket != null:
		_socket.follow_users_async(follow, PackedStringArray())


## Send a friend request by username (or accept theirs). Returns "" or what went wrong.
func add_friend(name: String) -> String:
	name = name.strip_edges()
	if name == "":
		return "Type a username."
	if name.to_lower() == username.to_lower():
		return "That's you!"
	if not is_online():
		return "Not logged in."
	# Look the name up first: the server quietly ignores unknown names.
	var users = await _client.get_users_async(_session, PackedStringArray(), PackedStringArray([name]))
	if users.is_exception():
		return _explain(users.get_exception())
	if users.users.is_empty():
		return "No player called \"%s\"." % name
	var res = await _client.add_friends_async(_session, PackedStringArray([users.users[0].id]))
	if res.is_exception():
		return _explain(res.get_exception())
	await refresh_friends()
	return ""


## Accept a friend request.
func accept_friend(id: String) -> void:
	if not is_online():
		return
	await _client.add_friends_async(_session, PackedStringArray([id]))
	refresh_friends()


## Decline a request, cancel one you sent, or remove a friend.
func remove_friend(id: String) -> void:
	if not is_online():
		return
	await _client.delete_friends_async(_session, PackedStringArray([id]))
	refresh_friends()


func friend(id: String) -> Dictionary:
	for f in friends:
		if f["id"] == id:
			return f
	return {}


func _on_status_presence(event) -> void:
	var changed := false
	for p in event.joins:
		changed = _set_online(p.user_id, true) or changed
	for p in event.leaves:
		changed = _set_online(p.user_id, false) or changed
	if changed:
		friends_changed.emit()


func _set_online(id: String, online: bool) -> bool:
	for f in friends:
		if f["id"] == id and f["online"] != online:
			f["online"] = online
			return true
	return false


# --- Invites and the lobby ---------------------------------------------------------------

## Reload pending invites (sent while we were away).
func refresh_invites() -> void:
	if not is_online():
		return
	var list = await _client.list_notifications_async(_session, 100)
	if list.is_exception():
		return
	var gone := PackedStringArray()
	var stale := PackedStringArray()
	invites.clear()
	for n in list.notifications:
		var data: Variant = JSON.parse_string(n.content) if n.content != "" else {}
		if typeof(data) != TYPE_DICTIONARY:
			continue
		if int(n.code) == NetProtocol.INVITE_GONE_CODE:
			gone.append(String(data.get("match_id", "")))
			stale.append(n.id)
		elif int(n.code) == NetProtocol.INVITE_CODE:
			if _age(String(n.create_time)) > SETTINGS.invite_stale_after:
				stale.append(n.id)
			else:
				_add_invite(n.id, data)
	for id in gone:
		_drop_invite(id)
	if not stale.is_empty():
		_client.delete_notifications_async(_session, stale)
	invites_changed.emit()


## Invite a friend to fly and join the match the server makes. While waiting, lobby_event
## says what happens. Returns "" or what went wrong.
func invite_friend(friend_id: String, location: String) -> String:
	if not is_online():
		return "Not logged in."
	if in_match():
		leave_match()
	var res = await _client.rpc_async(_session, "invite_friend",
		JSON.stringify({"friend_id": friend_id, "location": location}))
	if res.is_exception():
		return _explain(res.get_exception())
	var answer: Variant = JSON.parse_string(res.payload)
	if typeof(answer) != TYPE_DICTIONARY or String(answer.get("match_id", "")) == "":
		return "The server didn't make a match."
	var f := friend(friend_id)
	return await _join(String(answer["match_id"]), "host", {"id": friend_id, "name": f.get("name", "your friend")},
		location)


## Join a friend's match from their invite. Returns "" or what went wrong.
func accept_invite(invite: Dictionary) -> String:
	if not is_online():
		return "Not logged in."
	if in_match():
		leave_match()
	var err := await _join(String(invite["match_id"]), "guest",
		{"id": invite["from_id"], "name": invite["from_name"]}, String(invite["location"]))
	_forget_invite(invite)
	if err != "":
		return "That invite has run out."
	return ""


## Say no to an invite (the friend is told).
func decline_invite(invite: Dictionary) -> void:
	if is_online():
		_client.rpc_async(_session, "decline_invite", JSON.stringify({"match_id": invite["match_id"]}))
	_forget_invite(invite)


## Leave the match being joined or played (also cancels a waiting invite).
func leave_match() -> void:
	if in_match() and _socket != null:
		_socket.leave_match_async(String(current_match["id"]))
	current_match = {}


## Send a binary message to the friend in the match (fire and forget).
func send_bytes(op: int, data: PackedByteArray) -> void:
	if in_match() and _socket != null:
		_socket.send_match_state_raw_async(String(current_match["id"]), op, data)


## Send a JSON message to the friend (or the server) in the match.
func send_json(op: int, data: Dictionary) -> void:
	if in_match() and _socket != null:
		_socket.send_match_state_async(String(current_match["id"]), op, JSON.stringify(data))


## Measure the round trip and the server clock (the answer comes as `pinged`).
func ping() -> void:
	send_json(NetProtocol.PING, {"t": Time.get_unix_time_from_system()})


## Seconds since anything came from the server in this match. The pings get an answer every
## second, so a long silence means this PC's own link is down (not just a quiet friend).
func server_quiet_time() -> float:
	return Time.get_ticks_msec() / 1000.0 - _heard_at if in_match() else 0.0


## The server's clock now, s since 1970 (this clock plus the measured offset).
func server_time() -> float:
	return Time.get_unix_time_from_system() + clock_offset


func _join(match_id: String, role: String, friend_info: Dictionary, location: String) -> String:
	var rec := Profile.player(0)
	var meta := {"level": str(rec.level()), "kite": rec.selected_kite().id, "spool": rec.selected_spool().id}
	current_match = {"id": match_id, "role": role, "friend": friend_info, "location": location}
	_best_trip = INF
	_ping_left = 0.0
	_heard_at = Time.get_ticks_msec() / 1000.0
	var joined = await _socket.join_match_async(match_id, meta)
	if joined.is_exception():
		current_match = {}
		return _explain(joined.get_exception())
	return ""


## Seconds since a server time stamp (RFC 3339, UTC), or 0 if it can't be read.
func _age(stamp: String) -> float:
	if stamp.length() < 19:
		return 0.0
	var t := Time.get_unix_time_from_datetime_string(stamp.substr(0, 19))
	return maxf(Time.get_unix_time_from_system() - t, 0.0) if t > 0 else 0.0


func _add_invite(notification_id: String, data: Dictionary) -> void:
	var match_id := String(data.get("match_id", ""))
	if match_id == "":
		return
	for inv in invites:
		if inv["match_id"] == match_id:
			return
	invites.append({"notification_id": notification_id, "match_id": match_id,
		"from_id": String(data.get("from_id", "")), "from_name": String(data.get("from_name", "A friend")),
		"location": String(data.get("location", "rooftop"))})


func _drop_invite(match_id: String) -> void:
	for i in range(invites.size() - 1, -1, -1):
		if invites[i]["match_id"] == match_id:
			if is_online() and String(invites[i]["notification_id"]) != "":
				_client.delete_notifications_async(_session, PackedStringArray([invites[i]["notification_id"]]))
			invites.remove_at(i)


func _forget_invite(invite: Dictionary) -> void:
	_drop_invite(String(invite["match_id"]))
	invites_changed.emit()


func _on_notification(n) -> void:
	var data: Variant = JSON.parse_string(n.content) if n.content != "" else {}
	if typeof(data) != TYPE_DICTIONARY:
		return
	match int(n.code):
		NetProtocol.INVITE_CODE:
			_add_invite(n.id, data)
		NetProtocol.INVITE_GONE_CODE:
			_drop_invite(String(data.get("match_id", "")))
			if n.id != "" and n.persistent:
				_client.delete_notifications_async(_session, PackedStringArray([n.id]))
		_:
			return
	invites_changed.emit()


func _on_match_state(state) -> void:
	if not in_match() or state.match_id != String(current_match["id"]):
		return
	_heard_at = Time.get_ticks_msec() / 1000.0
	var op := int(state.op_code)
	var from := String(state.presence.user_id) if state.presence != null else ""
	match op:
		NetProtocol.START, NetProtocol.DECLINED, NetProtocol.EXPIRED, NetProtocol.LEFT, NetProtocol.LOBBY:
			var data: Variant = JSON.parse_string(state.data) if state.data != "" else {}
			var info: Dictionary = data if typeof(data) == TYPE_DICTIONARY else {}
			var kind := {NetProtocol.START: "start", NetProtocol.DECLINED: "declined", NetProtocol.EXPIRED: "expired",
				NetProtocol.LEFT: "left", NetProtocol.LOBBY: "lobby"}[op] as String
			if op == NetProtocol.START:
				current_match["start"] = info
				# A first guess at the server clock until the pings settle it.
				if _best_trip == INF and info.has("server_time"):
					clock_offset = float(info["server_time"]) / 1000.0 - Time.get_unix_time_from_system()
			lobby_event.emit(kind, info)
			if op == NetProtocol.DECLINED or op == NetProtocol.EXPIRED:
				current_match = {}
		NetProtocol.PONG:
			var data: Variant = JSON.parse_string(state.data)
			if typeof(data) == TYPE_DICTIONARY:
				_on_pong(float(data.get("t", 0.0)), float(data.get("s", 0.0)) / 1000.0)
		_:
			match_message.emit(op, state.binary_data, from)


func _on_pong(sent: float, server_s: float) -> void:
	var now := Time.get_unix_time_from_system()
	round_trip = maxf(now - sent, 0.0)
	# The server read its clock about half a round trip before the answer got here. Trust the
	# samples with the shortest round trips (they are the least skewed by queues).
	if round_trip <= _best_trip * 1.5 or _best_trip == INF:
		_best_trip = minf(_best_trip, round_trip)
		clock_offset = server_s + round_trip * 0.5 - now
	pinged.emit(round_trip)


func _on_socket_closed() -> void:
	var was_in_match := in_match()
	current_match = {}
	if status == Status.ONLINE:
		last_error = "Lost the connection to the server."
		_set_status(Status.OFFLINE)
	if was_in_match:
		lobby_event.emit("lost", {})
