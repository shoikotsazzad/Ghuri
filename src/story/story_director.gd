class_name StoryDirector
extends Node
## Runs the story chapter by chapter, one step at a time: it says a step's lines (the world
## waits while they're up), sets the task, waits until the player has really done it, and says
## something when it goes wrong. It drives the real systems through the StoryMatch (the walk,
## the gear check, the wind, the rival, the phases) and saves each chapter as it's finished.
## The story UI only reads what is here (line, choices, bark, task, card) and calls next_line,
## skip_lines, choose and close_card; this never calls the UI.

signal line_closed
signal card_closed
signal choice_made(index: int)
## Every physics frame of play (not while the world is paused).
signal _tick
## Emitted every drawn frame, after the camera's (the director is the match's last child).
signal _frame

## The steps each chapter uses, and what each needs in the script (the text test checks them
## all, so a missing line shows up there and not in the middle of the story).
const NEEDS := [
	{"call": ["lines", "task", "retry_lines"], "spot": ["lines"]},
	{"intro": ["lines"], "spine": ["lines", "task", "done_lines"], "bow": ["lines", "task", "done_lines"],
		"bridle": ["lines", "task", "done_lines"], "line": ["lines", "task", "done_lines"]},
	{"tail": ["lines", "choices", "retry_lines", "done_lines"], "start": ["lines", "task"], "card": ["lines"],
		"lull": ["lines", "task", "retry_lines", "done_lines"]},
	{"launch": ["lines", "task", "done_lines"], "line_out": ["lines", "task", "retry_lines", "done_lines"],
		"rival": ["lines", "task"], "fight": ["lines", "task", "barks", "retry_lines", "done_lines"]},
	{"fly_up": ["lines", "task", "done_lines"], "land": ["lines", "task", "barks", "retry_lines", "done_lines"],
		"pack": ["lines", "task", "done_lines"]},
]

var story: StoryMatch
var script_data: StoryScript
var settings: StorySettings
## The chapter running now (1 = the first; 0 before it starts).
var chapter := 0
## The step running now (tests read it).
var step_id := ""
## True while a line, a question or a card is up: the world is paused.
var blocking := false
## The line up now: {"speaker", "text"} (empty when none). line_serial counts the lines shown.
var line: Dictionary = {}
var line_serial := 0
## The options under the question up now (empty when none).
var choices := PackedStringArray()
## A remark made during play (the world goes on): {"speaker", "text"}; bark_serial counts them.
var bark: Dictionary = {}
var bark_serial := 0
## What to do now ("Hold {pull} to ..."); empty when there's nothing to do.
var task := ""
## How far along the task is ("12 / 30 m"); empty when it doesn't count up.
var task_progress := ""
## The card up now: {"kind": "title", "complete" or "end", "number", "title", "line"}.
var card: Dictionary = {}
var card_serial := 0
## The last chapter is done (the chapter list opens next).
var finished := false
## Tests: stay in the story scene after the last card (no chapter list).
var stay_at_end := false

## Skip was pressed: the rest of the step's lines go.
var _skip := false
## Step id -> the next of its retry lines to say.
var _retry_next: Dictionary = {}
## Lines lost to the rival in chapter 4 (the safety valve weakens his line).
var _losses := 0
## The player's kite crashed (chapter 5 sends Uncle to put it back up).
var _crashed := false
## ... in a nosedive (cranked too fast).
var _nosedived := false


## Start the story at chapter `first` (called once the match is ready).
func begin(first: int) -> void:
	script_data = StoryMatch.SCRIPT
	settings = StoryMatch.STORY
	story.kite_crashed.connect(_on_kite_crashed)
	story.player.nosedive_crashed.connect(_on_nosedive_crashed)
	_run(first)


func _physics_process(_delta: float) -> void:
	_tick.emit()


func _process(_delta: float) -> void:
	_frame.emit()


func _run(first: int) -> void:
	# A frame or two of play first, so the camera is on the boy before a card holds the game.
	await _frame
	await _frame
	var count := script_data.chapters.size()
	for n in range(first, count + 1):
		chapter = n
		Game.story_chapter = n  # a restart replays this chapter
		var ch := script_data.chapters[n - 1]
		await show_card({"kind": "title", "number": n, "title": ch.title, "line": ch.tagline})
		match n:
			1:
				await _home(ch)
			2:
				await _tie_it_right(ch)
			3:
				await _read_the_wind(ch)
			4:
				await _first_flight(ch)
			5:
				await _bring_it_home(ch)
		step_id = ""
		Profile.finish_story_chapter(n)
		if n < count:
			await show_card({"kind": "complete", "number": n, "title": ch.title,
				"line": "Next: %s" % script_data.chapters[n].title})
	finished = true
	Game.story_chapter = 1
	await show_card({"kind": "end", "number": count, "title": script_data.end_title, "line": script_data.end_line})
	if not stay_at_end:
		Game.open_story()


