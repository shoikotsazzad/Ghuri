class_name RivalryScreen
extends Control
## The neighbourhood rivalry board: this week's four boards (most cuts, longest flight, most
## wins, best recovery), area against area, and the "Your area" card with its title, overall
## rank and place on each board, and where it finished last week. Each player picks their area
## here (Player 1, and Player 2 for local matches). The other areas are AI neighbourhoods,
## labelled AI, new every Monday.
## Menu code only: it reads and sets Profile's rivalry board and calls Game to go back.

const SETTINGS: RivalrySettings = preload("res://tuning/rivalry.tres")
const ORDINALS := ["1st", "2nd", "3rd"]

var _board: RivalryBoard
var _area_box: VBoxContainer
## Category id -> its card's row list (VBoxContainer).
var _lists := {}
var _countdown: Label


func _ready() -> void:
	%BackButton.pressed.connect(Game.go_to_menu)
	_area_box = VBoxContainer.new()
	_area_box.add_theme_constant_override(&"separation", 8)
	%AreaPanel.add_child(_area_box)
	for c: Dictionary in RivalryBoard.CATEGORIES:
		var card := PanelContainer.new()
		card.theme_type_variation = &"InsetPanel"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		%Boards.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override(&"separation", 2)
		card.add_child(col)
		var head := Label.new()
		head.theme_type_variation = &"SectionLabel"
		head.text = String(c["name"]).to_upper()
		col.add_child(head)
		_lists[c["id"]] = col
	if Game.flags.has("rivalry-demo") and not Profile.can_save():
		# Dev shots (with --dev-xp, so nothing is saved): a few matches this week.
		var b := Profile.rivalry_board()
		b.add_match(0, 3, true, 96.0, 9.4)
		b.add_match(0, 2, true, 74.0, 11.2)
		b.add_match(0, 1, false, 58.0, -1.0)
		b.set_area(1, "Station Road")
		b.add_match(1, 1, false, 41.0, 13.6)
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()


func _process(_delta: float) -> void:
	if _countdown and is_instance_valid(_countdown):
		_countdown.text = _week_text()


## Builds everything again from the board (after a pick, or a new week).
func refresh() -> void:
	_board = Profile.rivalry_board()
	var progress := Profile.rivalry_progress()
	var rows := _board.rows(progress)
	%Week.text = _week_text()
	for c: Dictionary in RivalryBoard.CATEGORIES:
		_fill_board(c, RivalryBoard.ranked(rows, c["id"]))
	_fill_area(progress)


## "Week of Monday 21 December - a new board in 2 DAYS 04:10:00".
func _week_text() -> String:
	var b := _board if _board else Profile.rivalry
	var monday := Time.get_unix_time_from_datetime_string(b.week_start) if b.week_start != "" else 0
	var left := float(monday + 7 * RivalryBoard.DAY) - Festivals.now()
	var d := Time.get_datetime_dict_from_unix_time(monday)
	return "Week of Monday %d %s  ·  a new board in %s" % [d["day"], _month(d["month"]),
		Festivals.countdown(left).to_lower()]


func _fill_board(c: Dictionary, order: Array[Dictionary]) -> void:
	var col: VBoxContainer = _lists[c["id"]]
	for i in range(col.get_child_count() - 1, 0, -1):
		var old := col.get_child(i)
		col.remove_child(old)
		old.queue_free()
	for i in order.size():
		var r := order[i]
		var mine: bool = not r["ai"]
		var row := PanelContainer.new()
		row.theme_type_variation = &"BoardRowMinePanel" if mine else &"BoardRowPanel"
		row.name = "Row%d" % (i + 1)
		row.set_meta("area", r["area"])
		row.set_meta("ai", r["ai"])
		col.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override(&"separation", 8)
		row.add_child(h)
		var rank := Label.new()
		rank.theme_type_variation = &"TealLabel" if mine else &"DimLabel"
		rank.text = str(i + 1)
		rank.custom_minimum_size = Vector2(22, 0)
		h.add_child(rank)
		var name_label := Label.new()
		name_label.theme_type_variation = &"BodyLabel"
		name_label.text = r["area"]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		h.add_child(name_label)
		if r["ai"]:
			h.add_child(_tag("AI", &"BadgePanel"))
		else:
			for slot: int in r["slots"]:
				h.add_child(_tag(_who(slot), &"TealBadgePanel"))
		var value := Label.new()
		value.theme_type_variation = &"BodyLabel"
		value.text = RivalryBoard.value_text(c["id"], float(r[c["id"]]))
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size = Vector2(70, 0)
		h.add_child(value)


