class_name GearCheck
extends CanvasLayer
## Before the match: a caption while the player walks to the spot (their pull key skips the
## walk), then the gear check. Each player gets a panel with the kite's five parts in the
## order they go on (KiteAssembly): spine, bow, bridle, flying line and tail, each with its
## icon and tick, and the kite in the picture as it is put together. Their pull key fits the
## next part; a click fits a part or takes the last one off again, and a part out of order is
## refused with the reason. With every part on they are ready, and when every player is ready
## the match launches (Match.begin_launch, which refuses a kite that isn't put together right:
## launch_blocked). The story (StoryMatch) says which part may be fitted now, fits parts for
## you (gear_given) and holds Start until its lesson is done. Menu code only: it reads the
## match it belongs to and calls begin_launch, skip_walk, fit_part and remove_part; the match
## never calls it.

## Seconds between the last player getting ready and the launch (two players).
@export var launch_delay := 0.7
## How long the panels take to rise in, s.
@export var slide_seconds := 0.35

const ITEMS := KiteAssembly.PARTS
const TITLES := {
	"spine": "Spine", "bow": "Bow", "bridle": "Bridle", "line": "Flying line", "tail": "Tail",
}

var game: Match
## One entry per player: the Match's human_players() entry plus "checks" (item id -> bool),
## "ticks" (item id -> CheckTick), "icons" (item id -> PartIcon), "rows", "details" (item id ->
## Label), "note" (the line under the parts: what's next, or why not), "refusal" (the last
## reason a part or the launch was refused), "preview" (the KitePreview), "ready_button",
## "panel", "ready" and "could_start" (Match.can_start_gear() when last looked).
var _players: Array[Dictionary] = []
var _root: Control
var _caption: Control
var _panels: HBoxContainer
var _launching := false


func _ready() -> void:
	layer = 10
	game = get_parent() as Match
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load("res://src/ui/theme.tres")
	add_child(_root)
	_root.visible = false
	if game:
		game.ready.connect(_setup, CONNECT_ONE_SHOT)


func _setup() -> void:
	game.prep_changed.connect(_on_prep_changed)
	game.launch_blocked.connect(_on_launch_blocked)
	game.phase_changed.connect(_on_phase_changed)
	if game.phase == Match.Phase.PREP:
		_on_prep_changed(game.prep)


func _on_phase_changed(phase: Match.Phase) -> void:
	if phase != Match.Phase.PREP and _root.visible:
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func() -> void: _root.visible = false)


func _on_prep_changed(stage: Match.Prep) -> void:
	_root.visible = true
	_root.modulate.a = 1.0
	if stage == Match.Prep.WALK:
		if game.can_skip_walk():  # the story's walk has its own task instead
			_show_caption()
	else:
		if _caption:
			var tw := create_tween()
			tw.tween_property(_caption, "modulate:a", 0.0, 0.3)
			tw.tween_callback(_caption.queue_free)
			_caption = null
		_show_panels()


# --- The walk ---------------------------------------------------------------------

func _show_caption() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_bottom = -48.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	var place := Label.new()
	place.theme_type_variation = &"HeadingLabel"
	place.text = Game.location_title()
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := Label.new()
	sub.theme_type_variation = &"SubtitleLabel"
	sub.text = "Off to fly, kite and spool in hand"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var skip := HBoxContainer.new()
	skip.alignment = BoxContainer.ALIGNMENT_CENTER
	skip.add_theme_constant_override("separation", 8)
	skip.add_child(_key_cap(_prefix_of(0) + "pull"))
	var skip_text := Label.new()
	skip_text.theme_type_variation = &"CaptionLabel"
	skip_text.text = "SKIP THE WALK"
	skip.add_child(skip_text)
	box.add_child(place)
	box.add_child(sub)
	box.add_child(skip)
	_root.add_child(box)
	_caption = box
	box.modulate.a = 0.0
	create_tween().tween_property(box, "modulate:a", 1.0, 0.6).set_delay(0.3)


# --- The gear check -----------------------------------------------------------

