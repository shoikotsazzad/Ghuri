extends Node
## The background music (autoload "Music"). It looks at the scene that's on and picks the track:
## the menu track in the menus and on the result screen, the calm one in the story, on the walk
## and in the gear check, and none during a fight. It fades between them, and goes quieter
## while a story line is up. It only reads the game. Tracks and levels: tuning/audio.tres;
## every track is credited in docs/credits.md.

const SETTINGS: AudioSettings = preload("res://tuning/audio.tres")
const CHECK_SECONDS := 0.2

enum Mood { NONE, MENU, CALM }

var mood := Mood.NONE

## One player per track; a mood's track fades up and the rest fade down.
var _players: Dictionary = {}
var _gains: Dictionary = {}
var _duck := 0.0
var _talking := false
var _check_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for m: Mood in [Mood.MENU, Mood.CALM]:
		var stream := SETTINGS.menu_music if m == Mood.MENU else SETTINGS.calm_music
		if stream == null:
			continue
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.bus = &"Music"
		add_child(p)
		_players[m] = p
		_gains[m] = 0.0


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		mood = mood_for(get_tree().current_scene)
	_duck = move_toward(_duck, SETTINGS.talk_duck_db if _talking else 0.0, SETTINGS.talk_duck_db * delta / 0.4)
	# Headless runs have no audio device.
	if DisplayServer.get_name() == "headless":
		return
	for m: Mood in _players:
		var p: AudioStreamPlayer = _players[m]
		var g: float = move_toward(_gains[m], 1.0 if m == mood else 0.0, delta / SETTINGS.music_fade)
		_gains[m] = g
		if g > 0.0:
			if not p.playing:
				p.play()
			var level := SETTINGS.menu_music_db if m == Mood.MENU else SETTINGS.calm_music_db
			p.volume_db = level + linear_to_db(g * g) - _duck
		elif p.playing:
			p.stop()


## The mood of this scene right now.
func mood_for(scene: Node) -> Mood:
	_talking = false
	if scene == null:
		return mood  # between scenes: play on
	var m := scene as Match
	if m == null:
		return Mood.MENU
	if m is StoryMatch:
		var d := (m as StoryMatch).director
		_talking = d != null and d.blocking
		return Mood.CALM
	match m.phase:
		Match.Phase.PREP:
			return Mood.CALM
		Match.Phase.FINISHED:
			return Mood.MENU
	return Mood.NONE if SETTINGS.quiet_fight else Mood.CALM


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _players.values():
		p.stop()
