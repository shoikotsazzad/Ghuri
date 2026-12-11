class_name StoryPanel
extends PanelContainer
## The main menu's chapter list: each chapter's number, title and line, a tick once it's done,
## PLAY on the next one and a lock until the one before is done. Pick a chapter to play the
## story from there; Back closes the panel. Menu code only: it reads Profile and calls
## Game.start_story.

signal back_pressed

const SCRIPT: StoryScript = preload("res://src/story/story_script.tres")

## One button per chapter.
var rows: Array[Button] = []
var _status: Array[Control] = []
var _back: Button


func _ready() -> void:
	custom_minimum_size = Vector2(760, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"HeadingLabel"
	heading.text = "Story"
	col.add_child(heading)
	var sub := Label.new()
	sub.theme_type_variation = &"DimLabel"
	sub.text = "From home to the rooftop and back: five short chapters, each one a real step of flying."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	for i in SCRIPT.chapters.size():
		col.add_child(_row(i))
	_back = Button.new()
	_back.theme_type_variation = &"QuietButton"
	_back.text = "Back"
	_back.icon = load("res://assets/ui/icons/back.png")
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(back_pressed.emit)
	col.add_child(_back)
	refresh()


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


## Where the keyboard starts: the next chapter to play (or the first when all are done).
func focus_target() -> Control:
	var next := Profile.story_done
	return rows[next] if next < rows.size() else rows[0]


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
