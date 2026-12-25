class_name ChapterCard
extends Control
## A story card: "CHAPTER 3" (Bebas), the chapter's title (Shrikhand) and one line (Roboto)
## on a slanted band that slashes in like the match banners. Also "CHAPTER 3 COMPLETE" and the
## story's last card. From the theme (DimPanel, BannerPlate, ChapterNumber, ChapterTitle,
## ChapterLine).

## Extra band beyond the words, px (each side, and above and below).
@export var band_margin := Vector2(150, 26)

var _dim: Panel
var _band: Panel
var _col: VBoxContainer
var _number: Label
var _title: Label
var _line: Label
var _tween: Tween
var _hiding := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = Panel.new()
	_dim.theme_type_variation = &"DimPanel"
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_band = Panel.new()
	_band.theme_type_variation = &"BannerPlate"
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_band)
	_col = VBoxContainer.new()
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_theme_constant_override("separation", 0)
	add_child(_col)
	_number = _label(&"ChapterNumber")
	_title = _label(&"ChapterTitle")
	_line = _label(&"ChapterLine")
	visible = false


func _process(_delta: float) -> void:
	if not visible:
		return
	_col.size = _col.get_combined_minimum_size()
	_col.position = (size - _col.size) * 0.5
	_band.size = _col.size + band_margin * 2.0
	_band.position = _col.position - band_margin
	_band.pivot_offset = Vector2(0.0, _band.size.y * 0.5)


## Show a card: `kind` "title" (a chapter starts), "complete" (it's done), "end" or "mission"
## (a safety mission starts).
func show_card(kind: String, number: int, title: String, text: String) -> void:
	match kind:
		"title":
			_number.text = "CHAPTER %d" % number
		"complete":
			_number.text = "CHAPTER %d COMPLETE" % number
		"mission":
			_number.text = "SAFETY MISSION"
		_:
			_number.text = "THE END"
	_title.text = title
	_line.text = text
	_line.visible = text != ""
	visible = true
	_hiding = false
	modulate.a = 1.0
	_dim.modulate.a = 0.0
	_band.scale = Vector2(0.0, 1.0)
	_col.modulate.a = 0.0
	_col.pivot_offset = _col.get_combined_minimum_size() * 0.5
	_col.scale = Vector2(1.2, 1.2)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_dim, "modulate:a", 1.0, 0.2)
	_tween.tween_property(_band, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_col, "modulate:a", 1.0, 0.18).set_delay(0.08)
	_tween.tween_property(_col, "scale", Vector2.ONE, 0.26).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fade the card away.
func hide_card() -> void:
	if not visible or _hiding:
		return
	_hiding = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(func() -> void:
		visible = false
		_hiding = false)


## The words on the card now (tests): [number line, title, line].
func words() -> PackedStringArray:
	return PackedStringArray([_number.text, _title.text, _line.text])


func _label(type: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = type
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(l)
	return l
