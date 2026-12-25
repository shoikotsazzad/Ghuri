class_name Match
extends Node3D
## One kite fight. Loads the selected location, places both flyers, wires up
## wind, cutting, the AI rival and the camera, and runs the match:
##   PREP       before the match (from the menu): the walk to the spot carrying the kite and
##              spool, then the gear check (controls off). The gear check screen calls
##              begin_launch() once every item is checked. Restarts skip it.
##   LAUNCH     kites start on the ground; both flyers launch (clock stopped, no cutting)
##   COUNTDOWN  both kites are up; 3, 2, 1 (no cutting)
##   PLAYING    a timed fight (the clock keeps running through cuts and respawns)
##   FINISHED   the result; both flyers land their kites and pack up
## The HUD only reads this; it never drives it. A local two-player match (LocalMatch) and an
## online match (OnlineMatch) extend this and override the hooks below: where the flyers stand
## (_place_flyers), who flies each kite (_setup_pilots), which kites and spools they fly
## (_setup_gear), the people playing (human_players) and what moves the phases on
## (_advance_phase).

signal phase_changed(phase: Phase)
## A line was cut: `attacker` scores.
signal scored(attacker: Flyer, victim: Flyer)
## A kite hit the ground or a roof (no score, just lost time).
signal kite_crashed(flyer: Flyer)
## A flyer got a new kite (on the ground) after a cut or a crash.
signal kite_relaunched(flyer: Flyer)
## Both flyers have packed their kites away after the match.
signal packed_up
## PREP moved on from the walk to the gear check.
signal prep_changed(stage: Prep)
## The launch was refused: a kite isn't put together right (`message` says what, in plain words).
signal launch_blocked(message: String)

enum Phase { PREP, LAUNCH, COUNTDOWN, PLAYING, FINISHED }
## The two parts of PREP.
enum Prep { WALK, GEAR }
enum Result { NONE, PLAYER_WIN, RIVAL_WIN, DRAW }

const AI_RIVAL := preload("res://tuning/ai_rival.tres")
const CHASE := preload("res://tuning/chase.tres")

@export var settings: MatchSettings
## The walk to the spot and the gear check.
@export var prep_settings: PrepSettings
## Chasing a cut kite (people playing; the AI keeps its respawn). Empty: tuning/chase.tres.
@export var chase_settings: ChaseSettings

@onready var wind: Wind = $Wind
@onready var camera: CameraRig = $CameraRig
@onready var player: Flyer = $Player
@onready var rival: Flyer = $Rival
@onready var cuts: CutManager = $CutManager

var location: Location
var phase := Phase.LAUNCH
## During PREP: walking to the spot, or the gear check.
var prep := Prep.GEAR
## The walk to the spot (during PREP's walk; null without one).
var walk: IntroWalk
## Seconds spent in the current phase (game time).
var phase_time := 0.0
## Match clock, s.
var time_left := 0.0
var player_cuts := 0
var rival_cuts := 0
var result := Result.NONE
## Flyer -> game time at which it gets a new kite (while waiting for one).
var respawn_at: Dictionary = {}
## True once both flyers have packed up after the match.
var all_packed := false
## True once the fight began (an online match can end before it: a friend left in the gear check).
var fight_started := false
## Seconds the player's kite was up during the fight (for the result screen and XP).
var player_air_time := 0.0
## Seconds the rival's kite was up during the fight (player 2's XP in a local match).
var rival_air_time := 0.0
## The kite the player flies this match.
var player_kite: KiteType
## The kite the rival flies (player 2's in a local match).
var rival_kite: KiteType
## Lines the player lost too soon after their kite went up, under their spool's
## early-snap rule (an XP penalty on the result screen).
var player_early_snaps := 0
## The same for the rival (player 2 in a local match).
var rival_early_snaps := 0
## Why the match ended early with no result (online: the friend left, the link dropped);
## empty for a match that ended normally.
var end_reason := ""
var _clock := 0.0
## Flyer -> game time its current kite went up.
var _up_since: Dictionary = {}
## Game time the fight began (lines can't be cut before it).
var _fight_start := 0.0
## The weather and kite season (clear or cloudy; the HUD reads its warnings).
var weather: Weather
## Flyer -> the KiteChase of their cut kite, while it runs.
var chases: Dictionary = {}
## Flyer -> recovery times this match (seconds from the cut to the kite back in hand).
var recoveries: Dictionary = {}
## Flyer -> the longest one kite of theirs stayed up in the fight, s (the rivalry board).
var longest_flight: Dictionary = {}
## Flyer -> how long their kite has been up without a break in the fight, s.
var _flight_run: Dictionary = {}
## The neighbours on the roofs round (or the field's spectators), or null (Neighbourhood).
var neighbourhood: Neighbourhood


