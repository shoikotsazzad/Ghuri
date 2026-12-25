class_name OnlineMatch
extends Match
## An online match against a friend on another PC, through the Nakama server (Online).
##
## You are always `player` (the boy, red line); the friend is `rival` (the rival kid, violet
## line), a puppet that plays back what their PC sends (NetPuppet). One shared world: the host
## (who invited) stands at the location's player spot and the guest at its rival spot, so
## both PCs see the same roofs, and the same wind (the server's seed, timed by the server
## clock).
##
## Each PC flies its own kite and decides the cuts of its own line: CutManager leaves the
## puppet's line alone, and your cuts and crashes go to the friend as events. The kite, the
## line and the helper go out as STATE and LINE snapshots. The gear check stays on this PC;
## the server only hears "ready".
##
## The server is the referee: the launch starts when both have checked their gear, the
## countdown when both kites are up (or the launch takes too long), then it keeps the clock
## and the score and ends the match. Phase changes carry a time on the server clock, so both
## PCs change together. If the friend leaves, or nothing arrives from them for
## friend_gone_after, the match ends with no result.
##
## XP: the server records the match on both accounts when it ends and sends each player their
## RESULT (server_result). For that it hears when your kite goes up and comes down ("air"
## events) and whether a cut of your line came too soon on a glass spool ("early").

## The server recorded this match on your account (RESULT; server_result has it).
signal result_saved

## Phase names the server uses.
const PHASES := {"launch": Phase.LAUNCH, "countdown": Phase.COUNTDOWN, "playing": Phase.PLAYING,
	"finished": Phase.FINISHED}
const SETTINGS: OnlineSettings = preload("res://tuning/online.tres")

## Where messages go and come from: the Online autoload (the Nakama server). The headless
## tests put a loopback stand-in here before the match enters the tree. It needs
## current_match, username, round_trip, in_match(), server_time(), server_quiet_time(),
## send_bytes(), send_json(), leave_match() and the match_message and lobby_event signals.
var net: Node
## The server's record of this match for you (RESULT), empty until it arrives: "match_id",
## "outcome", "cuts", "against", "survival", "early_snaps", "xp" (by part, as
## PlayerRecord.xp_for_match), "old_xp", "new_xp", "badges" (ids earned) and "profile" (your
## account's progress after it).
var server_result: Dictionary = {}

var _host := true
var _match_id := ""
## The server clock when the match began (START), s since 1970.
var _epoch := 0.0
## The friend: {"id", "name", "level", "kite", "spool"}.
var _friend: Dictionary = {}
var _puppet: NetPuppet
var _state_left := 0.0
var _line_left := 0.0
## Phase changes from the server, waiting for their time: {"phase", "at" (server s), ...}.
var _schedule: Array[Dictionary] = []
var _ready_sent := false
var _up_sent := false
## Whether the server was last told your kite is up ("air" events).
var _air_sent := false
var _playing_at := 0.0
var _duration := 0.0


func _ready() -> void:
	if net == null:
		net = Online
	var cm: Dictionary = net.current_match
	var start: Dictionary = cm.get("start", {})
	_host = String(cm.get("role", "host")) == "host"
	_match_id = String(cm.get("id", ""))
	_epoch = float(start.get("server_time", 0.0)) / 1000.0
	_friend = start.get("guest" if _host else "host", {})
	if _friend.is_empty():
		_friend = cm.get("friend", {})
	super()
	# The server's wind seed, so both PCs fly in the same wind (wind.time follows the server
	# clock, see _advance_phase).
	var ws := wind.settings.duplicate() as WindSettings
	ws.noise_seed = int(start.get("seed", ws.noise_seed))
	wind.apply_settings(ws)
	cuts.slowmo_enabled = false
	_duration = settings.duration
	net.match_message.connect(_on_message)
	net.lobby_event.connect(_on_lobby)
	if not net.in_match():
		# Run on its own (no friend, no server): nothing to play.
		push_warning("OnlineMatch: not in an online match")
		_end_online("none", "lost")
	elif human_players().is_empty():
		begin_launch()  # --autopilot: nobody to tick the gear check, so ready at once


