class_name StoryMatch
extends Match
## The story: five chapters on the rooftop, each a real step of the game (the walk, the gear
## check, the wind and the tail, the launch and a first fight, the landing and the pack-up).
## A StoryDirector runs the steps. This match holds what they need: where each chapter
## starts, the controls the story lends the player, the gear check one item at a time, the
## story's hand on the wind, a gentle rival who joins in when it's time, Uncle flying the kite
## up for you, and no clock or score to win (one cut ends the fight). It gives no XP and leaves
## no nosedive penalty: the story saves only its own progress.

const SCRIPT: StoryScript = preload("res://src/story/story_script.tres")
const STORY: StorySettings = preload("res://tuning/story.tres")
## Chapter 2's gear check items, in the order they are taught (the tail waits for the wind).
const GEAR_LESSONS := ["kite", "bridle", "line", "spool"]
## The tails offered in chapter 3, shortest first.
const TAILS := ["short", "medium", "long"]
## What each one is: the paper flap alone, one 1.0 m ribbon, one 1.5 m ribbon (the tail that
## suits the rooftop's wind: tuning/tails.tres).
const TAIL_SHAPES := {"short": [0, 0, 0.0], "medium": [1, 1, 1.0], "long": [1, 1, 1.5]}

var director: StoryDirector
## The chapter this run started on (Game.story_chapter).
var first_chapter := 1
## The pause menu is open.
var menu_open := false
## The story lends the player the controls (false while a lesson needs the kite still).
var hands_free := true
## The gear check item being taught now ("" for none).
var gear_lesson := ""
## Gear check items done (by the player, or by the story for a chapter started on its own).
var gear_done: Dictionary = {}
## The gear check's Start may be pressed.
var gear_start_allowed := false
## The tail tied on in chapter 3 ("" until then): "short", "medium" or "long". It goes on
## the kite (Flyer.set_tail_override).
var tail := "":
	set(value):
		tail = value
		if is_instance_valid(player):
			player.set_tail_override(tail_shape(tail))


## The KiteTail for one of the story's tails (null: the kite's own choice).
static func tail_shape(name: String) -> KiteTail:
	if not TAIL_SHAPES.has(name):
		return null
	var s: Array = TAIL_SHAPES[name]
	return KiteTail.make(s[0], s[1], s[2])


func _ready() -> void:
	Game.selected_location = "rooftop"
	first_chapter = clampi(Game.story_chapter, 1, SCRIPT.chapters.size())
	if first_chapter >= 3:
		for id: String in GEAR_LESSONS:
			gear_done[id] = true
	super._ready()
	if first_chapter >= 4:
		gear_done["tail"] = true
		tail = right_tail()
	if walk:
		walk.hold_to_walk = true
	# The story ends with its own card, not the result screen.
	var result := get_node_or_null("ResultScreen")
	if result:
		result.queue_free()
	kite_relaunched.connect(_on_story_relaunch)
	director = StoryDirector.new()
	director.name = "StoryDirector"
	director.story = self
	add_child(director)
	director.begin.call_deferred(first_chapter)


## Where each chapter starts: 1 walks from home, 2 and 3 at the gear check, 4 and 5 at the
## launch.
func _take_prep() -> Game.Prep:
	match first_chapter:
		1:
			return Game.Prep.FULL
		2, 3:
			return Game.Prep.GEAR
	return Game.Prep.NONE


## The boy's everyday kite and a plain spool (the story's numbers stay the same for everyone).
func _setup_gear() -> void:
	_apply_kite(player, Profile.KITES.starter())
	player.spool_type = Profile.SPOOLS.starter()
	rival.spool_type = Profile.SPOOLS.starter()


## The player's own keys. The rival has no pilot until he joins in (start_rival).
func _setup_pilots() -> void:
	_add_input(player, "")


## Always the player at the keys, even with --autopilot.
func human_players() -> Array[Dictionary]:
	return [{"flyer": player, "slot": 0, "prefix": "", "kite": player_kite, "spool": player.spool_type,
		"second_colours": false}]


func is_story() -> bool:
	return true


func can_skip_walk() -> bool:
	return false


func holds_pause() -> bool:
	return director != null and director.blocking


func set_menu_open(open: bool) -> void:
	menu_open = open


func can_tick_gear(_index: int, id: String) -> bool:
	return id == gear_lesson and not bool(gear_done.get(id, false))


func gear_ticked(_index: int, id: String) -> void:
	gear_done[id] = true
	if gear_lesson == id:
		gear_lesson = ""