# --- Chapter 1: Home -------------------------------------------------------------

## The walk from home up to the roof: the boy walks only while pull is held.
func _home(ch: StoryChapter) -> void:
	var s := ch.step("call")
	step_id = s.id
	await say(s.lines)
	task = s.task
	var still := 0.0
	var moved := false
	var nudged := false
	while story.walk and not story.walk.done:
		await _tick
		if story.player.pull:
			still = 0.0
			moved = true
		else:
			still += get_physics_process_delta_time()
			if moved and not nudged and still >= settings.nudge_seconds:
				nudged = true
				remark(_retry_line(s))
	task = ""
	var spot := ch.step("spot")
	step_id = spot.id
	await say(spot.lines)


# --- Chapter 2: Tie It Right -------------------------------------------------------

## The gear check, one part at a time in the order they go on: Uncle explains it, the player
## fits it.
func _tie_it_right(ch: StoryChapter) -> void:
	await _until_gear_check()
	var intro := ch.step("intro")
	step_id = intro.id
	await say(intro.lines)
	for id: String in StoryMatch.GEAR_LESSONS:
		var s := ch.step(id)
		step_id = s.id
		await say(s.lines)
		story.teach_gear(id)
		await until(func() -> bool: return story.gear_given(0, id), s.task)
		await say(s.done_lines)


# --- Chapter 3: Read the Wind --------------------------------------------------------

## Pick the tail for today's wind, start, then wait out a lull and press when it's steady.
func _read_the_wind(ch: StoryChapter) -> void:
	await _until_gear_check()
	var t := ch.step("tail")
	step_id = t.id
	var right := StoryMatch.TAILS.find(story.right_tail())
	var lines := t.lines
	while true:
		var pick := await ask(lines, t.choices)
		if pick == right:
			break
		# Wrong: why, then the question again.
		var question := t.lines[t.lines.size() - 1] if not t.lines.is_empty() else ""
		lines = PackedStringArray([_retry_line(t, 0 if pick > right else 1), question])
	story.tail = StoryMatch.TAILS[right]
	story.give_gear("tail")
	await say(t.done_lines)
	var st := ch.step("start")
	step_id = st.id
	await say(st.lines)
	# The kite goes down with the line tied on, but the controls stay with the story until
	# the wind has been read.
	story.set_hands_free(false)
	story.allow_start()
	await until(func() -> bool: return story.phase != Match.Phase.PREP, st.task)
	var cs := ch.step("card")
	step_id = cs.id
	await say(cs.lines)
	# The lull: the wind drops, Uncle points it out; a press in it is too soon. Then the wind
	# rises and the press when it's steady ends the chapter.
	var lull := ch.step("lull")
	step_id = lull.id
	await _wind_to(settings.lull_gust, settings.wind_ramp_seconds)
	await say(lull.lines)
	task = lull.task
	var lull_left := settings.lull_seconds
	var was_down := story.player.pull
	while true:
		await _tick
		if lull_left > 0.0:
			lull_left -= get_physics_process_delta_time()
			if lull_left <= 0.0:
				_wind_to(1.0, settings.wind_ramp_seconds)  # rises while we go on watching
		var down := story.player.pull
		var pressed := down and not was_down
		was_down = down
		if pressed:
			if wind_steady():
				break
			remark(_retry_line(lull))
	task = ""
	await say(lull.done_lines)


## The wind reads "Steady" on the wind card.
func wind_steady() -> bool:
	return absf(story.wind.gust_factor() - 1.0) <= settings.steady_margin


# --- Chapter 4: First Flight, First Fight ---------------------------------------------