func _exit_tree() -> void:
	if net.in_match():
		net.leave_match()


# --- Hooks --------------------------------------------------------------------------

func is_online() -> bool:
	return true


func can_walk_in() -> bool:
	return false


func can_restart() -> bool:
	return false


func rival_title() -> String:
	return friend_name()


## The friend's username.
func friend_name() -> String:
	return String(_friend.get("name", "your friend"))


func waiting_text() -> String:
	if _ready_sent and phase == Phase.PREP:
		return "Waiting for %s" % friend_name()
	return ""


## The link for the HUD chip: "state" 0 fine, 1 slow, 2 lost; "who" is "you" when this PC's
## own link is down (the server is silent too), "friend" when only the friend went quiet.
func connection() -> Dictionary:
	var s := SETTINGS
	var quiet := _puppet.quiet_time() if _puppet else 0.0
	var server_quiet := float(net.server_quiet_time())
	var state := 0
	var who := ""
	if not net.in_match() or server_quiet >= s.lost_after:
		state = 2
		who = "you"
	elif quiet >= s.lost_after:
		state = 2
		who = "friend"
	elif quiet >= s.quiet_after or server_quiet >= s.quiet_after or net.round_trip > s.slow_round_trip:
		state = 1
	return {"state": state, "who": who,
		"ping_ms": roundi(net.round_trip * 1000.0) if net.round_trip >= 0.0 else -1}


## Online both players always check their gear first (there is no walk and no restart),
## also under --autopilot: the server starts the launch when both are ready.
func _take_prep() -> Game.Prep:
	Game.take_prep()
	return Game.Prep.GEAR


## The host at the player spot, the guest at the rival spot (on every PC).
func _place_flyers() -> void:
	var mine := location.player_spot if _host else location.rival_spot
	var theirs := location.rival_spot if _host else location.player_spot
	player.global_transform = mine.global_transform
	rival.global_transform = theirs.global_transform


## Your kite and spool from your profile; the friend's from the lobby message (in the second
## colourway when it's the same kite as yours). Both fly the shop kites without workshop
## builds: each PC wears the other's line with the puppet's sharpness, and the lobby carries
## only the kite and spool ids. Hook for later: send the build in the join metadata (Online.
## _join), keep it in the referee's lobby, and apply it to both kites here.
func _setup_gear() -> void:
	_apply_kite(player, Game.player_kite(0, false))
	player.spool_type = Game.player_spool(0)
	var k := Game.KITES.find(String(_friend.get("kite", "")))
	if k == null:
		k = Game.KITES.starter()
	_apply_kite(rival, k, k.id == player_kite.id)
	var sp := Profile.SPOOLS.find(String(_friend.get("spool", "")))
	rival.spool_type = sp if sp else Profile.SPOOLS.starter()
	rival.display_name = friend_name()


## Your keys fly your kite (the AI with --autopilot); the friend's flyer is a puppet.
func _setup_pilots() -> void:
	if Game.autopilot:
		_add_ai(player, rival)
	else:
		_add_input(player, "")
	rival.puppet = true
	_puppet = NetPuppet.new()
	_puppet.name = "NetPuppet"
	_puppet.settings = SETTINGS
	_puppet.clock = shared_time
	rival.add_child(_puppet)
	_puppet.kite_cut.connect(func(point: Vector3) -> void: cuts.apply_remote_cut(rival, player, point))
	_puppet.kite_crashed.connect(rival.puppet_crash)
	_puppet.new_kite.connect(_on_friend_new_kite)


## Only your own kite: the friend's comes from their PC.
func _ground_kites() -> void:
	player.ground_kite()


## The gear check is done: tell the server. The launch starts when both are ready.
func begin_launch() -> void:
	if phase != Phase.PREP or _ready_sent:
		return
	_ready_sent = true
	_send_event({"kind": "ready"})


## While the pause menu is open (the world can't stop online) your hands are off the line.
func set_menu_open(open: bool) -> void:
	var input := player.get_node_or_null("PlayerInput")
	if input:
		input.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	if open:
		player.pull = false
		player.reel = false
		player.steer = 0.0


## Seconds since the match began on the server clock (the time base of every snapshot).
func shared_time() -> float:
	return net.server_time() - _epoch