func _show_panels() -> void:
	if _panels:
		return
	_players = []
	for p in game.human_players():
		var entry: Dictionary = p.duplicate()
		entry["checks"] = {}
		entry["ticks"] = {}
		entry["icons"] = {}
		entry["refusal"] = ""
		entry["rows"] = {}
		entry["details"] = {}
		entry["ready"] = false
		entry["could_start"] = game.can_start_gear()
		_players.append(entry)
	if _players.is_empty():
		game.begin_launch()
		return
	var two := _players.size() > 1
	_panels = HBoxContainer.new()
	_panels.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panels.offset_left = 40.0
	_panels.offset_right = -40.0
	_panels.offset_top = 36.0
	_panels.offset_bottom = -36.0
	_panels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.alignment = BoxContainer.ALIGNMENT_END
	_panels.add_theme_constant_override("separation", 24)
	_root.add_child(_panels)
	for i in _players.size():
		if two and i == 1:
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_panels.add_child(gap)
		_panels.add_child(_build_panel(i, two))
	# Rise in: a short fade and grow from the outer edge.
	for i in _players.size():
		var panel: Control = _players[i]["panel"]
		panel.modulate.a = 0.0
		panel.scale = Vector2(0.94, 0.94)
		_grow_from_edge.call_deferred(panel, two and i == 0)
	if not two:
		(_players[0]["ready_button"] as Button).disabled = true


