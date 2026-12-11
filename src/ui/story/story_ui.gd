class_name StoryUi
extends CanvasLayer
## The story on screen: the dialogue box (lines that hold the game, remarks during play, the
## question in chapter 3), the task plate and the chapter cards. Pull (or a click) shows the
## whole line, then the next; steer picks an option. Keys in the words come from the Input Map.
## Menu code only: it reads the StoryMatch's director and calls next_line, skip_lines, choose
## and close_card on it; the story never calls this.

## Gap between the dialogue box and the bottom of the screen, px.
@export var box_bottom := 20.0
## Gap between the dialogue box (or the task plate during the gear check) and the left edge
## while the gear check's panel is up on the right, px.
@export var gear_left := 40.0
## The task plate's top while the HUD is hidden (getting ready), and under the scoreboard, px.
@export var plate_top_alone := 24.0
@export var plate_top_hud := 92.0

const SETTINGS: StorySettings = preload("res://tuning/story.tres")

var game: StoryMatch
var director: StoryDirector
var _root: Control
var _box: DialogueBox
var _plate: TaskPlate
var _card: ChapterCard
var _line_seen := -1
var _bark_seen := -1
var _card_seen := -1
var _card_time := 0.0
var _bark_left := 0.0
## What the box shows: "line" (holds the game), "bark" (a remark) or "" (hidden).
var _box_mode := ""
var _box_tween: Tween
var _selected := 0


func _ready() -> void:
	layer = 14  # over the HUD and the gear check, under the pause menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load("res://src/ui/theme.tres")
	add_child(_root)
	_plate = TaskPlate.new()
	_plate.name = "TaskPlate"
	_root.add_child(_plate)
	_box = DialogueBox.new()
	_box.name = "DialogueBox"
	_box.chars_per_second = SETTINGS.chars_per_second
	_box.skip_pressed.connect(_on_skip)
	_box.option_picked.connect(_on_option)
	_box.modulate.a = 0.0
	_box.visible = false
	_root.add_child(_box)
	_card = ChapterCard.new()
	_card.name = "ChapterCard"
	_root.add_child(_card)
	game = get_parent() as StoryMatch
	if game:
		game.ready.connect(_setup, CONNECT_ONE_SHOT)


func _setup() -> void:
	director = game.director


func _process(delta: float) -> void:
	if director == null:
		return
	_update_card(delta)
	_update_box(delta)
	_plate.set_task(format_text(director.task, director.values()), director.task_progress)
	_place()


func _update_card(delta: float) -> void:
	if director.card_serial != _card_seen and not director.card.is_empty():
		_card_seen = director.card_serial
		var c := director.card
		_card.show_card(String(c["kind"]), int(c["number"]), String(c["title"]), String(c["line"]))
		_card_time = 0.0
	if director.card.is_empty():
		_card.hide_card()
		return
	if game.menu_open:
		return
	_card_time += delta
	var limit := SETTINGS.card_seconds if director.card["kind"] == "title" else SETTINGS.complete_card_seconds
	if _card_time >= limit:
		director.close_card()


func _update_box(delta: float) -> void:
	if not director.line.is_empty() and director.line_serial != _line_seen:
		_line_seen = director.line_serial
		_show(director.line, true)
		_box_mode = "line"
	elif director.line.is_empty() and director.bark_serial != _bark_seen and not director.bark.is_empty():
		_bark_seen = director.bark_serial
		_show(director.bark, false)
		_box_mode = "bark"
		_bark_left = SETTINGS.bark_seconds
	# A question's options come with its line.
	if _box_mode == "line" and not director.choices.is_empty() and _box.get_meta("asking", false) == false:
		_box.set_meta("asking", true)
		_selected = 0
		_box.set_options(director.choices, _selected)
	match _box_mode:
		"line":
			if director.line.is_empty():
				_hide_box()
		"bark":
			_bark_left -= delta
			if _bark_left <= 0.0:
				_hide_box()