# --- Phases and messages ---------------------------------------------------------------

func _advance_phase(delta: float) -> void:
	var now: float = net.server_time()
	wind.time = now - _epoch
	while not _schedule.is_empty() and now >= float(_schedule[0]["at"]):
		_apply_phase(_schedule.pop_front())
	if phase in [Phase.LAUNCH, Phase.COUNTDOWN, Phase.PLAYING] and player.has_kite_in_air() != _air_sent:
		# The server times your kite's air time in the fight from these (your XP).
		_air_sent = not _air_sent
		_send_event({"kind": "air", "up": _air_sent})
	match phase:
		Phase.LAUNCH:
			if not _up_sent and player.is_kite_up(settings.launch_ready_line, settings.launch_ready_height):
				_up_sent = true
				_send_event({"kind": "up"})
		Phase.PLAYING:
			time_left = maxf(_duration - (now - _playing_at), 0.0)
			if player.has_kite_in_air():
				player_air_time += delta
			if rival.has_kite_in_air():
				rival_air_time += delta
	if phase != Phase.FINISHED and _puppet and _puppet.quiet_time() >= SETTINGS.friend_gone_after:
		# Silent friend: if the server is silent too, it's this PC's own link.
		_end_online("none", "lost" if float(net.server_quiet_time()) >= SETTINGS.lost_after else "quiet")
	_send_snapshots(delta)


func _apply_phase(p: Dictionary) -> void:
	var name := String(p.get("phase", ""))
	if not PHASES.has(name) or phase == Phase.FINISHED:
		return
	if name == "finished":
		# The server's final tally (in case a score message went missing).
		if p.has("host_cuts") and p.has("guest_cuts"):
			player_cuts = int(p["host_cuts" if _host else "guest_cuts"])
			rival_cuts = int(p["guest_cuts" if _host else "host_cuts"])
		_end_online(String(p.get("result", "none")), String(p.get("reason", "")))
		return
	if phase == Phase.PREP:
		super.begin_launch()  # kites down at the feet, lines tied on, the launch
	match name:
		"countdown":
			if phase == Phase.LAUNCH:
				_set_phase(Phase.COUNTDOWN)
		"playing":
			_playing_at = float(p["at"])
			_duration = float(p.get("duration", settings.duration))
			time_left = _duration
			if phase != Phase.PLAYING:
				_set_phase(Phase.PLAYING)


## The server's end: "host", "guest", "draw", or "none" (no result) with why.
func _end_online(winner: String, reason: String) -> void:
	if phase == Phase.FINISHED:
		return
	match reason:
		"left":
			var who := friend_name()
			end_reason = "%s left the match" % (who[0].to_upper() + who.substr(1))
		"lost":
			end_reason = "The connection to the server dropped"
		"quiet":
			end_reason = "Nothing heard from %s for %d seconds" % [friend_name(), roundi(SETTINGS.friend_gone_after)]
	var r := Result.NONE
	match winner:
		"host":
			r = Result.PLAYER_WIN if _host else Result.RIVAL_WIN
		"guest":
			r = Result.RIVAL_WIN if _host else Result.PLAYER_WIN
		"draw":
			r = Result.DRAW
	if r == Result.NONE and end_reason == "":
		end_reason = "The match was called off"
	if _puppet:
		# The server's finish comes right behind the friend's last cut (sent first), so playback
		# hasn't reached that cut yet: show it now, before the result, as a local match would.
		_puppet.play_pending_events()
	_end(r)
	if reason in ["left", "lost", "quiet"]:
		_pack_friend()  # nothing more will come from the friend
	if reason in ["lost", "quiet"] and net.in_match():
		net.leave_match()


func _on_message(op: int, data: PackedByteArray, _from: String) -> void:
	match op:
		NetProtocol.STATE:
			if _puppet:
				_puppet.push_state(data)
		NetProtocol.LINE:
			if _puppet:
				_puppet.push_line(data)
		NetProtocol.EVENT:
			var e := _json(data)
			if _puppet and String(e.get("kind", "")) in ["cut", "crash"]:
				_puppet.push_event(e)
		NetProtocol.PHASE:
			var p := _json(data)
			p["at"] = float(p.get("at", 0.0)) / 1000.0
			_schedule.append(p)
			_schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
		NetProtocol.SCORE:
			_on_score(_json(data))
		NetProtocol.RESULT:
			var r := _json(data)
			if not r.is_empty():
				server_result = r
				result_saved.emit()


