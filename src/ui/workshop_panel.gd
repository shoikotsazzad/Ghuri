class_name WorkshopPanel
extends VBoxContainer
## The kite shop's Workshop tab: a row of choices each for the frame, the paper and the tail
## (tuning/workshop.tres). Picking one changes `build` and emits `changed`; the shop shows the
## kite with the build on it and the effect line, and saves it. Paper colourways open with
## their kites; a locked one emits `locked_picked` with the reason.
## Menu code only: it reads the workshop catalog and the kite catalog.

signal changed(build: Dictionary)
signal locked_picked(text: String)

const WORKSHOP: WorkshopCatalog = preload("res://tuning/workshop.tres")
const LOCK_ICON := preload("res://assets/ui/icons/locked.png")
const ROWS := [["frame", "FRAME"], ["paper", "PAPER"], ["tail", "TAIL"]]

## The build being made ({"frame", "paper", "tail"}).
var build: Dictionary = WorkshopCatalog.STANDARD.duplicate()

var _kites: KiteCatalog
var _base: KiteType
var _xp := 0
## key -> {id -> Button}
var _buttons := {}
## key -> the Label under the row
var _about := {}
var _title: Label


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL


## Shows the rows for `base` (the kite in use) starting from `start`.
func setup(start: Dictionary, base: KiteType, kites: KiteCatalog, xp: int) -> void:
	_kites = kites
	_base = base
	_xp = xp
	build = WORKSHOP.clean(start, kites, xp)
	if get_child_count() == 0:
		_build_rows()
	_title.text = "Building on your %s" % base.display_name
	_fill_papers()
	_refresh()


## Sets one choice (as a click would). Locked papers are refused.
func choose(key: String, id: String) -> void:
	if key == "paper" and not WORKSHOP.paper_open(id, _kites, _xp):
		var k := _kites.find(id)
		locked_picked.emit("The %s colours open with the %s, at %s XP." % [k.display_name, k.display_name,
			_thousands(k.xp_required)])
		return
	if String(build.get(key, "")) == id:
		return
	build[key] = id
	_refresh()
	changed.emit(build)


## Back to the standard frame, the kite's own paper and the paper flap.
func reset() -> void:
	build = WORKSHOP.clean(WorkshopCatalog.STANDARD, _kites, _xp)
	_refresh()
	changed.emit(build)


## The option button for a choice (tests and screenshots).
func button(key: String, id: String) -> Button:
	return (_buttons.get(key, {}) as Dictionary).get(id)


func _build_rows() -> void:
	var head := HBoxContainer.new()
	add_child(head)
	_title = Label.new()
	_title.theme_type_variation = &"CardTitleLabel"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var reset_button := Button.new()
	reset_button.theme_type_variation = &"QuietButton"
	reset_button.text = "Standard build"
	reset_button.pressed.connect(reset)
	head.add_child(reset_button)
	var note := Label.new()
	note.theme_type_variation = &"DimLabel"
	note.text = "Your build goes on whichever kite you fly. Every gain costs something."
	add_child(note)
	for row: Array in ROWS:
		var key: String = row[0]
		var label := Label.new()
		label.theme_type_variation = &"SectionLabel"
		label.text = row[1]
		add_child(label)
		var flow := HFlowContainer.new()
		flow.name = key.capitalize() + "Row"
		flow.add_theme_constant_override(&"h_separation", 8)
		flow.add_theme_constant_override(&"v_separation", 8)
		add_child(flow)
		_buttons[key] = {}
		if key != "paper":
			var parts: Array[WorkshopPart] = WORKSHOP.frames if key == "frame" else WORKSHOP.tails
			for part in parts:
				_add_option(flow, key, part.id, part.display_name)
		var about := Label.new()
		about.theme_type_variation = &"DimLabel"
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(about)
		_about[key] = about


func _add_option(flow: HFlowContainer, key: String, id: String, text: String) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"ChoiceButton"
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.set_meta("card", true)  # ButtonFx: a card's sheen (cut corners, no slant)
	b.pressed.connect(choose.bind(key, id))
	flow.add_child(b)
	(_buttons[key] as Dictionary)[id] = b
	return b


## Paper buttons: the kite's own colours, then every regular kite's colourway, each with a small
## kite in those colours (locked ones in shadow, with a lock).
func _fill_papers() -> void:
	var flow := get_node("PaperRow") as HFlowContainer
	for c in flow.get_children():
		c.queue_free()
	_buttons["paper"] = {}
	var entries: Array = [["", "Own colours", _base]]
	for k in WORKSHOP.papers(_kites):
		entries.append([k.id, k.display_name, k])
	for e: Array in entries:
		var k: KiteType = e[2]
		var open := WORKSHOP.paper_open(e[0], _kites, _xp)
		var b := _add_option(flow, "paper", e[0], "")
		b.custom_minimum_size = Vector2(104, 88)
		b.tooltip_text = e[1]
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 5
		box.offset_right = -5
		box.offset_top = 6
		box.offset_bottom = -6
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(box)
		var icon := KiteIcon.new()
		icon.custom_minimum_size = Vector2(0, 36)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c := k.colours()
		icon.body_color = c[0] if open else c[0].darkened(0.7)
		icon.top_color = c[1] if open else c[1].darkened(0.7)
		box.add_child(icon)
		var name_label := Label.new()
		name_label.theme_type_variation = &"CaptionLabel"
		name_label.text = String(e[1]).to_upper()
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.max_lines_visible = 2
		name_label.custom_minimum_size = Vector2(90, 0)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_label)
		if not open:
			var lock := TextureRect.new()
			lock.texture = LOCK_ICON
			lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			lock.size = Vector2(20, 20)
			lock.position = Vector2(78, 6)
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(lock)


func _refresh() -> void:
	for key: String in _buttons:
		var chosen := String(build.get(key, ""))
		for id: String in _buttons[key]:
			var b: Button = _buttons[key][id]
			var locked := key == "paper" and not WORKSHOP.paper_open(id, _kites, _xp)
			b.theme_type_variation = &"ChoiceButtonLocked" if locked \
				else (&"ChoiceButtonSelected" if id == chosen else &"ChoiceButton")
	var f := WORKSHOP.frame(build["frame"])
	var t := WORKSHOP.tail(build["tail"])
	_about["frame"].text = "%s  (%s)" % [f.description, WorkshopCatalog.effect_text(f.effect())] \
		if f.effect() != Vector3i.ZERO else f.description
	_about["tail"].text = "%s  (%s)" % [t.description, WorkshopCatalog.effect_text(t.effect())] \
		if t.effect() != Vector3i.ZERO else t.description
	var paper := String(build["paper"])
	_about["paper"].text = "Your %s's own colours. Paper is looks only." % _base.display_name if paper == "" \
		else "Paper in the colours of the %s. Paper is looks only." % _kites.find(paper).display_name


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
