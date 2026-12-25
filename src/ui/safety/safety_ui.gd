class_name SafetyUi
extends CanvasLayer
## A safety mission on screen: the mission's card at the start (title and goal; pull or a click
## starts), the task plate with how far along it is, a warning plate when the hazard is close,
## and the result card at the end (what happened, the XP, Retry, Missions, Main Menu).
## Menu code only: it reads the SafetyMatch and calls Game; the mission never calls this.

## The task plate's top, px.
@export var plate_top := 24.0
## The warning plate's gap under the task plate, px.
@export var warning_gap := 10.0
## The start card closes by itself after this, s.
@export var card_seconds := 6.0
## Seconds after the result card opens before its buttons take the keyboard (a pull is also
## the menu's accept key).
@export var focus_delay := 1.0

var game: SafetyMatch
var _root: Control
var _plate: TaskPlate
var _warning: PanelContainer
var _warning_label: Label
var _card: ChapterCard
var _card_left := 0.0
var _result: Control
var _result_title: Label
var _result_text: Label
var _result_xp: Label
var _retry: Button
var _missions: Button
var _menu: Button


func _ready() -> void:
	layer = 14  # over the HUD, under the pause menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = get_parent() as SafetyMatch
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load("res://src/ui/theme.tres")
	add_child(_root)
	_plate = TaskPlate.new()
	_plate.name = "TaskPlate"
	_root.add_child(_plate)
	_warning = PanelContainer.new()
	_warning.name = "Warning"
	_warning.theme_type_variation = &"DangerPlate"
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning.modulate.a = 0.0
	_warning_label = Label.new()
	_warning_label.theme_type_variation = &"TaskLabel"
	_warning.add_child(_warning_label)
	_root.add_child(_warning)
	_build_result()
	_card = ChapterCard.new()
	_card.name = "MissionCard"
	_root.add_child(_card)
	if game:
		# The match readies after its children: hook on once it has its mission.
		game.ready.connect(_setup, CONNECT_ONE_SHOT)


func _setup() -> void:
	game.attempt_ended.connect(_on_attempt_ended)
	if not Game.flags.has("hide-hud") and not Game.autopilot and not Game.flags.has("test"):
		_card.show_card("mission", 0, game.mission.title, game.mission.goal)
		_card_left = card_seconds
		get_tree().paused = true


