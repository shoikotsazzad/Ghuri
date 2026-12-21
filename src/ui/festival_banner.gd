class_name FestivalBanner
extends Button
## The main menu's festival banner. While a festival is on: its name, "festival kites
## unlocked" and a live countdown to the end. In the days before one: when it starts.
## Otherwise it's hidden. A click opens the festival kites in the shop. It only reads
## Festivals.

## The kite icon's size, px.
@export var kite_size := 84.0

var _name: Label
var _note: Label
var _clock: Label
var _kite: KitePreview
var _shown := ""


func _ready() -> void:
	theme_type_variation = &"FestivalBanner"
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 34.0
	row.offset_right = -34.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	_kite = KitePreview.new()
	_kite.custom_minimum_size = Vector2(kite_size, kite_size)
	_kite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kite.sway_deg = 9.0
	row.add_child(_kite)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", -2)
	row.add_child(col)
	_name = _label(col, &"FestivalName")
	_note = _label(col, &"FestivalNote")
	_clock = _label(col, &"FestivalClock")
	Festivals.changed.connect(refresh)
	refresh()


func _label(parent: Control, type: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = type
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _process(_delta: float) -> void:
	if Festivals.current == null:
		return
	var left := Festivals.seconds_left()
	if left <= 0.0:
		Festivals.check()  # it just ended: this refreshes
		return
	_clock.text = "ENDS IN " + Festivals.countdown(left)


## The banner's words: name, note and countdown (for the tests).
func words() -> PackedStringArray:
	return PackedStringArray([_name.text, _note.text, _clock.text])


func refresh() -> void:
	var on := Festivals.current
	var e := on if on else Festivals.coming()
	visible = e != null
	if e == null:
		return
	_name.text = e.display_name
	if on:
		_note.text = "Festival kites unlocked"
		_clock.text = "ENDS IN " + Festivals.countdown(Festivals.seconds_left())
	else:
		var d := Festivals.days_until(e)
		_note.text = e.tagline
		_clock.text = "STARTS TOMORROW" if d == 1 else "STARTS IN %d DAYS" % d
	tooltip_text = "See the festival kites"
	if _shown == e.id:
		return
	_shown = e.id
	for k in Profile.KITES.kites:
		if k.festival == e.id:
			_kite.kite = k
			break
	_tint(e.color)


## The accent bar and the edge take the festival's colour.
func _tint(color: Color) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		remove_theme_stylebox_override(state)
		var box := get_theme_stylebox(state).duplicate(true) as LayeredStyleBox
		if box == null:
			continue
		for i in box.layers.size():
			var flat := box.layers[i] as StyleBoxFlat
			if flat and not flat.draw_center and flat.border_width_left > 0:
				box.layers[i] = flat.duplicate()
				(box.layers[i] as StyleBoxFlat).border_color = Color(color, flat.border_color.a)
		add_theme_stylebox_override(state, box)
