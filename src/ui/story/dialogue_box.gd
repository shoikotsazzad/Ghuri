class_name DialogueBox
extends PanelContainer
## The story's dialogue box: who speaks (in their own colour from the theme), the line typing
## out, the options of a question, and for lines that hold the game a NEXT key cap and a Skip
## button. Remarks made during play show without them. All from the theme (DialoguePanel,
## DialogueSpeaker, DialogueText). It shows what it's given; StoryUi decides what that is.

signal skip_pressed
signal option_picked(index: int)

## Width of the line's text, px: lines wrap inside it.
@export var text_width := 700.0
## A line may take this many rows; more and it doesn't fit (the text-fit test checks).
@export var max_rows := 2

## How fast lines type out, characters per second.
var chars_per_second := 48.0
var _speaker: Label
var _text: Label
var _options: HBoxContainer
var _skip: Button
var _footer: HBoxContainer
var _choose_hint: Control
var _next_label: Label
var _shown := 0.0


func _ready() -> void:
	theme_type_variation = &"DialoguePanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # a click on the box is a pull: it goes on
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.custom_minimum_size = Vector2(0, 34)
	_speaker = Label.new()
	_speaker.theme_type_variation = &"DialogueSpeaker"
	_speaker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_speaker)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(gap)
	_skip = Button.new()
	_skip.theme_type_variation = &"QuietButton"
	_skip.text = "Skip"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(skip_pressed.emit)
	head.add_child(_skip)
	col.add_child(head)
	_text = Label.new()
	_text.theme_type_variation = &"DialogueText"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(text_width, 0)
	# Keep the whole line's layout while it types, so words don't jump to the next row.
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_text)
	_options = HBoxContainer.new()
	_options.add_theme_constant_override("separation", 22)
	_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_options)
	_footer = HBoxContainer.new()
	_footer.alignment = BoxContainer.ALIGNMENT_END
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer.add_theme_constant_override("separation", 8)
	_choose_hint = _hint(_steer_keys(), "CHOOSE")
	_footer.add_child(_choose_hint)
	var next := _hint(Hud._keys("pull", 1), "NEXT")
	_next_label = next.get_child(1) as Label
	_footer.add_child(next)
	col.add_child(_footer)
	set_options(PackedStringArray(), 0)


func _process(delta: float) -> void:
	if not is_typing():
		return
	_shown += chars_per_second * delta
	if _shown >= _text.get_total_character_count():
		_text.visible_characters = -1
	else:
		_text.visible_characters = int(_shown)


## Show a line. `holds`: it holds the game (NEXT and Skip show); false for a remark.
func show_line(speaker: String, text: String, holds: bool) -> void:
	_speaker.text = speaker
	_speaker.visible = speaker != ""
	_speaker.add_theme_color_override("font_color", speaker_color(speaker))
	_text.text = text
	_shown = 0.0
	_text.visible_characters = 0
	_footer.visible = holds
	_skip.visible = holds
	set_options(PackedStringArray(), 0)


## The options of a question under the line (none: an empty list); `selected` is lit.
func set_options(options: PackedStringArray, selected: int) -> void:
	for c in _options.get_children():
		_options.remove_child(c)
		c.queue_free()
	_options.visible = not options.is_empty()
	_choose_hint.visible = not options.is_empty()
	_skip.visible = _skip.visible and options.is_empty()
	if _next_label:
		_next_label.text = "PICK" if not options.is_empty() else "NEXT"
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(180, 52)
		b.pressed.connect(option_picked.emit.bind(i))
		_options.add_child(b)
	select(selected)


## Light option `index`.
func select(index: int) -> void:
	for i in _options.get_child_count():
		(_options.get_child(i) as Button).theme_type_variation = &"CardButtonSelected" if i == index else &"CardButton"


## The line is still typing out.
func is_typing() -> bool:
	return _text.visible_characters >= 0 and _shown < _text.get_total_character_count()


## Show the whole line at once.
func finish_typing() -> void:
	_shown = float(_text.get_total_character_count())
	_text.visible_characters = -1


## Rows `text` takes in the box (the text-fit test: more than max_rows doesn't fit).
func rows_for(text: String) -> int:
	var para := TextParagraph.new()
	para.add_string(text, _text.get_theme_font(&"font"), _text.get_theme_font_size(&"font_size"))
	para.width = text_width
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return para.get_line_count()


## A speaker's colour: the theme's colour under DialogueSpeaker for their name ("LITTLE
## BROTHER" -> little_brother), else the label's own.
func speaker_color(speaker: String) -> Color:
	var key := StringName(speaker.to_lower().replace(" ", "_"))
	if key != &"" and has_theme_color(key, &"DialogueSpeaker"):
		return get_theme_color(key, &"DialogueSpeaker")
	return get_theme_color(&"font_color", &"DialogueSpeaker")


func _hint(key: String, caption: String) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	var cap := KeyCap.new()
	cap.key = key
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	var l := Label.new()
	l.theme_type_variation = &"CaptionLabel"
	l.text = caption
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


static func _steer_keys() -> String:
	return "%s / %s" % [Hud._keys("steer_left", 1), Hud._keys("steer_right", 1)]