func _grow_from_edge(panel: Control, left: bool) -> void:
	panel.pivot_offset = Vector2(0.0 if left else panel.size.x, panel.size.y * 0.5)
	# Also while a story line holds the game (Uncle talks about the items on it).
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	tw.tween_property(panel, "modulate:a", 1.0, slide_seconds)
	tw.tween_property(panel, "scale", Vector2.ONE, slide_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_panel(i: int, two: bool) -> Control:
	var p := _players[i]
	var panel := PanelContainer.new()
	panel.theme_type_variation = (&"PlayerOnePanel" if i == 0 else &"PlayerTwoPanel") if two else &""
	panel.custom_minimum_size = Vector2(500, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	p["panel"] = panel
	# Header.
	if two:
		var who := Label.new()
		who.theme_type_variation = &"SectionLabel"
		who.text = "PLAYER %d" % (i + 1)
		who.add_theme_color_override("font_color", get_team_color(i))
		col.add_child(who)
	var title := Label.new()
	title.theme_type_variation = &"HeadingLabel"
	title.text = "Gear check"
	col.add_child(title)
	var sub := Label.new()
	sub.theme_type_variation = &"DimLabel"
	sub.text = "%s  ·  wind %s m/s" % [Game.location_title(), _wind_text()]
	col.add_child(sub)
	# The kite and spool going up.
	var inset := PanelContainer.new()
	inset.theme_type_variation = &"InsetPanel"
	var gear := HBoxContainer.new()
	gear.add_theme_constant_override("separation", 10)
	inset.add_child(gear)
	var kite: KiteType = p.get("kite")
	var spool: SpoolType = p.get("spool")
	var kp := KitePreview.new()
	kp.custom_minimum_size = Vector2(92, 92)
	kp.second_colours = bool(p.get("second_colours", false))
	kp.parts = 0
	kp.line_stub = 0.55
	kp.line_color = (p["flyer"] as Flyer).line_color
	kp.kite = kite
	kp.tail = (p["flyer"] as Flyer).flight_tail()
	gear.add_child(kp)
	p["preview"] = kp
	gear.add_child(_name_block("KITE", kite.display_name if kite else "Classic"))
	var sp := SpoolPreview.new()
	sp.custom_minimum_size = Vector2(80, 80)
	sp.spool = spool
	var flyer: Flyer = p["flyer"]
	sp.thread_color = flyer.line_color
	gear.add_child(sp)
	gear.add_child(_name_block("SPOOL", spool.display_name if spool else "Plain Cotton"))
	col.add_child(inset)
	# The checklist.
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 6)
	for id: String in ITEMS:
		items.add_child(_build_row(i, id))
	col.add_child(items)
	var note := Label.new()
	note.theme_type_variation = &"DimLabel"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(0, 40)
	col.add_child(note)
	p["note"] = note
	_show_parts(i)
	# How to tick, and the way out.
	var hint := HBoxContainer.new()
	hint.add_theme_constant_override("separation", 8)
	hint.add_child(_key_cap(String(p["prefix"]) + "pull"))
	var hint_text := Label.new()
	hint_text.theme_type_variation = &"CaptionLabel"
	hint_text.text = "FIT THE NEXT PART" if not two else "FIT THE NEXT PART, THEN AGAIN WHEN READY"
	hint_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.add_child(hint_text)
	col.add_child(hint)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	if i == 0:
		var back := Button.new()
		back.theme_type_variation = &"QuietButton"
		back.focus_mode = Control.FOCUS_NONE
		if game.is_online():
			back.text = "Leave match"  # back to the friends list, as in the pause menu
			back.pressed.connect(Game.open_online)
		else:
			back.text = "Main menu"
			back.pressed.connect(Game.go_to_menu)
		buttons.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	var go := Button.new()
	go.theme_type_variation = &"TealButton"
	go.text = "Ready" if two else "Start"
	go.custom_minimum_size = Vector2(170, 0)
	go.focus_mode = Control.FOCUS_NONE if two else Control.FOCUS_ALL
	go.pressed.connect(_on_ready_pressed.bind(i))
	buttons.add_child(go)
	p["ready_button"] = go
	col.add_child(buttons)
	_refresh(i)
	return panel


func _name_block(caption: String, value: String) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	var c := Label.new()
	c.theme_type_variation = &"CaptionLabel"
	c.text = caption
	var n := Label.new()
	n.theme_type_variation = &"CardTitleLabel"
	n.text = value
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(c)
	v.add_child(n)
	# Room for the longest word, so a name wraps between words and never inside one.
	n.ready.connect(func() -> void:
		for word in value.split(" "):
			var w := n.get_theme_font(&"font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1,
				n.get_theme_font_size(&"font_size")).x
			n.custom_minimum_size.x = maxf(n.custom_minimum_size.x, ceilf(w) + 2.0))
	return v


func _build_row(i: int, id: String) -> Control:
	var p := _players[i]
	var row := Button.new()
	row.theme_type_variation = &"CardButton"
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, 62)
	row.pressed.connect(_toggle.bind(i, id))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 14)
	var tick := CheckTick.new()
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tick)
	var icon := PartIcon.new()
	icon.part = id
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	var t := Label.new()
	t.theme_type_variation = &"CardTitleLabel"
	t.text = TITLES[id]
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var d := Label.new()
	d.theme_type_variation = &"DimLabel"
	d.text = _detail(i, id)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	v.add_child(d)
	h.add_child(v)
	margin.add_child(h)
	row.add_child(margin)
	# A part already done (the story's chapter 3 starts with four on) starts ticked.
	var given := game.gear_given(i, id) and game.fit_part(i, id, false) == ""
	tick.checked = given
	icon.done = given
	p["checks"][id] = given
	p["ticks"][id] = tick
	p["icons"][id] = icon
	p["rows"][id] = row
	p["details"][id] = d
	return row


## What each item checks, for this player's kite, line, spool and today's wind (the match
## may say otherwise: Match.gear_detail).
func _detail(i: int, id: String) -> String:
	return game.gear_detail(i, id, _own_detail(_players[i], id))


