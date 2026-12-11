extends Node
## Dev: an online match with no server. Two PCs run in this one process, wired through the
## tests' loopback (LoopbackNet ends and LoopbackReferee, which follows the Lua referee's
## rules). The host's match (you) fills the window; the friend's PC plays in the background,
## flown by the AI. For looking at online play (the HUD, the puppet kite, the pause menu,
## the result screen) without Docker. Nothing is saved to the profile.
##
##   Godot --path . res://tests/online_view.tscn -- --location=field [--autopilot]
##
##   --autopilot          the AI flies your kite too (else your keys, after the gear check)
##   --friend-view        the friend's screen in an inset, bottom right
##   --friend-delay=S     the friend's game starts S seconds later (to see the waiting text)
##   --friend-leaves=S    the friend closes their game S seconds in (a match with no result)
##   --latency=MS         one-way delay to the server (default 40), --jitter=MS (default 15)
##   --stall-every=S      Wi-Fi stalls: about every S seconds a PC's link holds everything for
##   --stall-ms=MS        MS milliseconds (default 600), then delivers it all at once
##   --drop-at=S          your link drops S seconds in, without a word (nothing either way)
##   --friend-drops=S     the friend's link drops S seconds in, without a word
##   --match-seconds=S    a shorter fight
## plus the usual --screenshot, --screenshot-dir, --quit-at, --pause-at and --hide-hud.

const LOOPBACK_NET := preload("res://tests/loopback_net.gd")
const LOOPBACK_REFEREE := preload("res://tests/loopback_referee.gd")
const MATCH_SCENE := "res://src/match/online_match.tscn"
## Usernames on the two test PCs.
const NAMES := ["rafi", "arif"]

var _referee: Node
var _ends: Array = []


func _ready() -> void:
	Game.flags["test"] = "online-view"  # never save the profile
	var flags := Game.flags
	_referee = LOOPBACK_REFEREE.new()
	_referee.latency = float(flags.get("latency", "40")) / 1000.0
	_referee.jitter = float(flags.get("jitter", "15")) / 1000.0
	_referee.stall_every = float(flags.get("stall-every", "0"))
	_referee.stall_length = float(flags.get("stall-ms", "600")) / 1000.0
	if flags.has("match-seconds"):
		var ms := (_referee.match_settings as MatchSettings).duplicate() as MatchSettings
		ms.duration = float(flags["match-seconds"])
		_referee.match_settings = ms
	add_child(_referee)
	for i in 2:
		var e: Node = LOOPBACK_NET.new()
		e.user_id = "%s-id" % NAMES[i]
		e.username = NAMES[i]
		e.round_trip = _referee.latency * 2.0
		add_child(e)
		_ends.append(e)
	_referee.begin(_ends[0], _ends[1], Game.selected_location, randi())
	_add_match(0, Game.autopilot)
	if flags.has("friend-leaves"):
		get_tree().create_timer(float(flags["friend-leaves"])).timeout.connect(_ends[1].leave_match)
	if flags.has("drop-at"):
		get_tree().create_timer(float(flags["drop-at"])).timeout.connect(_referee.drop.bind(_ends[0]))
	if flags.has("friend-drops"):
		get_tree().create_timer(float(flags["friend-drops"])).timeout.connect(_referee.drop.bind(_ends[1]))
	var delay := float(flags.get("friend-delay", "0"))
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	_add_match(1, true)


## PC `i` (0 the host in the window, 1 the friend in a viewport of its own world).
func _add_match(i: int, ai: bool) -> void:
	var was := Game.autopilot
	Game.autopilot = ai  # read while the match sets up its pilots and gear check
	var m := (load(MATCH_SCENE) as PackedScene).instantiate() as OnlineMatch
	m.net = _ends[i]
	if i == 0:
		add_child(m)
	else:
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.size = get_viewport().get_visible_rect().size
		vp.audio_listener_enable_3d = false
		add_child(vp)
		vp.add_child(m)
		if Game.flags.has("friend-view"):
			_show_inset(vp)
	Game.autopilot = was


func _show_inset(vp: SubViewport) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var view := TextureRect.new()
	view.texture = vp.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	var size := Vector2(vp.size) * 0.3
	view.size = size
	view.position = get_viewport().get_visible_rect().size - size - Vector2(24, 24)
	layer.add_child(view)
	var frame := ReferenceRect.new()
	frame.border_color = Color(1, 1, 1, 0.8)
	frame.border_width = 2.0
	frame.editor_only = false
	frame.position = view.position
	frame.size = size
	layer.add_child(frame)
