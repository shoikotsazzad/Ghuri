class_name LocalSetup
extends Control
## Local two-player setup: PLAYER 1 on the left and PLAYER 2 on the right each pick a kite and a
## spool from their own unlocks and their area on the rivalry board, see their own keys, and say
## when they are ready. Each player drives their own panel with their own keys (steer: change,
## reel: kite, spool or area, pull: ready); the mouse works too. Buttons take no keyboard focus, so Space, Enter and the arrows
## (also the menu's accept and move keys) only reach their owner. When both players are ready
## the match starts with each player's gear check. Esc (or Start on a gamepad) goes back.
## Menu code only: it talks to Game (scene flow) and Profile (each player's choices).

## Seconds between both players being ready and the match starting.
@export var start_delay := 0.9

const PREFIXES := ["p1_", "p2_"]
const ROWS := ["kite", "spool", "area"]
const RIVALRY: RivalrySettings = preload("res://tuning/rivalry.tres")
const TIER_NAMES := ["Common", "Rare", "Epic", "Legendary"]
## Each player's control layout: [label, actions].
const CONTROLS := [
	["Pull", ["pull"]], ["Steer", ["steer_left", "steer_right"]], ["Reel in", ["reel"]],
	["Helper", ["helper_launch"]], ["Ratchet", ["ratchet"]],
]

## One entry per player: "kites", "spools" and "areas" (their unlocked items, the rivalry
## board's areas), "kite", "spool" and "area" (index of the chosen one), "row" (0 kite,
## 1 spool, 2 area), "ready", and the widgets.
var _players: Array[Dictionary] = []
var _status: Label
## Time (s, from the engine clock) at which the match starts; -1 while someone isn't ready.
var _start_at := -1.0
var _leaving := false
## The arrow icons (the back arrow, and the same flipped).
var _arrow_icons: Array[Texture2D] = []


func _ready() -> void:
	_build()
	for i in 2:
		for id: String in ROWS:
			_show_item(i, id, false)
		_refresh(i)
	_refresh_status()


# --- Building ----------------------------------------------------------------------

func _build() -> void:
	var back_icon: Texture2D = load("res://assets/ui/icons/back.png")
	var flipped := back_icon.get_image()
	flipped.flip_x()
	_arrow_icons = [back_icon, ImageTexture.create_from_image(flipped)]
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 48.0
	root.offset_right = -48.0
	root.offset_top = 18.0
	root.offset_bottom = -22.0
	root.add_theme_constant_override("separation", 10)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Title.
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "Two Players"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var sub := Label.new()
	sub.theme_type_variation = &"DimLabel"
	sub.text = "%s  ·  pick your kites, spools and areas, then check your gear at the spot" % Game.location_title()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)
	# The two panels, with VS between them.
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)
	for i in 2:
		_players.append(_new_player(i))
	body.add_child(_build_panel(0))
	var vs := Label.new()
	vs.theme_type_variation = &"DisplayLabel"
	vs.text = "VS"
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(vs)
	body.add_child(_build_panel(1))
	# Footer: back, and what happens next.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := Button.new()
	back.theme_type_variation = &"QuietButton"
	back.text = "Back"
	back.icon = load("res://assets/ui/icons/back.png")
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_go_back)
	foot.add_child(back)
	_status = Label.new()
	_status.theme_type_variation = &"ValueLabel"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_status)
	var esc := HBoxContainer.new()
	esc.add_theme_constant_override("separation", 8)
	esc.add_child(_key_cap(Hud._keys("menu", 1)))
	esc.add_child(_caption("BACK"))
	foot.add_child(esc)
	root.add_child(foot)


func _new_player(i: int) -> Dictionary:
	var rec := Profile.player(i)
	var kites: Array[KiteType] = []
	for k in Profile.KITES.kites:
		if k.is_unlocked(rec.xp):
			kites.append(k)
	var spools: Array[SpoolType] = []
	for s in Profile.SPOOLS.spools:
		if s.is_unlocked(rec.xp):
			spools.append(s)
	var areas: Array = RIVALRY.areas.duplicate()
	return {
		"kites": kites, "spools": spools, "areas": areas,
		"kite": maxi(kites.find(rec.selected_kite()), 0),
		"spool": maxi(spools.find(rec.selected_spool()), 0),
		"area": maxi(areas.find(Profile.rivalry_board().area_of(i)), 0),
		"row": 0, "ready": false,
	}