func _ready() -> void:
	if Game.flags.has("match-seconds"):  # dev: a shorter match (to watch the pack-up)
		settings = settings.duplicate()
		settings.duration = float(Game.flags["match-seconds"])
	if chase_settings == null:
		chase_settings = CHASE
	var scene := load(Game.location_scene_path()) as PackedScene
	location = scene.instantiate() as Location
	add_child(location)
	move_child(location, 0)
	Festivals.dress(location, Game.selected_location)
	add_child(Ambience.new())
	if location.wind_settings:
		wind.apply_settings(_wind_for(location.wind_settings))
	weather = Weather.new()
	add_child(weather)
	weather.setup(location, Game.selected_location, wind, Weather.pick(not uses_weather()), uses_weather())
	if has_neighbours():
		neighbourhood = Neighbourhood.new()
		neighbourhood.name = "Neighbourhood"
		add_child(neighbourhood)
	_place_flyers()
	for f: Flyer in [player, rival]:
		f.face_downwind()
		# A nosedive crash last match leaves the kite handling worse this match.
		f.handling = 1.0 - Game.take_penalty(penalty_key(f))
		if Game.flags.has("helper-launch"):
			f.use_helper = true
		f.nosedive_crashed.connect(_on_nosedive_crashed)
		f.kite_packed.connect(_on_kite_packed)
		f.kite_launched.connect(_on_kite_launched)
	_setup_gear()
	# Each helper walks out on the side away from the other flyer.
	player.keep_helper_clear_of(rival.global_position)
	rival.keep_helper_clear_of(player.global_position)
	_setup_pilots()
	if neighbourhood:
		neighbourhood.setup(self, location)
	if Game.flags.has("dev-input"):
		player.add_child(DevInput.new())  # dev: hold actions at set times (screenshots)
	player.kite_crashed.connect(_on_kite_crashed)
	rival.kite_crashed.connect(_on_kite_crashed)
	cuts.register(player)
	cuts.register(rival)
	cuts.line_cut.connect(_on_line_cut)
	time_left = settings.duration
	camera.setup(player, rival, self)
	_warm_up.call_deferred()
	var before := _take_prep()
	if before == Game.Prep.NONE:
		_ground_kites()
		_set_phase(Phase.LAUNCH)
	else:
		_begin_prep(before == Game.Prep.FULL and can_walk_in())
	if Game.flags.has("debug-cut"):
		get_tree().create_timer(float(Game.flags["debug-cut"])).timeout.connect(
			func() -> void: cuts.debug_cut(rival, player))
	if Game.flags.has("debug-cut-player"):  # dev: the player's line (to watch a chase)
		get_tree().create_timer(float(Game.flags["debug-cut-player"])).timeout.connect(
			func() -> void: cuts.debug_cut(player, rival))


## Effects drawn for the first time stall a frame while their shader is built: show them
## once at the start, in front of the camera, so the first cut doesn't stall.
func _warm_up() -> void:
	if is_instance_valid(camera):
		cuts.warm_up(camera.global_position - camera.global_basis.z * 4.0)


## What comes before the match (Game's choice): the walk and the gear check, the gear check
## only, or neither.
func _take_prep() -> Game.Prep:
	return Game.take_prep()


## The wind this match flies on, from the location's own (a safety mission turns it toward
## its hazard).
func _wind_for(base: WindSettings) -> WindSettings:
	return base


## Where the flyers stand: the player at the location's player spot, the rival at its rival
## spot.
func _place_flyers() -> void:
	player.global_transform = location.player_spot.global_transform
	rival.global_transform = location.rival_spot.global_transform


## Which kites and spools are flown: the player's chosen kite and spool, and the rival's
## starter spool (the rival keeps its own kite colours from the scene).
func _setup_gear() -> void:
	_apply_kite(player, Game.player_kite())
	player.spool_type = Game.player_spool()
	rival.spool_type = Profile.SPOOLS.starter()


