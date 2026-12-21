class_name Ambience
extends Node
## What a location sounds like: looping layers of wind, birds and people far off, picked from
## tuning/audio.tres for the place and the festival going on. The wind layers follow the
## gusts. During a festival the roofs cheer when a kite is cut and clap for a win. A child of
## the Match, which it only reads.

const SETTINGS: AudioSettings = preload("res://tuning/audio.tres")

## The layers playing: {"layer", "players" (two, overlapping at the loop), "live" (0 or 1)}.
var _tracks: Array[Dictionary] = []
var _festive := false
var _gain := 0.0
var _gust_db := 0.0
var _shots: Array[AudioStreamPlayer] = []


func _ready() -> void:
	name = "Ambience"
	# The wind blows on while a story line or the pause menu holds the game.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_festive = Festivals.current != null
	for layer in layers_for(Game.selected_location, Festivals.current):
		var players: Array[AudioStreamPlayer] = []
		for i in 2:
			players.append(_player(layer.stream, &"Crowd" if layer.is_crowd else &"Ambience"))
		_tracks.append({"layer": layer, "players": players, "live": 0})
	var game := get_parent() as Match
	if game and _festive:
		game.scored.connect(func(_a: Flyer, _v: Flyer) -> void: _shout(SETTINGS.cheer, SETTINGS.cheer_db))
		game.phase_changed.connect(_on_phase.bind(game))


## The layers heard at this place while `event` (or no festival) is on.
static func layers_for(location_id: String, event: FestivalEvent) -> Array[AmbienceLayer]:
	var out: Array[AmbienceLayer] = []
	for layer in (SETTINGS.field if location_id == "field" else SETTINGS.rooftop):
		if layer and layer.stream and layer.plays_during(event):
			out.append(layer)
	return out


func _player(stream: AudioStream, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	add_child(p)
	return p


func _process(delta: float) -> void:
	# Headless runs have no audio device.
	if DisplayServer.get_name() == "headless":
		return
	_gain = move_toward(_gain, 1.0, delta / SETTINGS.ambience_fade)
	var gust := Wind.current.gust_factor() if Wind.current else 1.0
	_gust_db = lerpf(_gust_db, SETTINGS.gust_db * log(maxf(gust, 0.2)) / log(2.0), 1.0 - exp(-2.0 * delta))
	for t in _tracks:
		_step(t)


## Loop a layer without a seam: near the end the other player starts and they cross over.
func _step(t: Dictionary) -> void:
	var layer: AmbienceLayer = t["layer"]
	# A long frame can jump the end of the loop: the other player already carries on.
	if not t["players"][t["live"]].playing and t["players"][1 - int(t["live"])].playing:
		t["live"] = 1 - int(t["live"])
	var live: AudioStreamPlayer = t["players"][t["live"]]
	var other: AudioStreamPlayer = t["players"][1 - int(t["live"])]
	if not live.playing:
		live.play(randf() * layer.stream.get_length() * 0.5)  # not the same second every match
	var length := layer.stream.get_length()
	var overlap := minf(SETTINGS.loop_overlap, length * 0.3)
	var left := length - live.get_playback_position()
	var db := layer.volume_db + (layer.festival_db if _festive else 0.0) + (_gust_db if layer.is_wind else 0.0)
	db += linear_to_db(maxf(_gain * _gain, 0.0001))
	if left < overlap:
		var x := clampf(1.0 - left / overlap, 0.0, 1.0)
		if not other.playing:
			other.play()
		live.volume_db = db + linear_to_db(maxf(cos(x * PI * 0.5), 0.0001))
		other.volume_db = db + linear_to_db(maxf(sin(x * PI * 0.5), 0.0001))
		if left < 0.05:
			live.stop()
			t["live"] = 1 - int(t["live"])
	else:
		live.volume_db = db


func _on_phase(phase: Match.Phase, game: Match) -> void:
	if phase == Match.Phase.FINISHED and game.result in [Match.Result.PLAYER_WIN, Match.Result.RIVAL_WIN]:
		_shout(SETTINGS.applause, SETTINGS.applause_db)


## A cheer or applause from the roofs around, once.
func _shout(stream: AudioStream, db: float) -> void:
	if stream == null or DisplayServer.get_name() == "headless":
		return
	var p := _player(stream, &"Crowd")
	p.volume_db = db
	_shots.append(p)
	p.finished.connect(func() -> void:
		_shots.erase(p)
		p.queue_free())
	p.play()


func _exit_tree() -> void:
	# Stop before the tree goes away, so no playback outlives its player.
	for t in _tracks:
		for p: AudioStreamPlayer in t["players"]:
			p.stop()
	for p in _shots:
		p.stop()
