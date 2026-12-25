class_name StoryPanel
extends PanelContainer
## The main menu's Story and Safety tabs.
## Story: each chapter's number, title and line, a tick once it's done, PLAY on the next one and
## a lock until the one before is done. Pick a chapter to play the story from there.
## Safety: the kite-safety missions (tuning/safety.tres), each with its title, its goal, where it
## is flown and a tick once done (or the XP it gives the first time). They are optional: all
## are open from the start. Back closes the panel. Menu code only: it reads Profile and calls
## Game.start_story or Game.start_safety.

signal back_pressed

const SCRIPT: StoryScript = preload("res://src/story/story_script.tres")
const SAFETY: SafetySettings = preload("res://tuning/safety.tres")

## One button per chapter.
var rows: Array[Button] = []
## One button per safety mission.
var mission_rows: Array[Button] = []
## "story" or "safety".
var tab := "story"
var _status: Array[Control] = []
var _mission_status: Array[Control] = []
var _back: Button
var _tabs: Dictionary = {}
var _lists: Dictionary = {}
var _sub: Label
var _heading: Label


func _ready() -> void:
	custom_minimum_size = Vector2(760, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	col.add_child(top)
	var heading := Label.new()
	heading.theme_type_variation = &"HeadingLabel"
	heading.text = "Story"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	for id: String in ["story", "safety"]:
		var b := Button.new()
		b.toggle_mode = true
		b.text = "Story" if id == "story" else "Safety"
		b.icon = load("res://assets/ui/icons/%s.png" % ("home" if id == "story" else "warning"))
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(show_tab.bind(id))
		top.add_child(b)
		_tabs[id] = b
	_heading = heading
	_sub = Label.new()
	_sub.theme_type_variation = &"DimLabel"
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_sub)
	var chapters := VBoxContainer.new()
	chapters.add_theme_constant_override("separation", 12)
	col.add_child(chapters)
	for i in SCRIPT.chapters.size():
		chapters.add_child(_row(i))
	_lists["story"] = chapters
	var missions := VBoxContainer.new()
	missions.add_theme_constant_override("separation", 12)
	col.add_child(missions)
	for i in SAFETY.missions.size():
		missions.add_child(_mission_row(i))
	_lists["safety"] = missions
	_back = Button.new()
	_back.theme_type_variation = &"QuietButton"
	_back.text = "Back"
	_back.icon = load("res://assets/ui/icons/back.png")
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(back_pressed.emit)
	col.add_child(_back)
	refresh()
	show_tab("story")


## Show the Story or the Safety tab (`id` "story" or "safety").
func show_tab(id: String) -> void:
	var changed := id != tab
	tab = id if _lists.has(id) else "story"
	for key: String in _lists:
		(_lists[key] as Control).visible = key == tab
		(_tabs[key] as Button).set_pressed_no_signal(key == tab)
		(_tabs[key] as Button).theme_type_variation = &"ChoiceButtonSelected" if key == tab else &"ChoiceButton"
	_heading.text = "Story" if tab == "story" else "Safety"
	if tab == "story":
		_sub.text = "From home to the rooftop and back: five short chapters, each one a real step of flying."
	else:
		_sub.text = "Fly safely near wires, homes and people. Each mission gives %d XP the first time you do it." % SAFETY.xp_reward
	if changed and is_inside_tree():
		UiFx.settle_in(_lists[tab])

## Ticks, locks and PLAY from the saved progress.
func refresh() -> void:
	var done := Profile.story_done
	for i in rows.size():
		var n := i + 1
		var row := rows[i]
		var open := n <= done + 1
		row.disabled = not open
		row.theme_type_variation = &"CardButton" if open else &"CardButtonLocked"
		row.focus_mode = Control.FOCUS_ALL if open else Control.FOCUS_NONE
		var status := _status[i]
		for c in status.get_children():
			c.visible = false
		var which := "done" if n <= done else ("play" if open else "locked")
		(status.get_node(which) as Control).visible = true
		row.tooltip_text = "" if open else "Finish chapter %d first" % (n - 1)


	for i in mission_rows.size():
		var finished := Profile.mission_done(SAFETY.missions[i].id)
		(_mission_status[i].get_node("done") as Control).visible = finished
		(_mission_status[i].get_node("xp") as Control).visible = not finished