## Who flies each kite: the player's own keys (or the AI with --autopilot), and the AI rival.
func _setup_pilots() -> void:
	if Game.autopilot:
		_add_ai(player, rival)  # --autopilot: the AI flies the player's kite too
	else:
		_add_input(player, "")
	_add_ai(rival, player)


## True for a local two-player match.
func is_two_player() -> bool:
	return false


## Whether a match started from the menu walks to the spot first (when the location has a walk).
func can_walk_in() -> bool:
	return true


## True for an online match against a friend on another PC (no pausing the world, no
## restart).
func is_online() -> bool:
	return false


## Whether the restart key starts the match again.
func can_restart() -> bool:
	return true


## Who the rival is, in words ("the rival", or an online friend's name).
func rival_title() -> String:
	return "the rival"


## The link to the other PC for the HUD's connection chip: {"state": 0 good, 1 slow, 2 lost,
## "ping_ms": int}. Empty when there is no other PC.
func connection() -> Dictionary:
	return {}


## The pause menu opened or closed over a match that can't pause (online).
func set_menu_open(_open: bool) -> void:
	pass


## What the gear check says after you are ready while the match waits for someone else
## (online: your friend). Empty when nothing is waited for.
func waiting_text() -> String:
	return ""


## Whether this match draws its weather and feels kite season's wind. The story and online
## matches always fly in clear weather on the location's own wind (online, both PCs must share
## one wind).
func uses_weather() -> bool:
	return not is_story() and not is_online() and not is_mission()


## Whether this flyer chases their kite when it is cut (instead of a new kite after the
## respawn delay): people playing, outside the story and online play. The AI keeps its
## respawn. --chase makes autopilot runs chase too (screenshots, tests).
func can_chase(flyer: Flyer) -> bool:
	if chase_settings == null or not chase_settings.enabled or is_story() or is_online():
		return false
	if Game.flags.has("chase") and (flyer == player or is_two_player()):
		return true
	return flyer.get_node_or_null("PlayerInput") != null


## The chase this flyer is on, or null.
func chase_of(flyer: Flyer) -> KiteChase:
	var c: KiteChase = chases.get(flyer)
	return c if is_instance_valid(c) and c.stage != KiteChase.Stage.DONE else null


## This flyer's fastest recovery this match, s (-1: none).
func best_recovery(flyer: Flyer) -> float:
	var best := -1.0
	for t: float in recoveries.get(flyer, []):
		if best < 0.0 or t < best:
			best = t
	return best


## True for the story (StoryMatch): its director runs the steps, there is no clock and no
## score to win.
func is_story() -> bool:
	return false


## Whether people stand round the fight and react to it (the neighbours on the roofs, the
## field's spectators): not in the story (it has its own uncle) or a safety mission (it brings
## its own people).
func has_neighbours() -> bool:
	return not is_story() and not is_mission() and not Game.flags.has("no-neighbours")


## True for a kite-safety mission (SafetyMatch): one flyer, no rival, no clock or score; the
## mission's rule ends it.
func is_mission() -> bool:
	return false


## Whether the player's pull key may skip the walk to the spot (the story walks while it's held).
func can_skip_walk() -> bool:
	return true


## Whether the world stays paused when the pause menu closes (a story line is still up).
func holds_pause() -> bool:
	return false


## Whether player `index` may tick (or untick) gear check item `id` now (the story teaches one
## at a time).
func can_tick_gear(_index: int, _id: String) -> bool:
	return true


## Player `index` ticked gear check item `id` (called by the gear check).
func gear_ticked(_index: int, _id: String) -> void:
	pass


## Whether gear check item `id` is already done for player `index` (the gear check ticks it).
func gear_given(_index: int, _id: String) -> bool:
	return false


## Whether the gear check's Start can be pressed once every item is ticked.
func can_start_gear() -> bool:
	return true


## Player `index` puts `part` on their kite (the gear check's items are KiteAssembly's parts).
## Returns "" when it goes on, else why not (the order is wrong). `by_player` false: the match
## gave it (gear_given), so it isn't reported back through gear_ticked.
func fit_part(index: int, part: String, by_player := true) -> String:
	var hp := human_players()
	if index >= hp.size():
		return ""
	var f: Flyer = hp[index]["flyer"]
	var why := f.assembly.fit(part)
	if why == "":
		f.show_assembly()
		if by_player:
			gear_ticked(index, part)
	return why