func _own_detail(p: Dictionary, id: String) -> String:
	var flyer: Flyer = p["flyer"]
	var kite: KiteType = p.get("kite")
	var spool: SpoolType = p.get("spool")
	match id:
		"spine":
			if kite and kite.festival != "":  # its own frame, described in full
				return kite.assembly[0].to_upper() + kite.assembly.substr(1)
			return "%s: a straight bamboo spine down the middle" % (kite.display_name if kite else "Classic")
		"bow":
			return "Bent bamboo tied across the spine, the paper tight"
		"bridle":
			var b := flyer.kite_settings.bridle_height
			var mark := "the middle mark" if absf(b - 0.5) < 0.04 else ("high on the spine" if b > 0.5 else "low on the spine")
			return "Two strings knotted at %s" % mark
		"line":
			var name := spool.display_name if spool else "Plain Cotton"
			var extra := ", ratchet free" if spool and spool.ratchet else (
				" (sharp manja)" if spool and spool.sharpness_scale > 1.0 else "")
			return "%s%s, knotted to the bridle, %d m out" % [name, extra, roundi(flyer.line_settings.start_length)]
		"tail":
			# The tail tied on: the kite's own (its note), one picked in the workshop (and whether
			# it suits the wind), or the one matched to today's wind.
			var t := flyer.tail if flyer.tail else flyer.flight_tail()
			var what := t.describe()
			what = what[0].to_upper() + what.substr(1)
			if kite and kite.own_tail and kite.tail_choice == null and flyer.tail_override == null:
				return kite.tail_note if kite.tail_note != "" else what
			if (kite and kite.tail_choice) or flyer.tail_override:
				var verdict := ["suits", "is short for", "is heavy for"][flyer.tail_verdict()] as String
				return "%s: it %s %s m/s wind" % [what, verdict, _wind_text()]
			return "Wind %s m/s: %s, matched to it" % [_wind_text(), t.describe()]
	return ""


func _wind_speed() -> float:
	return Wind.current.base_speed() if Wind.current and Wind.current.settings else 0.0


func _wind_text() -> String:
	return "%.1f" % _wind_speed()


## A click on a part: fit it, or take it off again if it is on (only the last one on can come
## off). A refusal (the order) is said under the parts.
func _toggle(i: int, id: String) -> void:
	var p := _players[i]
	if bool(p["ready"]) or _launching or not game.can_tick_gear(i, id):
		return
	var on := not bool(p["checks"][id])
	var why := game.fit_part(i, id) if on else game.remove_part(i, id)
	if why != "":
		_refuse(i, why, p["rows"][id])
		return
	_set_check(i, id, on)


## Show a part on (or off) once the match has it so.
func _set_check(i: int, id: String, on: bool) -> void:
	var p := _players[i]
	p["checks"][id] = on
	p["refusal"] = ""
	(p["ticks"][id] as CheckTick).checked = on
	(p["icons"][id] as PartIcon).done = on
	(p["details"][id] as Label).text = _detail(i, id)
	_show_parts(i)
	if on:
		UiFx.tick()
		var row: Control = p["rows"][id]
		row.pivot_offset = row.size * 0.5
		var tw := create_tween()
		tw.tween_property(row, "scale", Vector2(1.025, 1.025), 0.08)
		tw.tween_property(row, "scale", Vector2.ONE, 0.16)
	_refresh(i)


## The kite in the picture with the parts that are on.
func _show_parts(i: int) -> void:
	var p := _players[i]
	var bits := 0
	for part: String in ITEMS:
		if bool(p["checks"][part]):
			bits |= KiteModel.PART_BITS[part]
	var kp: KitePreview = p["preview"]
	kp.tail = (p["flyer"] as Flyer).flight_tail()
	kp.parts = bits


func _all_checked(i: int) -> bool:
	for id: String in ITEMS:
		if not bool(_players[i]["checks"][id]):
			return false
	return true


## Say why under the parts, in the warning colour, and shake what was refused.
func _refuse(i: int, why: String, shake: Control = null) -> void:
	var p := _players[i]
	p["refusal"] = why
	UiFx.click()
	if shake:
		var x := shake.position.x
		var tw := create_tween()
		for dx: float in [8.0, -7.0, 5.0, -3.0, 0.0]:
			tw.tween_property(shake, "position:x", x + dx, 0.04)
	_refresh(i)


## The match refused the launch (Match.launch_blocked): say why, and the players aren't ready.
func _on_launch_blocked(message: String) -> void:
	_launching = false
	for i in _players.size():
		_players[i]["ready"] = false
		_refuse(i, message)


