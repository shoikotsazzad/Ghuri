class_name WorkshopPanel
extends VBoxContainer
## The kite shop's Workshop tab: a row of choices each for the frame, the paper (the kite's
## own colourways) and the tail (tuning/workshop.tres), and under the tail its size (how many
## ribbons and how long, or how many bows) inside the kite's own ranges. Picking one changes
## `build` and emits `changed`; the shop shows the kite with the build on it and the effect
## line, and saves it. A tail the kite can't carry emits `locked_picked` with the reason.
## Menu code only: it reads the workshop catalog and the kite catalog.

signal changed(build: Dictionary)
signal locked_picked(text: String)

const WORKSHOP: WorkshopCatalog = preload("res://tuning/workshop.tres")
const ROWS := [["frame", "FRAME"], ["paper", "PAPER"], ["tail", "TAIL"]]

## The build being made ({"frame", "paper", "tail", "tail_count", "tail_length"}).
var build: Dictionary = WorkshopCatalog.STANDARD.duplicate()

var _kites: KiteCatalog
var _base: KiteType
var _xp := 0
## key -> {id -> Button}
var _buttons := {}
## key -> the Label under the row
var _about := {}
var _title: Label
var _size_row: HFlowContainer


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL


## Shows the rows for `base` (the kite in use) starting from `start`.
func setup(start: Dictionary, base: KiteType, kites: KiteCatalog, xp: int) -> void:
	_kites = kites
	_base = base
	_xp = xp
	build = WORKSHOP.clean(start)
	if get_child_count() == 0:
		_build_rows()
	_title.text = "Building on your %s" % base.display_name
	_fill_papers()
	_fit_size()
	_refresh()


## Sets one choice (as a click would). A tail the kite can't carry is refused.
func choose(key: String, id: String) -> void:
	if key == "tail" and not WORKSHOP.tail_open(id, _base):
		locked_picked.emit("The %s can't carry %s." % [_base.display_name,
			"a bow chain" if WORKSHOP.tail(id).tail == WorkshopPart.Tail.BOW_CHAIN else "that tail"])
		return
	if String(build.get(key, "")) == id:
		return
	build[key] = id
	if key == "tail":
		# A newly picked tail starts at its own size, fitted to this kite.
		var part := WORKSHOP.tail(id)
		build["tail_count"] = part.start_count
		build["tail_length"] = part.start_length
		build = WORKSHOP.clean(build)
		_fit_size()
	_refresh()
	changed.emit(build)


## Sets the tail's size: how many ribbons or bows, and each ribbon's length (0: keep it).
func choose_size(count: int, length := 0.0) -> void:
	if count > 0:
		build["tail_count"] = count
	if length > 0.0:
		build["tail_length"] = length
	_fit_size()
	_refresh()
	changed.emit(build)


## Back to the standard frame, the kite's own paper and the tail matched to the wind.
func reset() -> void:
	build = WORKSHOP.clean(WorkshopCatalog.STANDARD)
	_refresh()
	changed.emit(build)


## The option button for a choice (tests and screenshots). Sizes are under "size", with ids
## like "count_2" and "length_1.5".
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
		var flow := _flow(key.capitalize() + "Row")
		add_child(flow)
		_buttons[key] = {}
		if key != "paper":
			var parts: Array[WorkshopPart] = WORKSHOP.frames if key == "frame" else WORKSHOP.tails
			for part in parts:
				_add_option(flow, key, part.id, part.display_name)
		if key == "tail":
			_size_row = _flow("TailSizeRow")
			add_child(_size_row)
			_buttons["size"] = {}
		var about := Label.new()
		about.theme_type_variation = &"DimLabel"
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(about)
		_about[key] = about


func _flow(node_name: String) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.name = node_name
	flow.add_theme_constant_override(&"h_separation", 8)
	flow.add_theme_constant_override(&"v_separation", 8)
	return flow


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