## Player `index` takes `part` off again: "" when it comes off, else why not (only the last
## part on can come off).
func remove_part(index: int, part: String) -> String:
	var hp := human_players()
	if index >= hp.size():
		return ""
	var f: Flyer = hp[index]["flyer"]
	var why := f.assembly.remove(part)
	if why == "":
		f.show_assembly()
	return why


## Why the launch can't start yet ("" when it can): a player's kite is missing its bridle,
## has its parts on in the wrong order, or still lacks a part.
func launch_block() -> String:
	var hp := human_players()
	for i in hp.size():
		var why := (hp[i]["flyer"] as Flyer).assembly.launch_block()
		if why != "":
			return ("Player %d: " % (i + 1) if is_two_player() else "") + why
	return ""


## What gear check item `id` says under its title for player `index`: `text` is the gear
## check's own words for it.
func gear_detail(_index: int, _id: String, text: String) -> String:
	return text


## Where things stand, for the pause menu (empty: the pause menu says it from the phase).
func menu_info() -> String:
	return ""


## Whether flyer `f` has the controls in phase `p`: off while getting ready and after the end.
func _controls_for(_f: Flyer, p: Phase) -> bool:
	return p != Phase.FINISHED and p != Phase.PREP


## The name a flyer's nosedive penalty is kept under (Game.add_penalty / take_penalty):
## a player's goes in their profile record.
func penalty_key(flyer: Flyer) -> String:
	return String(flyer.name)


## The chosen kite's physics, paper colours and workshop build (the line keeps the team
## colour). `second` picks the colourway after the kite's own (player 2 in the same kite and
## colours as player 1).
func _apply_kite(flyer: Flyer, k: KiteType, second := false) -> void:
	if k == null:
		return
	if flyer == player:
		player_kite = k
	else:
		rival_kite = k
	if k.kite_settings:
		flyer.kite_settings = k.kite_settings
	var c := k.colours(second)
	flyer.kite_body_color = c[0]
	flyer.kite_top_color = c[1]
	flyer.kite_tail_color = c[2]
	# Its model, colourway, frame and tail rules (and the workshop build, if any).
	flyer.kite_type = k
	flyer.kite_second = second
	# Cut strength: the kite's own (its handling file) times the build's.
	flyer.kite_cut_scale = k.cut_scale * (k.kite_settings.cut_scale if k.kite_settings else 1.0)


## The kite a flyer flies this match (null for the single-player rival's own kite).
func kite_of(flyer: Flyer) -> KiteType:
	return player_kite if flyer == player else rival_kite


## Every flyer in this match.
func flyers() -> Array[Flyer]:
	return [player, rival]


## The people playing (for the gear check and the result screen): one entry per human flyer,
## with "flyer", "slot" (their profile record, 0 or 1), "prefix" (their input actions: "" in
## single player), "kite" (KiteType), "spool" (SpoolType) and "second_colours" (bool).
## Autopilot runs have nobody (unless --prep, see Game.no_players).
func human_players() -> Array[Dictionary]:
	if Game.no_players():
		return []
	return [{"flyer": player, "slot": 0, "prefix": "", "kite": player_kite, "spool": player.spool_type,
		"second_colours": false}]


## PREP: everyone holds a kite with no line tied yet; the player walks to the spot first
## when the location has a walk (and `walk_in`), else the gear check starts at once.
func _begin_prep(walk_in: bool) -> void:
	for f in flyers():
		f.carry_kite()
	_set_phase(Phase.PREP)
	var path := location.walk_points()
	if not walk_in or path.size() < 2:
		_set_prep(Prep.GEAR)
		return
	walk = IntroWalk.new()
	walk.name = "IntroWalk"
	walk.flyer = player
	walk.settings = prep_settings
	walk.points = path
	walk.door = location.walk_door
	add_child(walk)
	_set_prep(Prep.WALK)
	walk.finished.connect(_set_prep.bind(Prep.GEAR), CONNECT_ONE_SHOT)
	walk.begin()


func _set_prep(stage: Prep) -> void:
	prep = stage
	if stage == Prep.GEAR:
		# At the spot: kites go down on the ground for the check, and each player's comes
		# apart, to be put together part by part.
		for f in flyers():
			f.lay_kite_down()
		for p in human_players():
			(p["flyer"] as Flyer).assembly.clear()
			(p["flyer"] as Flyer).show_assembly()
	prep_changed.emit(stage)