## The launch, line out to the target, the rival joins in, and one cut ends it.
func _first_flight(ch: StoryChapter) -> void:
	await _until_live()
	story.set_hands_free(false)
	await _wind_to(1.0, settings.wind_ramp_seconds)  # a steady wind for the first launch
	var l := ch.step("launch")
	step_id = l.id
	await say(l.lines)
	story.set_hands_free(true)
	await until(func() -> bool: return _kite_up(0.0, 3.0), l.task)
	await say(l.done_lines)
	# Line out, in the wind's own gusts again.
	var lo := ch.step("line_out")
	step_id = lo.id
	await say(lo.lines)
	_release_wind(settings.wind_release_seconds)
	var down_said := false
	while not _kite_up(settings.target_line, story.settings.launch_ready_height):
		if _kite_down():
			task = l.task
			task_progress = ""
			if not down_said:
				down_said = true
				remark(_retry_line(lo))
		else:
			down_said = false
			task = lo.task
			task_progress = "%d / %d m" % [floori(story.player.line_length), roundi(settings.target_line)]
		await _tick
	task = ""
	task_progress = ""
	await say(lo.done_lines)
	# The rival launches.
	var rv := ch.step("rival")
	step_id = rv.id
	await say(rv.lines)
	story.start_rival()
	var waited := 0.0
	task = rv.task
	while (not story.rival.is_kite_up(story.settings.launch_ready_line, story.settings.launch_ready_height)
			and waited < settings.rival_wait_limit):
		await _tick
		waited += get_physics_process_delta_time()
	task = ""
	# The fight: one cut ends it. Each line lost weakens his (rival_line_check).
	var f := ch.step("fight")
	step_id = f.id
	await say(f.lines)
	story.begin_fight()
	_losses = 0
	rival_line_check()
	var cuts_before := story.player_cuts
	var lost := story.rival_cuts
	var hooked_said := false
	var wear_said := false
	while story.player_cuts == cuts_before:
		var p := story.player
		var engaged := story.cuts.is_engaged(p)
		if engaged and not hooked_said and f.barks.size() > 0:
			hooked_said = true
			remark(f.barks[0])
		if engaged and not wear_said and f.barks.size() > 1 and CutManager.line_health(p) < 0.4:
			wear_said = true
			remark(f.barks[1])
		if story.rival_cuts > lost:
			lost = story.rival_cuts
			_losses += 1
			hooked_said = false
			wear_said = false
			remark(_retry_line(f))
		task = l.task if _kite_down() else f.task
		await _tick
	task = ""
	story.stop_rival()
	await say(f.done_lines)


## Weaken the rival's line to the safety valve's level for the lines you've lost (chapter 4).
func rival_line_check() -> void:
	if chapter != 4 or not story.rival.has_line():
		return
	var levels := settings.rival_health_after_losses
	if levels.is_empty():
		return
	var line_now := story.rival.line
	line_now.health = minf(line_now.health, levels[mini(_losses, levels.size() - 1)])


# --- Chapter 5: Bring It Home -----------------------------------------------------------

## Land the kite by reeling in without a nosedive (a crash: Uncle puts it back up and you
## go again), then wind it all in and pack it away.
func _bring_it_home(ch: StoryChapter) -> void:
	await _until_live()
	story.set_hands_free(true)
	var fu := ch.step("fly_up")
	var land := ch.step("land")
	var pk := ch.step("pack")
	if _kite_down() or not _kite_up(0.0, settings.land_from_height):
		await _uncle_flies(fu, true)
	step_id = land.id
	await say(land.lines)
	_crashed = false
	_nosedived = false
	story.set_landing_aid(true)
	var fast_said := false
	while true:
		task = land.task
		await _tick
		var p := story.player
		if _crashed:
			# A nosedive (cranked too fast) or just down too hard.
			remark(_retry_line(land, 0 if _nosedived else 1))
			_crashed = false
			_nosedived = false
			task = ""
			await until(func() -> bool: return story.respawn_in(p) < 0.0 and p.has_kite())
			await _uncle_flies(fu, false)
			_crashed = false
			step_id = land.id
			continue
		if p.kite_state == Flyer.KiteState.GROUNDED or p.kite_state == Flyer.KiteState.HELD:
			break
		if p.warning == Flyer.Warning.REEL_TOO_FAST and not fast_said and land.barks.size() > 0:
			fast_said = true
			remark(land.barks[0])
	story.set_landing_aid(false)
	task = ""
	await say(land.done_lines)
	step_id = pk.id
	await say(pk.lines)
	task = pk.task
	while story.player.kite_state != Flyer.KiteState.PACKED:
		var p := story.player
		# Hauled in to the feet with reel held: it's wound in and stowed.
		if not p.packing and p.reel and (p.kite_in_reach() or p.kite_state == Flyer.KiteState.HELD):
			p.start_pack_up()
		await _tick
	task = ""
	await say(pk.done_lines)


## Uncle flies the kite up to the target line (the AI on your kite), then hands it over.
func _uncle_flies(s: StoryStep, talk: bool) -> void:
	step_id = s.id
	if talk:
		await say(s.lines)
	story.uncle_flies()
	await until(func() -> bool: return _kite_up(settings.target_line, settings.hand_over_height), s.task)
	story.hand_over()
	await say(s.done_lines)


func _on_kite_crashed(flyer: Flyer) -> void:
	if flyer == story.player:
		_crashed = true


func _on_nosedive_crashed(flyer: Flyer) -> void:
	if flyer == story.player:
		_nosedived = true


# --- Saying things ------------------------------------------------------------------

## Say these lines one after another; the world waits while they're up. Skip drops the rest.
func say(lines: PackedStringArray) -> void:
	if lines.is_empty():
		return
	_hold(true)
	_skip = false
	for l in lines:
		_show_line(l)
		await line_closed
		if _skip:
			break
	line = {}
	_skip = false
	_hold(false)