func _build_panel(i: int) -> Control:
	var p := _players[i]
	var prefix: String = PREFIXES[i]
	var team := get_theme_color(&"player_one_text" if i == 0 else &"player_two_text", &"Team")
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"PlayerOnePanel" if i == 0 else &"PlayerTwoPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p["panel"] = panel
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	# Who, and their level.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var ring := LevelRing.new()
	ring.custom_minimum_size = Vector2(58, 58)
	var rec := Profile.player(i)
	ring.level = rec.level()
	var prog := rec.level_progress()
	ring.progress = float(prog.x) / maxf(prog.y, 1.0)
	head.add_child(ring)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", -2)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := Label.new()
	name_label.theme_type_variation = &"BigCardTitleLabel"
	name_label.text = "PLAYER %d" % (i + 1)
	name_label.add_theme_color_override("font_color", team)
	who.add_child(name_label)
	var level := Label.new()
	level.theme_type_variation = &"DimLabel"
	level.text = "Level %d  ·  %s  ·  %d XP" % [rec.level(), LevelBadge.title_for(rec.level()), rec.xp]
	who.add_child(level)
	head.add_child(who)
	var ready_tag := Label.new()
	ready_tag.theme_type_variation = &"BigCardTitleLabel"
	ready_tag.text = "READY!"
	ready_tag.add_theme_color_override("font_color", get_theme_color(&"fill_color", &"CheckTick"))
	ready_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ready_tag)
	p["ready_tag"] = ready_tag
	col.add_child(head)
	# The kite and spool rows.
	for row in ROWS.size():
		col.add_child(_build_row(i, row))
	# Their keys.
	var keys := PanelContainer.new()
	keys.theme_type_variation = &"InsetPanel"
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	for c: Array in CONTROLS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		for action: String in c[1]:
			item.add_child(_key_cap(Hud._keys(prefix + action, 1)))
		var l := Label.new()
		l.theme_type_variation = &"DimLabel"
		l.text = c[0]
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(l)
		grid.add_child(item)
	var pad := Label.new()
	pad.theme_type_variation = &"CaptionLabel"
	pad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pad.text = "OR GAMEPAD %d%s" % [i + 1, "  ·  CONNECTED" if Input.get_connected_joypads().has(i) else ""]
	grid.add_child(pad)
	keys.add_child(grid)
	col.add_child(keys)
	# How to drive the panel, and the ready button.
	var how := HBoxContainer.new()
	how.add_theme_constant_override("separation", 6)
	how.add_child(_key_cap(Hud._keys(prefix + "steer_left", 1)))
	how.add_child(_key_cap(Hud._keys(prefix + "steer_right", 1)))
	how.add_child(_caption("CHANGE   "))
	how.add_child(_key_cap(Hud._keys(prefix + "reel", 1)))
	how.add_child(_caption("KITE / SPOOL / AREA   "))
	how.add_child(_key_cap(Hud._keys(prefix + "pull", 1)))
	how.add_child(_caption("READY"))
	col.add_child(how)
	var go := Button.new()
	go.theme_type_variation = &"TealButton"
	go.focus_mode = Control.FOCUS_NONE
	go.custom_minimum_size = Vector2(0, 52)
	go.pressed.connect(_toggle_ready.bind(i))
	col.add_child(go)
	p["ready_button"] = go
	return panel