## The player skipped the walk: jump to the spot and the gear check.
func skip_walk() -> void:
	if phase == Phase.PREP and walk and not walk.done:
		walk.skip()


## Flat distance the player still has to walk to the spot, m (0 when not walking).
func walk_remaining() -> float:
	if phase != Phase.PREP or walk == null or walk.done:
		return 0.0
	var spot := location.player_spot.global_position
	return Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length()


## The gear check is done: every kite goes down at its flyer's feet with the line tied on,
## and the launch begins. (Called by the gear check screen; only during PREP.)
func begin_launch() -> void:
	if phase != Phase.PREP or refuse_launch():
		return
	if walk and not walk.done:
		walk.skip()
	_ground_kites()
	_set_phase(Phase.LAUNCH)


func _ground_kites() -> void:
	for f in flyers():
		f.ground_kite()


## True (and launch_blocked is emitted with the reason) when a kite isn't put together right.
func refuse_launch() -> bool:
	var why := launch_block()
	if why != "":
		launch_blocked.emit(why)
	return why != ""


## The flyer reads its own input actions (`prefix`: "" in single player, "p1_" / "p2_").
func _add_input(flyer: Flyer, prefix: String) -> PlayerInput:
	var input := PlayerInput.new()
	input.name = "PlayerInput"
	input.prefix = prefix
	flyer.add_child(input)
	return input


func _add_ai(flyer: Flyer, opponent: Flyer, ai_settings: AISettings = null) -> AIPilot:
	var ai := AIPilot.new()
	ai.name = "AIPilot"
	ai.settings = ai_settings if ai_settings else AI_RIVAL
	ai.opponent = opponent
	ai.cuts = cuts
	flyer.add_child(ai)
	return ai


func _physics_process(delta: float) -> void:
	_clock += delta
	phase_time += delta
	_advance_phase(delta)
	# New kites for flyers whose wait is over (also during the countdown).
	for flyer: Flyer in respawn_at.keys():
		if _clock >= float(respawn_at[flyer]) and phase != Phase.FINISHED:
			respawn_at.erase(flyer)
			_relaunch(flyer)


## Moves the match through its phases: both kites up ends the launch, the countdown runs
## out, the clock runs during the fight and time-up finishes it. Also counts air time.
func _advance_phase(delta: float) -> void:
	match phase:
		Phase.LAUNCH:
			var up := func(f: Flyer) -> bool:
				return f.is_kite_up(settings.launch_ready_line, settings.launch_ready_height)
			if (up.call(player) and up.call(rival)) or phase_time >= settings.launch_time_limit:
				_set_phase(Phase.COUNTDOWN)
		Phase.COUNTDOWN:
			if phase_time >= settings.countdown:
				_set_phase(Phase.PLAYING)
		Phase.PLAYING:
			time_left = maxf(time_left - delta, 0.0)
			_count_air(delta)
			if time_left <= 0.0:
				_finish()


## Air time in the fight: each side's total, and their longest single flight.
func _count_air(delta: float) -> void:
	if player.has_kite_in_air():
		player_air_time += delta
	if rival.has_kite_in_air():
		rival_air_time += delta
	for f: Flyer in [player, rival]:
		var run: float = _flight_run.get(f, 0.0) + delta if f.has_kite_in_air() else 0.0
		_flight_run[f] = run
		longest_flight[f] = maxf(longest_flight.get(f, 0.0), run)


## Seconds until this flyer gets a new kite, or -1 when it isn't waiting.
func respawn_in(flyer: Flyer) -> float:
	return maxf(float(respawn_at[flyer]) - _clock, 0.0) if respawn_at.has(flyer) else -1.0


func _set_phase(p: Phase) -> void:
	phase = p
	phase_time = 0.0
	if p == Phase.PLAYING:
		_fight_start = _clock
		fight_started = true
	for f in flyers():
		f.controls_enabled = _controls_for(f, p)
	cuts.enabled = p == Phase.PLAYING
	phase_changed.emit(p)


