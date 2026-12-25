class_name LicencesPanel
extends CenterContainer
## The licences page, opened from Settings: Godot Engine's licence and copyright notice, the
## third-party code inside the engine (from Engine), the game's assets and the online client
## (from assets/CREDITS.md), and the full licence texts. The engine's MIT licence asks that its
## notice goes with the game; this is where it goes.

signal back_pressed

## The Back button (for focus).
var back: Button
var _text: RichTextLabel
var _filled := false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 640)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"HeadingLabel"
	heading.text = "Licences"
	col.add_child(heading)
	var sub := Label.new()
	sub.theme_type_variation = &"SubtitleLabel"
	sub.text = "Ghuri is made with Godot Engine and free fonts, textures and sounds. Their notices:"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	_text = RichTextLabel.new()
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size = Vector2(0, 420)
	_text.focus_mode = Control.FOCUS_ALL
	_text.selection_enabled = false
	col.add_child(_text)
	back = Button.new()
	back.theme_type_variation = &"QuietButton"
	back.text = "Back"
	back.icon = load("res://assets/ui/icons/back.png")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(back_pressed.emit)
	col.add_child(back)


## Shows the page (the text is put together the first time).
func open() -> void:
	if not _filled:
		_filled = true
		_text.text = notices()
	visible = true
	_text.scroll_to_line(0)
	back.grab_focus()


## The whole text of the page.
static func notices() -> String:
	var out := PackedStringArray()
	out.append("GODOT ENGINE")
	out.append("This game uses Godot Engine, available under the following licence:\n")
	out.append(Engine.get_license_text())
	out.append("THIRD-PARTY CODE IN GODOT ENGINE")
	for item: Dictionary in Engine.get_copyright_info():
		for part: Dictionary in item["parts"]:
			out.append("%s: %s (%s)" % [item["name"], "; ".join(part["copyright"]), part["license"]])
	out.append("")
	out.append("FONTS, TEXTURES, SKIES, MUSIC, SOUNDS AND THE ONLINE CLIENT")
	out.append_array(_asset_lines())
	out.append("")
	out.append("LICENCE TEXTS")
	var info := Engine.get_license_info()
	for name: String in info:
		out.append("%s\n\n%s\n" % [name, info[name]])
	return "\n".join(out)


## The rows of assets/CREDITS.md as plain lines: "what: author, licence, source".
static func _asset_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	var text := FileAccess.get_file_as_string("res://assets/CREDITS.md")
	for row in text.split("\n"):
		if not row.begins_with("| ") or row.begins_with("| Asset |"):
			continue
		var cells := row.trim_prefix("|").trim_suffix("|").split("|")
		if cells.size() >= 5:
			lines.append("%s: %s, %s, %s" % [cells[0].strip_edges(), cells[2].strip_edges(),
				cells[3].strip_edges(), cells[4].strip_edges()])
	lines.append("Music: \"Dhaka\" and \"Vadodora Chill Mix\" by Kevin MacLeod (incompetech.com), licensed under Creative Commons: By Attribution 4.0 (http://creativecommons.org/licenses/by/4.0/).")
	lines.append("Everything else (the characters, icons, foliage and the rest) was made for the game.")
	return lines