## One row (the kite or the spool): arrows either side of a turning preview, the name and a
## line about it. Clicking it makes it the row the keys change.
func _build_row(i: int, row: int) -> Control:
	var p := _players[i]
	var id: String = ROWS[row]
	var card := Button.new()
	card.theme_type_variation = &"CardButton"
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, [132, 104, 62][row])
	card.pressed.connect(_select_row.bind(i, row))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prev := _arrow(0, _step.bind(i, id, -1))
	h.add_child(prev)
	var preview: Control
	if id == "kite":
		var kp := KitePreview.new()
		kp.custom_minimum_size = Vector2(118, 118)
		kp.spin_speed_deg = 28.0
		preview = kp
	elif id == "spool":
		var sp := SpoolPreview.new()
		sp.custom_minimum_size = Vector2(90, 90)
		sp.spin_speed_deg = 28.0
		sp.thread_color = get_theme_color(&"player_one" if i == 0 else &"player_two", &"Team")
		preview = sp
	if preview:
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(preview)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption := _caption("")
	var item_name := Label.new()
	item_name.theme_type_variation = &"CardTitleLabel"
	item_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var about := Label.new()
	about.theme_type_variation = &"DimLabel"
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.max_lines_visible = 2
	about.custom_minimum_size = Vector2(200, 0)
	about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(caption)
	text.add_child(item_name)
	text.add_child(about)
	about.visible = id != "area"  # the area's line is its caption
	h.add_child(text)
	var next := _arrow(1, _step.bind(i, id, 1))
	h.add_child(next)
	margin.add_child(h)
	card.add_child(margin)
	p[id + "_card"] = card
	p[id + "_preview"] = preview
	p[id + "_caption"] = caption
	p[id + "_name"] = item_name
	p[id + "_about"] = about
	p[id + "_arrows"] = [prev, next]
	return card


## A previous (0) or next (1) arrow.
func _arrow(which: int, on_press: Callable) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"QuietButton"
	b.icon = _arrow_icons[which]
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 46)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	return b


func _key_cap(key: String) -> KeyCap:
	var cap := KeyCap.new()
	cap.key = key
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cap


