class_name KiteTags
extends Control
## A small name tag over each kite in the air ("YOU" and "RIVAL", "P1" and "P2", or an online
## friend's name), so the two sides are told apart by more than the red and violet: the
## player's tag is a filled plate, the other side's an outlined one, and each has its name.
## Added by the HUD under its root; it only reads the Match. Off with the "Kite name tags"
## setting (Profile.kite_tags).

## The tag sits this far above the kite's centre, m (then `lift` px higher on screen).
@export var height := 1.1
@export var lift := 16.0
## Padding round the name, px.
@export var pad := Vector2(10.0, 3.0)
## How opaque the tags are (they mark the kites, they shouldn't cover them).
@export_range(0.0, 1.0, 0.01) var opacity := 0.85
## Tags closer than this to the screen's edges are not drawn (the cards and the scoreboard).
@export var edge := 40.0
@export var dark := Color(0.09, 0.08, 0.11, 0.8)
@export var text_color := Color("f7ecd8")

var game: Match
## Flyer -> team colour, name, and true for the filled plate.
var colors := {}
var names := {}
var filled := {}

var _tags: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func setup(m: Match, team_colors: Dictionary, tag_names: Dictionary, filled_plates: Dictionary) -> void:
	game = m
	colors = team_colors
	names = tag_names
	filled = filled_plates


## The tags being drawn this frame: {"flyer", "pos", "text"} (for the tests).
func tags() -> Array[Dictionary]:
	return _tags


func _process(_delta: float) -> void:
	_tags.clear()
	if game == null or not Profile.kite_tags:
		queue_redraw()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var rect := get_viewport_rect().grow(-edge)
	for f in game.flyers():
		if not f.visible or not f.has_kite_in_air() or not names.has(f):
			continue
		var world := f.kite.global_position + Vector3.UP * height
		if cam.is_position_behind(world):
			continue
		var p := cam.unproject_position(world) + Vector2(0.0, -lift)
		if rect.has_point(p):
			_tags.append({"flyer": f, "pos": p, "text": String(names[f])})
	queue_redraw()


func _draw() -> void:
	if _tags.is_empty():
		return
	var font := get_theme_font(&"font", &"HudSmall")
	var size := get_theme_font_size(&"font_size", &"HudSmall")
	var lean := get_theme_constant(&"slant_percent", &"Slash") / 100.0
	for t in _tags:
		var f: Flyer = t["flyer"]
		var col: Color = colors.get(f, Color.WHITE)
		var text: String = t["text"]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var h := size + pad.y * 2.0
		var c: Vector2 = t["pos"]
		var box := Rect2(c - Vector2(w * 0.5 + pad.x, h), Vector2(w + pad.x * 2.0, h))
		var s := lean * h * 0.5
		var plate := PackedVector2Array([box.position + Vector2(s, 0), box.position + Vector2(box.size.x + s, 0),
			box.end - Vector2(s, 0), box.position + Vector2(-s, box.size.y)])
		var tip := PackedVector2Array([c + Vector2(-6, 0), c + Vector2(6, 0), c + Vector2(0, 7)])
		var solid: bool = filled.get(f, false)
		var fill := Color(col, opacity) if solid else Color(dark, dark.a * opacity)
		draw_colored_polygon(plate, fill)
		draw_colored_polygon(tip, Color(col, opacity))
		if not solid:
			var ring := plate.duplicate()
			ring.append(plate[0])
			draw_polyline(ring, Color(col, opacity), 2.0, true)
		var at := Vector2(c.x - w * 0.5, box.position.y + pad.y + size * 0.82)
		var ink := Color(dark, opacity) if solid else Color(text_color, opacity)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