## Where the keyboard starts: the next chapter to play (or the first when all are done), or
## the first safety mission not done yet.
func focus_target() -> Control:
	if tab == "safety" and not mission_rows.is_empty():
		for i in mission_rows.size():
			if not Profile.mission_done(SAFETY.missions[i].id):
				return mission_rows[i]
		return mission_rows[0]
	var next := Profile.story_done
	return rows[next] if next < rows.size() else rows[0]


func _mission_row(i: int) -> Button:
	var m := SAFETY.missions[i]
	var row := Button.new()
	row.theme_type_variation = &"CardButton"
	row.custom_minimum_size = Vector2(0, 80)
	row.pressed.connect(Game.start_safety.bind(m.id))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 18)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/icons/%s.png" % ("rooftop" if m.location == "rooftop" else "field"))
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.tooltip_text = Game.LOCATIONS[m.location]["title"] if Game.LOCATIONS.has(m.location) else ""
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	var title := Label.new()
	title.theme_type_variation = &"CardTitleLabel"
	title.text = m.title
	v.add_child(title)
	var line := Label.new()
	line.theme_type_variation = &"DimLabel"
	line.text = m.goal
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.tooltip_text = m.goal
	v.add_child(line)
	h.add_child(v)
	var status := Control.new()
	status.custom_minimum_size = Vector2(84, 0)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_child(_icon("done", "check", get_theme_color(&"ring_color", &"LevelRing")))
	var xp := PanelContainer.new()
	xp.name = "xp"
	xp.theme_type_variation = &"GoldBadgePanel"
	xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var xp_label := Label.new()
	xp_label.theme_type_variation = &"CaptionLabel"
	xp_label.text = "+%d XP" % SAFETY.xp_reward
	xp.add_child(xp_label)
	status.add_child(xp)
	h.add_child(status)
	margin.add_child(h)
	row.add_child(margin)
	mission_rows.append(row)
	_mission_status.append(status)
	return row


func _row(i: int) -> Button:
	var ch := SCRIPT.chapters[i]
	var row := Button.new()
	row.theme_type_variation = &"CardButton"
	row.custom_minimum_size = Vector2(0, 80)
	row.pressed.connect(Game.start_story.bind(i + 1))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 18)
	var number := Label.new()
	number.theme_type_variation = &"BigCardTitleLabel"
	number.text = str(i + 1)
	number.custom_minimum_size = Vector2(36, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(number)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	var title := Label.new()
	title.theme_type_variation = &"CardTitleLabel"
	title.text = ch.title
	v.add_child(title)
	var line := Label.new()
	line.theme_type_variation = &"DimLabel"
	line.text = ch.tagline
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(line)
	h.add_child(v)
	var status := Control.new()
	status.custom_minimum_size = Vector2(64, 0)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_child(_icon("done", "check", get_theme_color(&"ring_color", &"LevelRing")))
	status.add_child(_icon("locked", "locked", Color(1, 1, 1, 0.5)))
	var play := PanelContainer.new()
	play.name = "play"
	play.theme_type_variation = &"TealBadgePanel"
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var play_label := Label.new()
	play_label.theme_type_variation = &"CaptionLabel"
	play_label.text = "PLAY"
	play_label.add_theme_color_override("font_color", get_theme_color(&"font_color", &"TealButton"))
	play.add_child(play_label)
	status.add_child(play)
	h.add_child(status)
	margin.add_child(h)
	row.add_child(margin)
	rows.append(row)
	_status.append(status)
	return row


func _icon(node_name: String, icon: String, tint: Color) -> TextureRect:
	var t := TextureRect.new()
	t.name = node_name
	t.texture = load("res://assets/ui/icons/%s.png" % icon)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.offset_left = 14.0
	t.offset_right = -14.0
	t.offset_top = 14.0
	t.offset_bottom = -14.0
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