func _process(delta: float) -> void:
	if game == null or game.mission == null:
		return
	if _card_left > 0.0:
		_card_left -= delta
		if _card_left <= 0.0:
			_close_card()
	var task := task_text()
	_plate.set_task(task[0], task[1])
	_plate.size = _plate.get_combined_minimum_size()
	_plate.position = Vector2((_root.size.x - _plate.size.x) * 0.5, plate_top)
	var warn := warning_text()
	if warn != "":
		_warning_label.text = warn
	_warning.size = _warning.get_combined_minimum_size()
	_warning.position = Vector2((_root.size.x - _warning.size.x) * 0.5, plate_top + _plate.size.y + warning_gap)
	_warning.modulate.a = move_toward(_warning.modulate.a, 1.0 if warn != "" else 0.0, delta * 6.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _card.visible or _card_left <= 0.0:
		return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	if event.is_action_pressed("pull") or event.is_action_pressed("ui_accept") or click:
		_close_card()
		get_viewport().set_input_as_handled()


## The task and its progress, in capitals: [task, progress].
func task_text() -> PackedStringArray:
	var s := game.safety
	var p := game.player
	if game.outcome != 0 or game.phase == Match.Phase.FINISHED:
		return PackedStringArray(["", ""])
	if game.phase != Match.Phase.PLAYING:
		return PackedStringArray(["LAUNCH YOUR KITE", ""])
	match game.mission.kind:
		SafetyMission.Kind.POWER_LINE:
			return PackedStringArray(["KEEP CLEAR OF THE WIRES",
				"%d / %d S" % [floori(game.counted), roundi(s.power_fly_seconds)]])
		SafetyMission.Kind.LOW_NEAR_HOMES:
			var height := "HEIGHT %d M" % maxi(roundi(game.hazard), 0)
			if not game.near_homes:
				return PackedStringArray(["FLY OVER TOWARD THE HOMES", height])
			return PackedStringArray(["STAY BELOW %d M" % roundi(s.homes_height_limit),
				"%s  ·  %d / %d S" % [height, floori(game.counted), roundi(s.homes_fly_seconds)]])
		SafetyMission.Kind.CLEAR_ROOF:
			if not game.armed:
				return PackedStringArray(["LET OUT %d M OF LINE" % roundi(s.crowd_min_line),
					"%d / %d M" % [roundi(p.line_length), roundi(s.crowd_min_line)]])
			return PackedStringArray(["LAND BEFORE IT GETS CROWDED",
				"PEOPLE NEAR YOU %d / %d" % [game.people_near(), s.crowd_limit]])
		SafetyMission.Kind.SAFE_LANDING:
			if not game.armed:
				return PackedStringArray(["LET OUT %d M OF LINE" % roundi(s.landing_min_line),
					"%d / %d M" % [roundi(p.line_length), roundi(s.landing_min_line)]])
			return PackedStringArray(["LAND IN THE MARKED OPEN AREA", "%s: REEL IN" % Hud._keys("reel", 1).to_upper()])
	return PackedStringArray(["", ""])


## What the warning plate says ("" for nothing).
func warning_text() -> String:
	if game.outcome != 0 or game.phase != Match.Phase.PLAYING or not game.warning:
		return ""
	match game.mission.kind:
		SafetyMission.Kind.POWER_LINE:
			return "WIRES %d M AWAY - PULL UP!" % maxi(roundi(game.hazard - game.safety.wire_zone_radius), 0)
		SafetyMission.Kind.LOW_NEAR_HOMES:
			return "TOO HIGH NEAR THE HOMES - COME LOWER"
		SafetyMission.Kind.CLEAR_ROOF:
			return "ONE MORE AND IT'S TOO CROWDED - LAND NOW"
	return ""


func _close_card() -> void:
	_card_left = 0.0
	_card.hide_card()
	get_tree().paused = false
	var input := game.player.get_node_or_null("PlayerInput") as PlayerInput
	if input:
		input.hold_off()  # the press that closed the card isn't a pull


# --- The result card ------------------------------------------------------------------

func _build_result() -> void:
	_result = Control.new()
	_result.name = "Result"
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.visible = false
	_root.add_child(_result)
	var dim := Panel.new()
	dim.theme_type_variation = &"DimPanel"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"CardPanel"
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	_result_title = _label(col, &"ChapterNumber")
	var name_label := _label(col, &"HeadingLabel")
	name_label.name = "MissionName"
	_result_text = _label(col, &"Label")
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_xp = _label(col, &"CardTitleLabel")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	_retry = _button(row, "Retry", &"PrimaryButton", "restart")
	_retry.pressed.connect(Game.restart_match)
	_missions = _button(row, "Missions", &"", "warning")
	_missions.pressed.connect(Game.open_safety)
	_menu = _button(row, "Main Menu", &"QuietButton", "home")
	_menu.pressed.connect(Game.go_to_menu)


func _on_attempt_ended(success: bool, text: String) -> void:
	_close_card()
	_result_title.text = "MISSION COMPLETE" if success else "TRY AGAIN"
	(_result.find_child("MissionName", true, false) as Label).text = game.mission.title
	_result_text.text = text
	_result_xp.text = xp_line(success, game.report)
	get_tree().create_timer(game.safety.result_delay, true).timeout.connect(_show_result)


## The line about XP on the result card.
static func xp_line(success: bool, report: Dictionary) -> String:
	if not success:
		return "No XP this time: have another go."
	if bool(report.get("repeat", false)):
		return "Done before: the XP comes once."
	var xp := "+%d XP" % int(report.get("total", 0))
	match String(report.get("where", "")):
		"queued":
			return xp + "  ·  saved on this PC and on its way to your account"
		"pc":
			return xp + "  ·  saved on this PC"
	return xp + "  ·  not saved (a demo or test run)"


func _show_result() -> void:
	_result.visible = true
	_result.modulate.a = 0.0
	create_tween().tween_property(_result, "modulate:a", 1.0, 0.25)
	UiFx.settle_in(_result.get_child(1) as Control)
	get_viewport().gui_release_focus()
	get_tree().create_timer(focus_delay, true).timeout.connect(func() -> void:
		if _result.visible and get_viewport().gui_get_focus_owner() == null:
			_retry.grab_focus())


## True while the result card is up (tests).
func result_shown() -> bool:
	return _result.visible


## The result card's words (tests): [title, text, xp line].
func result_words() -> PackedStringArray:
	return PackedStringArray([_result_title.text, _result_text.text, _result_xp.text])


func _label(parent: Control, type: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = type
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, type: StringName, icon: String) -> Button:
	var b := Button.new()
	b.text = text
	if type != &"":
		b.theme_type_variation = type
	b.icon = load("res://assets/ui/icons/%s.png" % icon)
	b.focus_mode = Control.FOCUS_ALL
	parent.add_child(b)
	return b