## The "Your area" card: Player 1's area, title and rank (and Player 2's when they have one),
## the place on each board, last week, and the area pickers.
func _fill_area(progress: float) -> void:
	for c in _area_box.get_children():
		_area_box.remove_child(c)
		c.queue_free()  # a picker's button may be the one being pressed
	var caption := Label.new()
	caption.theme_type_variation = &"CaptionLabel"
	caption.text = "YOUR AREA"
	_area_box.add_child(caption)
	var st := _board.standing(0, progress)
	var area := Label.new()
	area.name = "AreaName"
	area.theme_type_variation = &"BigCardTitleLabel"
	area.text = String(st["area"]).to_upper()
	_area_box.add_child(area)
	var rank_row := HBoxContainer.new()
	rank_row.add_theme_constant_override(&"separation", 14)
	_area_box.add_child(rank_row)
	var rank := Label.new()
	rank.name = "Rank"
	rank.theme_type_variation = &"DisplayLabel"
	rank.text = "#%d" % st["rank"]
	rank_row.add_child(rank)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	rank_row.add_child(words)
	var title := Label.new()
	title.name = "Title"
	title.theme_type_variation = &"GoldLabel"
	title.text = String(st["title"]).to_upper()
	words.add_child(title)
	var of := Label.new()
	of.theme_type_variation = &"DimLabel"
	of.text = "%s of %d areas this week" % [_ordinal(st["rank"]), st["of"]]
	words.add_child(of)
	var ranks: Dictionary = st["ranks"]
	var my_row := {}
	for r in _board.rows(progress):
		if r["area"] == st["area"]:
			my_row = r
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 18)
	_area_box.add_child(grid)
	for c: Dictionary in RivalryBoard.CATEGORIES:
		var n := Label.new()
		n.theme_type_variation = &"BodyLabel"
		n.text = c["name"]
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(n)
		var v := Label.new()
		v.theme_type_variation = &"TealLabel"
		# No recovery this week: no place on that board yet.
		var none: bool = c["id"] == "best_recovery" and float(my_row.get("best_recovery", -1.0)) < 0.0
		v.text = "-" if none else _ordinal(int(ranks.get(c["id"], 0)))
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(v)
	var last := Label.new()
	last.name = "LastWeek"
	last.theme_type_variation = &"DimLabel"
	last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lw: Dictionary = _board.last_week[0]
	if not lw.is_empty():
		last.text = "Last week: %s of %d in %s, %s." % [_ordinal(int(lw["rank"])), int(lw["of"]), lw["area"], lw["title"]]
	elif int(_board.mine[0]["matches"]) == 0:
		last.text = "Play matches this week to move %s up the boards." % st["area"]
	else:
		last.text = "Your first week on the board: %d match%s so far." % [int(_board.mine[0]["matches"]),
			"" if int(_board.mine[0]["matches"]) == 1 else "es"]
	_area_box.add_child(last)
	_area_box.add_child(_picker(0))
	if _board.has_picked(1) or int(_board.mine[1]["matches"]) > 0:
		var st2 := _board.standing(1, progress)
		var p2 := Label.new()
		p2.theme_type_variation = &"DimLabel"
		p2.text = "Player 2: %s, %s of %d (%s)" % [st2["area"], _ordinal(st2["rank"]), st2["of"], st2["title"]]
		_area_box.add_child(p2)
	_area_box.add_child(_picker(1))


## "PLAYER 1'S AREA  <  Riverside  >": steps through the areas.
func _picker(slot: int) -> Control:
	var box := VBoxContainer.new()
	box.name = "Picker%d" % (slot + 1)
	box.add_theme_constant_override(&"separation", 0)
	var head := Label.new()
	head.theme_type_variation = &"SectionLabel"
	head.text = "PLAYER %d'S AREA" % (slot + 1)
	box.add_child(head)
	var row := HBoxContainer.new()
	box.add_child(row)
	var prev := Button.new()
	prev.theme_type_variation = &"QuietButton"
	prev.text = "<"
	prev.name = "Prev"
	prev.pressed.connect(step_area.bind(slot, -1))
	row.add_child(prev)
	var name_label := Label.new()
	name_label.theme_type_variation = &"ValueLabel"
	name_label.text = _board.area_of(slot) if _board.has_picked(slot) or slot == 0 else "Not picked yet"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var next := Button.new()
	next.theme_type_variation = &"QuietButton"
	next.text = ">"
	next.name = "Next"
	next.pressed.connect(step_area.bind(slot, 1))
	row.add_child(next)
	return box


## Moves a player to the next or previous area (as the picker's arrows do).
func step_area(slot: int, dir: int) -> void:
	var areas := SETTINGS.areas
	var i := areas.find(_board.area_of(slot))
	Profile.set_area(slot, areas[posmod(i + dir, areas.size())])
	refresh()
	UiFx.settle_in(%AreaPanel)
	UiFx.settle_in(%Boards.get_parent() as Control)


func _tag(text: String, style: StringName) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = style
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := Label.new()
	l.theme_type_variation = &"CaptionLabel"
	l.text = text
	p.add_child(l)
	return p


static func _who(slot: int) -> String:
	return "YOU" if slot == 0 else "P2"


static func _ordinal(n: int) -> String:
	if n <= 0:
		return "-"
	if n % 100 >= 11 and n % 100 <= 13:
		return "%dth" % n
	return ORDINALS[n % 10 - 1] if n % 10 >= 1 and n % 10 <= 3 else "%dth" % n


static func _month(m: int) -> String:
	return ["January", "February", "March", "April", "May", "June", "July", "August", "September",
		"October", "November", "December"][clampi(m - 1, 0, 11)]