func _refresh(i: int) -> void:
	var p := _players[i]
	var note: Label = p.get("note")
	if note:
		var why := String(p["refusal"])
		var next := ""
		for id: String in ITEMS:
			if not bool(p["checks"][id]):
				next = id
				break
		note.theme_type_variation = &"WorseLabel" if why != "" else &"DimLabel"
		if why != "":
			note.text = why
		elif next != "":
			note.text = "Next: the %s." % KiteAssembly.NAMES[next]
		else:
			note.text = "Every part on, in order. Ready to launch."
	var go: Button = p.get("ready_button")
	if go == null:
		return
	var done := _all_checked(i) and game.can_start_gear()
	var two := _players.size() > 1
	if two:
		go.disabled = not done
		go.text = "READY!" if bool(p["ready"]) else "READY"  # after UiFx: in capitals like every button
	else:
		var was_disabled := go.disabled
		go.disabled = not done
		if done and was_disabled:
			go.grab_focus()
			go.pivot_offset = go.size * 0.5
			var tw := create_tween()
			tw.tween_property(go, "scale", Vector2(1.08, 1.08), 0.12)
			tw.tween_property(go, "scale", Vector2.ONE, 0.2)


func _on_ready_pressed(i: int) -> void:
	if not _all_checked(i) or _launching or not game.can_start_gear():
		return
	var p := _players[i]
	if _players.size() > 1:
		p["ready"] = not bool(p["ready"])
		_refresh(i)
	else:
		p["ready"] = true
	for q in _players:
		if not bool(q["ready"]):
			return
	_launching = true
	if _players.size() > 1:
		get_tree().create_timer(launch_delay).timeout.connect(game.begin_launch)
	else:
		game.begin_launch()
		# Online the launch waits for the friend's gear check too: say so on the button.
		var wait := game.waiting_text()
		if wait != "":
			var go: Button = _players[i]["ready_button"]
			go.disabled = true
			go.text = wait.to_upper()


func _unhandled_input(event: InputEvent) -> void:
	if game == null or game.phase != Match.Phase.PREP or get_tree().paused:
		return
	if game.prep == Match.Prep.WALK:
		if not game.can_skip_walk():
			return
		for i in maxi(_count_players(), 1):
			if event.is_action_pressed(_prefix_of(i) + "pull"):
				game.skip_walk()
				get_viewport().set_input_as_handled()
				return
		return
	for i in _players.size():
		if not event.is_action_pressed(String(_players[i]["prefix"]) + "pull"):
			continue
		get_viewport().set_input_as_handled()
		if _launching:
			return
		# The next part not yet on that may be fitted now (the story allows one at a time).
		for id: String in ITEMS:
			if not bool(_players[i]["checks"][id]) and game.can_tick_gear(i, id):
				_toggle(i, id)
				return
		if _all_checked(i):
			_on_ready_pressed(i)
		return


## Items the match has done for a player tick themselves, and Start follows whether the
## match lets it be pressed yet.
func _process(_delta: float) -> void:
	if game == null or _panels == null or game.phase != Match.Phase.PREP:
		return
	for i in _players.size():
		for id: String in ITEMS:
			if not bool(_players[i]["checks"][id]) and game.gear_given(i, id) and game.fit_part(i, id, false) == "":
				_set_check(i, id, true)
		var can := game.can_start_gear()
		if can != bool(_players[i]["could_start"]):
			_players[i]["could_start"] = can
			_refresh(i)


func _count_players() -> int:
	return game.human_players().size() if game else 0


func _prefix_of(i: int) -> String:
	var hp := game.human_players() if game else []
	return String(hp[i]["prefix"]) if i < hp.size() else ""


func _key_cap(action: String) -> KeyCap:
	var cap := KeyCap.new()
	cap.key = Hud._keys(action, 1)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return cap


func get_team_color(i: int) -> Color:
	return _root.get_theme_color(&"player_one_text" if i == 0 else &"player_two_text", &"Team")
