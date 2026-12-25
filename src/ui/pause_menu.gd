class_name PauseMenu
extends CanvasLayer
## Pause menu: Esc during a match pauses the game (clock, kites and physics all stop) and
## shows Resume, Restart Match, Kite Select, Main Menu and Quit. Esc again resumes.
## Online the world can't stop (the friend flies on): the menu opens over the live match with
## Resume, Leave Match and Quit, and your hands come off the line while it is open.
## In the story it offers Restart Chapter and Chapters (the chapter list), and closing it over
## a story line leaves the world paused until the line is read. In a safety mission: Retry
## Mission and Missions.
## Menu code only: it finds the match it belongs to, only reads it (and tells it the menu is
## open or shut), and pauses the tree.
## After the result it stays shut (the result screen has its own buttons).
## A gamepad coming unplugged lets go of everything it held and opens the menu, with a note
## until it is back.

## Seconds after opening before the buttons take the keyboard: a pull (Space or Enter, also
## the menu's accept key) pressed as the menu opens, say by the other player, isn't taken as
## Resume.
@export var focus_delay := 0.5

var game: Match
## The gamepads unplugged since the menu opened (device ids), for the note.
var lost_pads: Array[int] = []

@onready var _root: Control = %Root
@onready var _resume: Button = %ResumeButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.visible = false
	game = get_parent() as Match
	_resume.pressed.connect(resume)
	%RestartButton.pressed.connect(Game.restart_match)
	%KiteButton.pressed.connect(_change_kite)
	%MenuButton.pressed.connect(Game.go_to_menu)
	%QuitButton.pressed.connect(get_tree().quit)
	%Hint.text = "%s TO RESUME" % Hud._keys("menu", 1).to_upper()
	if game and game.is_story():
		(%RestartButton as Button).text = "Restart Chapter"
		(%KiteButton as Button).text = "Chapters"
	if game and game.is_mission():
		(%RestartButton as Button).text = "Retry Mission"
		(%KiteButton as Button).text = "Missions"
	if game and game.is_online():
		%RestartButton.visible = false
		%KiteButton.visible = false
		var leave := %MenuButton as Button
		leave.text = "Leave Match"
		leave.pressed.disconnect(Game.go_to_menu)
		leave.pressed.connect(Game.open_online)
	Input.joy_connection_changed.connect(_on_pad_changed)
	if Game.flags.has("pause-at"):  # dev: screenshots
		get_tree().create_timer(float(Game.flags["pause-at"])).timeout.connect(open)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("menu"):
		return
	if is_open():
		resume()
	elif can_pause():
		open()
	else:
		return
	get_viewport().set_input_as_handled()


## The kite shop, or in a local two-player match the setup screen where both players pick;
## in the story, the chapter list.
func _change_kite() -> void:
	if game and game.is_story():
		Game.open_story()
	elif game and game.is_mission():
		Game.open_safety()
	elif game and game.is_two_player():
		Game.open_local_setup()
	else:
		Game.open_kite_select(true)


## A pad unplugged mid-match: whatever it held (pull, steer, reel) is let go, and the match
## pauses so nobody's kite flies on without them. Plugged back in, the note says so.
func _on_pad_changed(device: int, connected: bool) -> void:
	if connected:
		lost_pads.erase(device)
	else:
		if not lost_pads.has(device):
			lost_pads.append(device)
		for action in InputMap.get_actions():
			if Input.is_action_pressed(action):
				Input.action_release(action)
		if not is_open() and can_pause() and not Game.no_players():
			open()
	if is_open():
		%Info.text = _info()


func is_open() -> bool:
	return _root.visible


func can_pause() -> bool:
	return game != null and game.phase != Match.Phase.FINISHED


func open() -> void:
	if is_open() or not can_pause():
		return
	game.set_menu_open(true)
	if not game.is_online():
		get_tree().paused = true
	_root.visible = true
	%Info.text = _info()
	_focus_later(_resume)


func resume() -> void:
	_root.visible = false
	lost_pads.clear()
	if game == null:
		get_tree().paused = false
		return
	game.set_menu_open(false)
	if not game.is_online():
		get_tree().paused = game.holds_pause()


func _info() -> String:
	var pads := ""
	for d in lost_pads:
		pads += "Gamepad %d disconnected - plug it back in, then Resume\n" % (d + 1)
	return pads + _match_info()


func _match_info() -> String:
	var own := game.menu_info()
	if own != "":
		return own
	var score := "You %d - %d %s" % [game.player_cuts, game.rival_cuts,
		game.rival_title() if game.is_online() else "Rival"]
	if game.is_two_player():
		score = "Player 1  %d - %d  Player 2" % [game.player_cuts, game.rival_cuts]
	match game.phase:
		Match.Phase.PREP:
			var doing := "Walking to the spot" if game.prep == Match.Prep.WALK else "Gear check"
			return "%s  ·  %s" % [doing, Game.location_display_name()]
		Match.Phase.LAUNCH:
			return "Launching  ·  %s  ·  %s" % [Game.location_display_name(), score]
		Match.Phase.COUNTDOWN:
			return "Getting ready  ·  %s" % score
	var t := ceili(game.time_left)
	return "%d:%02d left  ·  %s" % [t / 60, t % 60, score]


## Give `c` the keyboard focus after focus_delay (nothing has it until then).
func _focus_later(c: Control) -> void:
	get_viewport().gui_release_focus()
	get_tree().create_timer(focus_delay, true).timeout.connect(func() -> void:
		if _root.visible and is_instance_valid(c) and get_viewport().gui_get_focus_owner() == null:
			c.grab_focus())