## Ask: say the lines, the last one with the options under it. Returns the option picked.
func ask(lines: PackedStringArray, options: PackedStringArray) -> int:
	if lines.size() > 1:
		await say(lines.slice(0, lines.size() - 1))
	_hold(true)
	_show_line(lines[lines.size() - 1] if not lines.is_empty() else "")
	choices = options
	var pick: int = await choice_made
	choices = PackedStringArray()
	line = {}
	_hold(false)
	return pick


## A remark during play: shown for a moment while the world goes on.
func remark(l: String) -> void:
	if l == "":
		return
	var parts := StoryScript.split_line(l)
	bark = {"speaker": parts[0], "text": parts[1]}
	bark_serial += 1


## Show a card (a chapter's title, "chapter complete", the end); the world waits.
func show_card(c: Dictionary) -> void:
	_hold(true)
	card = c
	card_serial += 1
	await card_closed
	card = {}
	_hold(false)


## Wait until `done` is true, with `task_text` on the task plate.
func until(done: Callable, task_text := "") -> void:
	task = task_text
	while not done.call():
		await _tick
	task = ""
	task_progress = ""


## The numbers lines and tasks can name: {target_line}, {start_line}, {wind}, {tail}.
func values() -> Dictionary:
	var speed := story.wind.base_speed() if story.wind and story.wind.settings else 0.0
	return {
		"target_line": str(roundi(settings.target_line)),
		"start_line": str(roundi(story.player.line_settings.start_length)),
		"wind": "%.1f" % speed,
		"tail": "%s tail" % (story.tail if story.tail != "" else story.right_tail()),
	}


# --- Called by the story UI ------------------------------------------------------------

## The line up now has been read.
func next_line() -> void:
	if not line.is_empty() and choices.is_empty():
		line_closed.emit()


## Skip the rest of this step's lines (never a question or a task).
func skip_lines() -> void:
	if not line.is_empty() and choices.is_empty():
		_skip = true
		line_closed.emit()


## Option `index` of the question up now was picked.
func choose(index: int) -> void:
	if not choices.is_empty():
		choice_made.emit(clampi(index, 0, choices.size() - 1))


## The card up now goes.
func close_card() -> void:
	if not card.is_empty():
		card_closed.emit()


# --- Helpers ---------------------------------------------------------------------------

func _show_line(l: String) -> void:
	var parts := StoryScript.split_line(l)
	line = {"speaker": parts[0], "text": parts[1]}
	line_serial += 1
	bark = {}


## Hold the world still (a line, a question or a card is up) or let it go on.
func _hold(on: bool) -> void:
	blocking = on
	get_tree().paused = on or story.menu_open
	if not on:
		story.hold_off_input()


## The next of this step's retry lines (or line `which`).
func _retry_line(s: StoryStep, which := -1) -> String:
	if s.retry_lines.is_empty():
		return ""
	if which >= 0:
		return s.retry_lines[mini(which, s.retry_lines.size() - 1)]
	var i := int(_retry_next.get(s.id, 0))
	_retry_next[s.id] = i + 1
	return s.retry_lines[i % s.retry_lines.size()]


func _until_gear_check() -> void:
	while not (story.phase == Match.Phase.PREP and story.prep == Match.Prep.GEAR):
		await _tick


func _until_live() -> void:
	while story.phase == Match.Phase.PREP:
		await _tick


## The player's kite is up: this much line out and this high above the hand, and not waiting
## to be replaced.
func _kite_up(min_line: float, min_height: float) -> bool:
	return story.player.is_kite_up(min_line, min_height) and story.respawn_in(story.player) < 0.0


## The player has no kite flying (on the ground, or crashed and waiting for a new one).
func _kite_down() -> bool:
	var p := story.player
	return not p.has_kite_in_air() or story.respawn_in(p) >= 0.0


## Take the wind's gusts in hand (from wherever they are now) and move them to `value` over
## `seconds`: 1 = steady, below 1 a lull.
func _wind_to(value: float, seconds: float) -> void:
	var w := story.wind
	var from := w.gust_factor()
	w.gust_hold_value = from
	w.gust_hold = 1.0
	var t := 0.0
	while t < seconds:
		await _tick
		t += get_physics_process_delta_time()
		w.gust_hold_value = lerpf(from, value, smoothstep(0.0, 1.0, t / seconds))
	w.gust_hold_value = value


## Let go of the wind over `seconds`: back to its own gusts.
func _release_wind(seconds: float) -> void:
	var w := story.wind
	var from := w.gust_hold
	var t := 0.0
	while t < seconds and w.gust_hold > 0.0:
		await _tick
		t += get_physics_process_delta_time()
		w.gust_hold = lerpf(from, 0.0, t / seconds)
	w.gust_hold = 0.0
