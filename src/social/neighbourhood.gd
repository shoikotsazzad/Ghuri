class_name Neighbourhood
extends Node3D
## The people round the fight: neighbours on the roofs near the player's (the rooftop) or two
## spectators at the edge of the ground (the field), one Npc per marker under the location's
## Social/People (metadata: "model", "tint", "teases"). They side with the player (Player 1 in
## a two-player match):
##   - the player's side cuts a kite, or wins: everyone cheers, one of them says a cheer line;
##   - the player loses a kite (a cut, or a crash in the fight), or the match: the teasers tease
##     and the rest sulk, one of them says a tease or a kind line;
##   - the player's line is crossed and losing: a teaser taunts.
## Lines come from SocialSettings' pools (LineBag: none twice until all are said), at least
## bubble_gap seconds apart. Drawing only: the match never reads it. Added by the Match
## (Match.has_neighbours()).

const SETTINGS: SocialSettings = preload("res://tuning/social.tres")

var settings: SocialSettings
var people: Array[Npc] = []
## Npc -> true for those who tease (never the field's spectators: their markers say so).
var teasers: Dictionary = {}
var bubbles: SpeechBubbles
## Seconds since the last bubble.
var since_bubble := INF
var _match: Match
var _bags: Dictionary = {}
var _face_left := 0.0
var _taunted := false
var _rng := RandomNumberGenerator.new()


## People at the location's Social/People markers, reacting to match `m`.
func setup(m: Match, location: Node3D) -> void:
	_match = m
	if settings == null:
		settings = SETTINGS
	var seed_value := int(Game.flags.get("seed", "0"))
	if seed_value != 0:
		_rng.seed = seed_value
	_bags = {"cheer": LineBag.new(settings.cheer_lines, seed_value), "tease": LineBag.new(settings.tease_lines, seed_value + 1),
		"loss": LineBag.new(settings.loss_lines, seed_value + 2)}
	bubbles = SpeechBubbles.new()
	bubbles.name = "SpeechBubbles"
	bubbles.lift = settings.bubble_lift
	add_child(bubbles)
	bubbles.add_blockers(location)
	var spots := location.get_node_or_null("Social/People")
	if not settings.enabled or spots == null:
		return
	for marker in spots.get_children():
		if not marker is Node3D or people.size() >= settings.max_people:
			continue
		var npc := Npc.make(String(marker.get_meta("model", "helper_boy")), true)
		npc.name = String(marker.name)
		npc.body.outfit_tint = marker.get_meta("tint", Color.WHITE)
		add_child(npc)
		npc.global_transform = (marker as Node3D).global_transform
		people.append(npc)
		if bool(marker.get_meta("teases", false)):
			teasers[npc] = true
	m.scored.connect(_on_scored)
	m.kite_crashed.connect(_on_crashed)
	m.phase_changed.connect(_on_phase)


func _process(delta: float) -> void:
	since_bubble += delta
	if _match == null or people.is_empty():
		return
	_face_left -= delta
	if _face_left <= 0.0:
		_face_left = settings.face_every
		var look := _match.player.kite_position() if _match.player.has_kite_in_air() else _match.player.global_position
		for p in people:
			p.face(look)
	# Lines crossed and yours losing: a teaser taunts (once a hook).
	var p1 := _match.player
	var hooked := _match.phase == Match.Phase.PLAYING and _match.cuts.is_engaged(p1)
	if not hooked:
		_taunted = false
	elif not _taunted and p1.has_line() and p1.line.health < settings.trouble_health:
		_taunted = true
		_speak("tease", true)


## Everyone cheers (the player's side cut a kite or won).
func cheer() -> void:
	for p in people:
		_react_later(p, "cheer")
	_speak("cheer", false)


## The player lost a kite (or the match): teasers tease, the rest sulk.
func commiserate() -> void:
	for p in people:
		_react_later(p, "tease" if teasers.has(p) else "sad")
	var teaser_speaks := not teasers.is_empty() and _rng.randf() < 0.5
	if not (teaser_speaks and _speak("tease", true)):
		_speak("loss", false)


func _on_scored(attacker: Flyer, victim: Flyer) -> void:
	if attacker == _match.player:
		cheer()
	elif victim == _match.player:
		commiserate()


func _on_crashed(flyer: Flyer) -> void:
	if flyer == _match.player and _match.phase == Match.Phase.PLAYING:
		commiserate()


func _on_phase(phase: Match.Phase) -> void:
	if phase != Match.Phase.FINISHED:
		return
	match _match.result:
		Match.Result.PLAYER_WIN:
			cheer()
		Match.Result.RIVAL_WIN:
			commiserate()


func _react_later(p: Npc, mood: String) -> void:
	var wait := _rng.randf_range(0.0, settings.reaction_stagger)
	get_tree().create_timer(wait, false).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.react(mood, settings.reaction_seconds))


## One person says a line from `pool` ("cheer", "tease", "loss"), if the last bubble was long
## enough ago: someone on screen (a teaser for "tease"). False when nothing was said.
func _speak(pool: String, teaser: bool) -> bool:
	if since_bubble < settings.bubble_gap:
		return false
	var who: Array[Npc] = []
	for p in people:
		if (not teaser or teasers.has(p)) and bubbles.on_screen(p):
			who.append(p)
	if who.is_empty():
		return false
	var text := (_bags[pool] as LineBag).next()
	if text == "":
		return false
	bubbles.say(who[_rng.randi_range(0, who.size() - 1)], text, settings.bubble_seconds)
	since_bubble = 0.0
	return true