func _show(l: Dictionary, holds: bool) -> void:
	_box.set_meta("asking", false)
	_box.show_line(String(l["speaker"]), format_text(String(l["text"]), director.values()), holds)
	if not _box.visible or _box_mode == "":
		_box.visible = true
		_fade_box(1.0)


func _hide_box() -> void:
	_box_mode = ""
	_fade_box(0.0)


func _fade_box(to: float) -> void:
	if _box_tween:
		_box_tween.kill()
	_box_tween = create_tween()
	_box_tween.tween_property(_box, "modulate:a", to, 0.18)
	if to <= 0.0:
		_box_tween.tween_callback(func() -> void: _box.visible = _box_mode != "")


## The box sits left of the gear check's panel while it's up and in the middle otherwise; the
## task plate goes under the scoreboard once the HUD shows (top left during the gear check).
func _place() -> void:
	var view := _root.size
	var gear := game.phase == Match.Phase.PREP and game.prep == Match.Prep.GEAR
	var bs := _box.get_combined_minimum_size()
	_box.size = bs
	_box.position = Vector2(gear_left if gear else roundf((view.x - bs.x) * 0.5), view.y - bs.y - box_bottom)
	var ps := _plate.get_combined_minimum_size()
	_plate.size = ps
	if gear:
		_plate.position = Vector2(gear_left + 10.0, plate_top_alone)
	else:
		var top := plate_top_alone if game.phase == Match.Phase.PREP else plate_top_hud
		_plate.position = Vector2(roundf((view.x - ps.x) * 0.5), top)


func _unhandled_input(event: InputEvent) -> void:
	if director == null or game.menu_open:
		return
	if not director.card.is_empty():
		if event.is_action_pressed("pull"):
			get_viewport().set_input_as_handled()
			if _card_time >= SETTINGS.card_min_seconds:
				director.close_card()
		return
	if director.line.is_empty():
		return
	if not director.choices.is_empty():
		if event.is_action_pressed("steer_left") or event.is_action_pressed("ui_left"):
			_move_choice(-1)
		elif event.is_action_pressed("steer_right") or event.is_action_pressed("ui_right"):
			_move_choice(1)
		elif event.is_action_pressed("pull"):
			if _box.is_typing():
				_box.finish_typing()
			else:
				director.choose(_selected)
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pull"):
		get_viewport().set_input_as_handled()
		if _box.is_typing():
			_box.finish_typing()
		else:
			director.next_line()


func _move_choice(step: int) -> void:
	_selected = clampi(_selected + step, 0, director.choices.size() - 1)
	_box.select(_selected)
	UiFx.tick()


func _on_skip() -> void:
	if director and not game.menu_open:
		director.skip_lines()


func _on_option(index: int) -> void:
	if director and not game.menu_open:
		_selected = index
		_box.select(index)
		director.choose(index)


## A line or task with its keys and numbers filled in: {pull}, {reel}, {helper}, {menu} and
## {steer} from the Input Map, the rest from `values` (StoryDirector.values()).
static func format_text(text: String, values: Dictionary) -> String:
	if text == "":
		return ""
	var out := text.replace("{pull}", Hud._keys("pull", 1)).replace("{reel}", Hud._keys("reel", 1))
	out = out.replace("{helper}", Hud._keys("helper_launch", 1)).replace("{menu}", Hud._keys("menu", 1))
	out = out.replace("{steer}", "%s / %s" % [Hud._keys("steer_left", 1), Hud._keys("steer_right", 1)])
	for k: String in values:
		out = out.replace("{%s}" % k, String(values[k]))
	return out


## The dialogue box (tests: the text-fit check measures lines in it).
func dialogue_box() -> DialogueBox:
	return _box


## The task plate (tests).
func task_plate() -> TaskPlate:
	return _plate


## The chapter card (tests).
func chapter_card() -> ChapterCard:
	return _card
