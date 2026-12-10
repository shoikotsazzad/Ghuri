@tool
class_name KeyCap
extends Control
## One input key drawn as a keycap ("SPACE", "A", "ENTER", "LT"), for control layouts in
## the setup and gear check screens. Colours come from the theme (type KeyCap).

@export var key := "A":
	set(v):
		key = v
		_relayout()
## Gamepad buttons are round.
@export var rounded := false:
	set(v):
		rounded = v
		_relayout()

const H := 30.0


func _ready() -> void:
	_relayout()


func _relayout() -> void:
	if not is_inside_tree():
		return
	var f := get_theme_font(&"font", &"KeyCap")
	var fs := get_theme_font_size(&"font_size", &"KeyCap")
	var w := f.get_string_size(key.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	custom_minimum_size = Vector2(H if rounded else maxf(H, w + 18.0), H)
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(size.x, H))
	var radius := int(H * 0.5) if rounded else 6
	var lip := StyleBoxFlat.new()
	lip.bg_color = get_theme_color(&"cap_lip", &"KeyCap")
	lip.set_corner_radius_all(radius)
	lip.anti_aliasing_size = 1.0
	draw_style_box(lip, r)
	var cap := StyleBoxFlat.new()
	cap.bg_color = get_theme_color(&"cap_color", &"KeyCap")
	cap.set_corner_radius_all(radius)
	cap.anti_aliasing_size = 1.0
	draw_style_box(cap, Rect2(r.position, r.size - Vector2(0, 4)))
	var f := get_theme_font(&"font", &"KeyCap")
	var fs := get_theme_font_size(&"font_size", &"KeyCap")
	var label := key.to_upper()
	var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2((r.size.x - w) * 0.5, (H - 4.0) * 0.5 + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		get_theme_color(&"text_color", &"KeyCap"))