func _caption(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"CaptionLabel"
	l.text = text
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# --- Choosing ----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		_go_back()
		return
	for i in 2:
		var prefix: String = PREFIXES[i]
		var p := _players[i]
		if event.is_action_pressed(prefix + "pull"):
			_toggle_ready(i)
		elif event.is_action_pressed(prefix + "steer_left"):
			_step(i, ROWS[p["row"]], -1)
		elif event.is_action_pressed(prefix + "steer_right"):
			_step(i, ROWS[p["row"]], 1)
		elif event.is_action_pressed(prefix + "reel"):
			_select_row(i, (int(p["row"]) + 1) % ROWS.size())
		else:
			continue
		get_viewport().set_input_as_handled()
		return


## The next or previous kite (or spool) this player has unlocked.
func _step(i: int, id: String, by: int) -> void:
	var p := _players[i]
	if bool(p["ready"]) or _leaving:
		return
	var items: Array = p[id + "s"]
	if items.size() < 2:
		_nudge(p[id + "_card"])
		return
	p["row"] = ROWS.find(id)
	p[id] = posmod(int(p[id]) + by, items.size())
	match id:
		"kite":
			Profile.select_kite(items[p[id]], i)
		"spool":
			Profile.select_spool(items[p[id]], i)
		"area":
			Profile.set_area(i, items[p[id]])
	UiFx.tick()
	_show_item(i, id, true)
	_refresh(i)


func _select_row(i: int, row: int) -> void:
	var p := _players[i]
	if bool(p["ready"]) or _leaving:
		return
	p["row"] = row
	_refresh(i)


func _toggle_ready(i: int) -> void:
	if _leaving:
		return
	var p := _players[i]
	p["ready"] = not bool(p["ready"])
	if p["ready"]:
		UiFx.tick()
		var panel: Control = p["panel"]
		panel.pivot_offset = panel.size * 0.5
		var tw := create_tween()
		tw.tween_property(panel, "scale", Vector2(1.015, 1.015), 0.08)
		tw.tween_property(panel, "scale", Vector2.ONE, 0.16)
	_refresh(i)
	_refresh_status()


func _show_item(i: int, id: String, animate: bool) -> void:
	var p := _players[i]
	var items: Array = p[id + "s"]
	if id == "area":
		var board := Profile.rivalry_board()
		var st := board.standing(i, Profile.rivalry_progress())
		(p["area_caption"] as Label).text = "AREA ON THE RIVALRY BOARD  ·  %s OF %d THIS WEEK" % [
			RivalryScreen._ordinal(st["rank"]).to_upper(), st["of"]]
		(p["area_name"] as Label).text = String(items[p["area"]])
		return
	var item: Resource = items[p[id]]
	(p[id + "_caption"] as Label).text = "%s  ·  %d OF %d UNLOCKED" % [id.to_upper(), int(p[id]) + 1, items.size()]
	(p[id + "_name"] as Label).text = item.display_name
	(p[id + "_about"] as Label).text = "%s  ·  %s" % [TIER_NAMES[item.tier], _about(item, PREFIXES[i])]
	if id == "kite":
		var kp: KitePreview = p["kite_preview"]
		var rec := Profile.player(i)
		kp.kite = PlayerRecord.WORKSHOP.apply(item as KiteType, rec.workshop, Profile.KITES, rec.xp)
		if animate:
			kp.pop()
		_match_colours()
	else:
		(p["spool_preview"] as SpoolPreview).spool = item as SpoolType


## Player 2's kite wears its next colourway when it is the same kite in the same colours as
## player 1's, as it will in the match.
func _match_colours() -> void:
	if _players.size() < 2 or not _players[0].has("kite_preview") or not _players[1].has("kite_preview"):
		return
	var a := (_players[0]["kite_preview"] as KitePreview).kite
	var b := _players[1]["kite_preview"] as KitePreview
	b.second_colours = KiteType.same_colours(a, b.kite)


## One line about a kite (its first sentence) or a spool (its rules).
static func _about(item: Resource, prefix: String) -> String:
	var first := String(item.description).get_slice(". ", 0).trim_suffix(".") + "."
	var s := item as SpoolType
	if s == null:
		return first
	var rules: Array[String] = []
	if s.sharpness_scale > 1.001:
		rules.append("cuts %d%% faster" % roundi((s.sharpness_scale - 1.0) * 100.0))
	if s.early_snap_xp > 0:
		rules.append("-%d XP if your line is cut within %d s" % [s.early_snap_xp, roundi(s.early_snap_seconds)])
	if s.ratchet:
		rules.append("%s locks the drum" % Hud._keys(prefix + "ratchet", 1))
	return first if rules.is_empty() else ", ".join(rules).capitalize().left(1) + ", ".join(rules).substr(1)


func _refresh(i: int) -> void:
	var p := _players[i]
	var ready := bool(p["ready"])
	for row in ROWS.size():
		var id: String = ROWS[row]
		var card: Button = p[id + "_card"]
		card.theme_type_variation = &"CardButtonSelected" if row == int(p["row"]) and not ready else &"CardButton"
		for arrow: Button in p[id + "_arrows"]:
			var items: Array = p[id + "s"]
			arrow.disabled = ready or items.size() < 2
	var go: Button = p["ready_button"]
	# Capitals, as UiFx gives every button (it only does so once, when the button comes in).
	go.text = ("Ready!  (%s to change)" % Hud._keys(PREFIXES[i] + "pull", 1) if ready else "I'm ready").to_upper()
	(p["ready_tag"] as Control).visible = ready


func _refresh_status() -> void:
	var waiting: Array[String] = []
	for i in 2:
		if not bool(_players[i]["ready"]):
			waiting.append("Player %d" % (i + 1))
	if waiting.is_empty():
		_status.text = "Both ready: off to the %s!" % Game.location_title().to_lower()
		_start_at = Time.get_ticks_msec() / 1000.0 + start_delay
	else:
		_status.text = "Waiting for %s" % " and ".join(waiting)
		_start_at = -1.0


func _process(_delta: float) -> void:
	if _start_at > 0.0 and not _leaving and Time.get_ticks_msec() / 1000.0 >= _start_at:
		_leaving = true
		Game.start_local_match(Game.selected_location)


func _go_back() -> void:
	if _leaving:
		return
	_leaving = true
	Game.go_to_menu()


func _nudge(c: Control) -> void:
	var tw := create_tween()
	var x := c.position.x
	tw.tween_property(c, "position:x", x + 6.0, 0.05)
	tw.tween_property(c, "position:x", x - 6.0, 0.08)
	tw.tween_property(c, "position:x", x, 0.05)


## Player `i`'s chosen kite, spool and area (for tests).
func choice(i: int) -> Dictionary:
	var p := _players[i]
	return {"kite": p["kites"][p["kite"]], "spool": p["spools"][p["spool"]], "area": p["areas"][p["area"]],
		"row": p["row"], "ready": p["ready"]}