func gear_given(_index: int, id: String) -> bool:
	return bool(gear_done.get(id, false))


func can_start_gear() -> bool:
	return gear_start_allowed


func gear_detail(_index: int, id: String, text: String) -> String:
	if id != "tail":
		return text
	if tail == "":
		return "Picked with Uncle, once you've read the wind"
	return "Wind %.1f m/s: a %s tail, tied on" % [wind.base_speed(), tail]


func menu_info() -> String:
	var n := director.chapter if director and director.chapter > 0 else first_chapter
	return "Story  ·  Chapter %d: %s" % [n, SCRIPT.chapters[n - 1].title]


## A nosedive in the story isn't carried into a real match.
func penalty_key(flyer: Flyer) -> String:
	return "Story" + String(flyer.name)


func _on_nosedive_crashed(_flyer: Flyer) -> void:
	pass


func _controls_for(f: Flyer, p: Phase) -> bool:
	return super._controls_for(f, p) and (f != player or hands_free)


## The director moves the story on (no launch limit, no countdown, no clock).
func _advance_phase(_delta: float) -> void:
	pass


## A cut scores as usual, but the rival gets no new kite: his story is over once you cut him.
func _on_line_cut(victim: Flyer, attacker: Flyer, point: Vector3) -> void:
	super._on_line_cut(victim, attacker, point)
	if victim == rival:
		respawn_at.erase(rival)


# --- What the director does through the match ---------------------------------------

## Lend the player the controls, or take them back while a lesson needs the kite still.
func set_hands_free(on: bool) -> void:
	hands_free = on
	player.controls_enabled = _controls_for(player, phase)


## The pull key held now isn't a pull until it's let go (it just closed a line or a card).
func hold_off_input() -> void:
	var input := player.get_node_or_null("PlayerInput") as PlayerInput
	if input:
		input.hold_off()


## The first landing: keep the nose up for the player while they reel in (Flyer.landing_aid).
func set_landing_aid(on: bool) -> void:
	player.landing_aid = on


## Teach gear check item `id`: only it can be ticked now.
func teach_gear(id: String) -> void:
	gear_lesson = id


## Tick gear check item `id` for the player (the tail, once it's picked).
func give_gear(id: String) -> void:
	gear_done[id] = true


## Let the gear check's Start be pressed.
func allow_start() -> void:
	gear_start_allowed = true


## The story's tail that suits today's wind: the one whose strength is nearest what the wind
## asks (tuning/tails.tres). On the rooftop's 6.5 m/s that is the long one.
func right_tail() -> String:
	var ts := player.tail_settings
	var need := ts.need_for(wind.base_speed())
	var best: String = TAILS[0]
	var gap := INF
	for name: String in TAILS:
		var g := absf(tail_shape(name).strength(ts) - need)
		if g < gap - 0.005:
			gap = g
			best = name
	return best


## The fight begins: lines can be cut.
func begin_fight() -> void:
	if phase != Phase.PLAYING:
		_set_phase(Phase.PLAYING)


## The rival launches and comes for your line (the gentle AI from tuning/story.tres).
func start_rival() -> void:
	if rival.get_node_or_null("AIPilot") == null:
		_add_ai(rival, player, STORY.rival_ai)


## The rival stops flying (his kite is gone).
func stop_rival() -> void:
	_remove_ai(rival)


## Uncle flies your kite: the AI takes your kite and your keys rest until hand_over().
func uncle_flies() -> void:
	var input := player.get_node_or_null("PlayerInput")
	if input:
		input.process_mode = Node.PROCESS_MODE_DISABLED
	if player.get_node_or_null("AIPilot") == null:
		_add_ai(player, rival)


## Uncle gives you the line back.
func hand_over() -> void:
	_remove_ai(player)
	var input := player.get_node_or_null("PlayerInput") as PlayerInput
	if input:
		input.process_mode = Node.PROCESS_MODE_INHERIT
		input.hold_off()


## True while Uncle flies your kite.
func uncle_flying() -> bool:
	return player.get_node_or_null("AIPilot") != null


func _remove_ai(f: Flyer) -> void:
	var ai := f.get_node_or_null("AIPilot")
	if ai:
		f.remove_child(ai)
		ai.queue_free()
	f.pull = false
	f.reel = false
	f.steer = 0.0


## The safety valve: each line you lose leaves the rival's line weaker (StorySettings).
func _on_story_relaunch(_flyer: Flyer) -> void:
	if director:
		director.rival_line_check()