func _on_line_cut(victim: Flyer, attacker: Flyer, _point: Vector3) -> void:
	camera.shake(camera.settings.cut_shake)
	if phase != Phase.PLAYING:
		return
	if attacker == player:
		player_cuts += 1
	else:
		rival_cuts += 1
	if _snapped_early(victim):
		if victim == player:
			player_early_snaps += 1
		else:
			rival_early_snaps += 1
	scored.emit(attacker, victim)
	if settings.cuts_to_win > 0 and maxi(player_cuts, rival_cuts) >= settings.cuts_to_win:
		_finish()
	elif not (can_chase(victim) and _start_chase(victim)):
		respawn_at[victim] = _clock + settings.respawn_delay


## The victim runs after their cut kite (KiteChase); false when there is no kite to chase.
func _start_chase(victim: Flyer) -> bool:
	var cut := victim.take_cut_kite()
	if cut.is_empty():
		return false
	var taken := PackedVector3Array()
	for f: Flyer in chases:
		var other := chase_of(f)
		if other:
			taken.append(other.spot)
	var chase := KiteChase.new()
	chase.name = "Chase" + String(victim.name)
	chase.flyer = victim
	chase.settings = chase_settings
	chase.location = location
	chase.from_rival_spot = victim == rival
	chase.wipes = not is_two_player()
	chase.auto = victim.get_node_or_null("PlayerInput") == null
	chase.auto_bike = chase.auto and Game.flags.get("chase", "") == "bike"
	add_child(chase)
	chase.begin(cut, taken)
	chases[victim] = chase
	chase.finished.connect(_on_chase_finished)
	return true


## Back at the spot with the recovered kite: it goes down for the launch, as a new kite would.
func _on_chase_finished(chase: KiteChase) -> void:
	var f := chase.flyer
	chases.erase(f)
	if chase.recovered_in >= 0.0:
		var list: Array = recoveries.get(f, [])
		list.append(chase.recovered_in)
		recoveries[f] = list
	chase.queue_free()
	if phase != Phase.FINISHED:
		_relaunch(f)


func _on_kite_launched(flyer: Flyer) -> void:
	_up_since[flyer] = _clock


## True when this flyer's line went within its spool's early-snap time of the kite
## going up (counted from the start of the fight for a kite launched before it).
func _snapped_early(flyer: Flyer) -> bool:
	var rule := flyer.spool_type.early_snap_seconds if flyer.spool_type else 0.0
	if rule <= 0.0 or not _up_since.has(flyer):
		return false
	return _clock - maxf(float(_up_since[flyer]), _fight_start) < rule


func _on_kite_crashed(flyer: Flyer) -> void:
	kite_crashed.emit(flyer)
	if flyer == player or is_two_player():
		camera.shake(camera.settings.crash_shake)
	if phase != Phase.FINISHED and not respawn_at.has(flyer):
		respawn_at[flyer] = _clock + settings.crash_respawn_delay


## Reeled in too fast and crashed: this flyer handles worse next match.
func _on_nosedive_crashed(flyer: Flyer) -> void:
	Game.add_penalty(penalty_key(flyer), flyer.launch_settings.nosedive_handling_penalty)


func _on_kite_packed(_flyer: Flyer) -> void:
	if not all_packed and player.kite_state == Flyer.KiteState.PACKED and rival.kite_state == Flyer.KiteState.PACKED:
		all_packed = true
		packed_up.emit()


## A new kite on the ground at the flyer's feet: they launch it again.
func _relaunch(flyer: Flyer) -> void:
	flyer.ground_kite()
	if settings.renew_line_on_respawn:
		var other := rival if flyer == player else player
		if other.has_line():
			other.line.health = 1.0
	kite_relaunched.emit(flyer)


func _finish() -> void:
	if player_cuts > rival_cuts:
		_end(Result.PLAYER_WIN)
	elif rival_cuts > player_cuts:
		_end(Result.RIVAL_WIN)
	else:
		_end(Result.DRAW)


## The match is over with this result: controls lock and both flyers pack up.
func _end(r: Result) -> void:
	result = r
	respawn_at.clear()
	for f: Flyer in chases:
		var c: KiteChase = chases[f]
		if is_instance_valid(c):
			c.cancel()
			c.queue_free()
	chases.clear()
	_set_phase(Phase.FINISHED)
	player.start_pack_up()
	rival.start_pack_up()


func _unhandled_input(event: InputEvent) -> void:
	# Esc (menu) belongs to the pause menu and the result screen.
	if event.is_action_pressed("restart") and can_restart():
		Game.restart_match()