## Paper buttons: the kite's colourways, its own first, each with a small kite in those
## colours.
func _fill_papers() -> void:
	var flow := get_node("PaperRow") as HFlowContainer
	for c in flow.get_children():
		flow.remove_child(c)
		c.queue_free()
	_buttons["paper"] = {}
	var variants := WORKSHOP.papers(_base)
	for i in variants.size():
		var v := variants[i]
		var id := "" if i == 0 else str(i)
		var b := _add_option(flow, "paper", id, "")
		b.custom_minimum_size = Vector2(156, 96)
		b.tooltip_text = v.display_name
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
		icon.body_color = v.body_color
		icon.top_color = v.top_color
		box.add_child(icon)
		var name_label := Label.new()
		name_label.theme_type_variation = &"CaptionLabel"
		name_label.text = ("Own colours" if i == 0 else v.display_name).to_upper()
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.max_lines_visible = 3
		name_label.custom_minimum_size = Vector2(142, 0)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_label)


## Puts the tail's count and length inside the kite's ranges.
func _fit_size() -> void:
	if _base == null:
		return
	var t := WORKSHOP.tail_of(build, _base)
	if t == null or t.style == KiteTail.Style.FLAP:
		return
	build["tail_count"] = t.count
	build["tail_length"] = t.length


## The size buttons for the tail picked: ribbons (how many, how long) or bows (how many).
func _fill_sizes() -> void:
	for c in _size_row.get_children():
		_size_row.remove_child(c)
		c.queue_free()
	_buttons["size"] = {}
	var part := WORKSHOP.tail(String(build["tail"]))
	var t := WORKSHOP.tail_of(build, _base)
	_size_row.visible = t != null and t.style != KiteTail.Style.FLAP
	if not _size_row.visible:
		return
	var ribbons := part.tail == WorkshopPart.Tail.RIBBONS
	var counts := _base.ribbon_count if ribbons else _base.bow_count
	for n in range(maxi(counts.x, 1), counts.y + 1):
		var word := ("%d ribbon" % n if n == 1 else "%d ribbons" % n) if ribbons else "%d bows" % n
		var b := _size_button("count_%d" % n, word, t.count == n)
		b.pressed.connect(choose_size.bind(n, 0.0))
	if ribbons:
		var m := _base.ribbon_length.x
		while m <= _base.ribbon_length.y + 0.001:
			var b := _size_button("length_%.1f" % m, "%.1f m" % m, is_equal_approx(t.length, m))
			b.pressed.connect(choose_size.bind(0, m))
			m += 0.5


func _size_button(id: String, text: String, chosen: bool) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"ChoiceButtonSelected" if chosen else &"ChoiceButton"
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.set_meta("card", true)
	_size_row.add_child(b)
	(_buttons["size"] as Dictionary)[id] = b
	return b


func _refresh() -> void:
	for key: String in ["frame", "paper", "tail"]:
		var chosen := String(build.get(key, ""))
		for id: String in _buttons[key]:
			var b: Button = _buttons[key][id]
			var locked := key == "tail" and not WORKSHOP.tail_open(id, _base)
			b.theme_type_variation = &"ChoiceButtonLocked" if locked \
				else (&"ChoiceButtonSelected" if id == chosen else &"ChoiceButton")
			# "No tail" only for a kite that may drop its flap.
			if key == "tail":
				b.visible = WORKSHOP.tail(id).tail != WorkshopPart.Tail.NONE or _base.flap_optional
	_fill_sizes()
	var f := WORKSHOP.frame(build["frame"])
	var part := WORKSHOP.tail(build["tail"])
	_about["frame"].text = "%s  (%s)" % [f.description, WorkshopCatalog.effect_text(f.effect())] \
		if f.effect() != Vector3i.ZERO else f.description
	var t := WORKSHOP.tail_of(build, _base)
	if t == null:
		_about["tail"].text = part.description if _base.own_tail == null \
			else "Its own tail: %s." % _base.own_tail.describe()
	else:
		var e := WorkshopCatalog.tail_effect(_base, t)
		var tied := "%s Tied on: %s." % [part.description, t.describe()]
		_about["tail"].text = "%s  (%s)" % [tied, WorkshopCatalog.effect_text(e)] if e != Vector3i.ZERO else tied
	var paper := String(build["paper"])
	var v: KiteVariant = _base.variants[paper.to_int()] if paper != "" and WORKSHOP.paper_open(paper, _base) else null
	_about["paper"].text = "Your %s's own colours. The paper changes the look only." % _base.display_name \
		if v == null else "Your %s in %s. The paper changes the look only." % [_base.display_name,
			v.display_name.to_lower()]