func _on_lobby(kind: String, _data: Dictionary) -> void:
	if phase == Phase.FINISHED:
		if kind in ["left", "lost"]:
			_pack_friend()  # gone during the pack-up: nothing more will come from them
		return
	match kind:
		"left":
			_end_online("none", "left")
		"lost":
			_end_online("none", "lost")


## The friend's kite is put away here, and their puppet stops playing back.
func _pack_friend() -> void:
	if _puppet:
		_puppet.set_physics_process(false)
	rival.puppet_pack()


## Both tallies from the server; whoever's went up scored.
func _on_score(d: Dictionary) -> void:
	if d.is_empty():
		return
	var mine := int(d.get("host" if _host else "guest", player_cuts))
	var theirs := int(d.get("guest" if _host else "host", rival_cuts))
	var mine_up := mine > player_cuts
	var theirs_up := theirs > rival_cuts
	player_cuts = mine
	rival_cuts = theirs
	if mine_up:
		scored.emit(player, rival)
	if theirs_up:
		scored.emit(rival, player)


# --- Cuts, crashes and new kites -------------------------------------------------------

## Your line was cut on this PC: tell the friend and the server (the score comes back from
## the server). The friend's cut (applied from their event) only shakes the camera here.
func _on_line_cut(victim: Flyer, _attacker: Flyer, point: Vector3) -> void:
	camera.shake(camera.settings.cut_shake)
	if phase != Phase.PLAYING:
		return
	if victim == player:
		var early := _snapped_early(player)
		_send_event({"kind": "cut", "life": player.kite_life, "point": [point.x, point.y, point.z],
			"early": early})
		if early:
			player_early_snaps += 1
		respawn_at[player] = _clock + settings.respawn_delay
	else:
		respawn_at[rival] = _clock + settings.respawn_delay  # for the HUD's countdown only


func _on_kite_crashed(flyer: Flyer) -> void:
	kite_crashed.emit(flyer)
	if flyer == player:
		camera.shake(camera.settings.crash_shake)
		_send_event({"kind": "crash", "life": player.kite_life})
	if phase != Phase.FINISHED and not respawn_at.has(flyer):
		respawn_at[flyer] = _clock + settings.crash_respawn_delay


## Your new kite as usual; the friend's new kite comes from their PC (_on_friend_new_kite).
func _relaunch(flyer: Flyer) -> void:
	if flyer == player:
		super(flyer)


func _on_friend_new_kite() -> void:
	respawn_at.erase(rival)
	if settings.renew_line_on_respawn and player.has_line():
		player.line.health = 1.0
	kite_relaunched.emit(rival)


# --- Sending -----------------------------------------------------------------------------

func _send_snapshots(delta: float) -> void:
	if not net.in_match():
		return
	var s := SETTINGS
	var t := shared_time()
	_state_left -= delta
	if _state_left <= 0.0:
		_state_left = 1.0 / s.state_rate
		net.send_bytes(NetProtocol.STATE, NetSnapshot.encode_state(player, t))
	_line_left -= delta
	if _line_left <= 0.0:
		_line_left = 1.0 / s.line_rate
		if is_instance_valid(player.line) and player.line.is_fighting():
			net.send_bytes(NetProtocol.LINE, NetSnapshot.encode_line(player.line, t, player.kite_life))


func _send_event(e: Dictionary) -> void:
	e["t"] = shared_time()
	net.send_json(NetProtocol.EVENT, e)


## The server's id for this match (kept after the link drops). A result saved on this PC
## while the server's RESULT is missing carries it, so the account counts the match once.
func match_id() -> String:
	return _match_id


func _json(data: PackedByteArray) -> Dictionary:
	var v: Variant = JSON.parse_string(data.get_string_from_utf8())
	return v if typeof(v) == TYPE_DICTIONARY else {}
