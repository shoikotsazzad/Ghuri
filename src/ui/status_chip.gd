@tool
class_name StatusChip
extends Control
## A small slanted chip with an icon and a word, for HUD states ("HOOKED", "SLIPPING",
## "COMING FOR YOUR LINE"). Its kind sets the colour of the edge, the block at its left end
## and the icon; `alert` makes it glow and pulse. Hidden when the text is empty. Colours come
## from the theme (type StatusChip), the slant from the Slash type.

enum Kind { INFO, WARN, DANGER, RIVAL }

const KIND_KEYS := [&"info", &"warn", &"danger", &"rival"]

@export var text := "":
	set(v):
		if v == text:
			return
		text = v
		_relayout()
@export var icon: Texture2D:
	set(v):
		icon = v
		_relayout()
@export var kind := Kind.INFO:
	set(v):
		kind = v
		queue_redraw()
@export var alert := false:
	set(v):
		alert = v
		set_process(v)
		queue_redraw()

const H := 26.0


func _ready() -> void:
	_relayout()
	set_process(alert)


func _process(_delta: float) -> void:
	queue_redraw()


func _relayout() -> void:
	visible = text != ""
	if not is_inside_tree():
		return
	var f := get_theme_font(&"font", &"StatusChip")
	var fs := get_theme_font_size(&"font_size", &"StatusChip")
	var w := f.get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	custom_minimum_size = Vector2(w + (H + 18.0 if icon else 26.0) + _lean() * 2.0, H)
	update_minimum_size()
	queue_redraw()


## How far the slant leans past each end, px.
func _lean() -> float:
	return get_theme_constant(&"slant_percent", &"Slash") / 100.0 * H * 0.5


func _slanted(sb: StyleBoxFlat) -> StyleBoxFlat:
	sb.skew = Vector2(get_theme_constant(&"slant_percent", &"Slash") / 100.0, 0.0)
	sb.set_corner_radius_all(2)
	sb.corner_detail = 2
	sb.anti_aliasing_size = 1.0
	return sb


func _draw() -> void:
	if text == "":
		return
	var col := get_theme_color(KIND_KEYS[kind], &"StatusChip")
	var lean := _lean()
	var r := Rect2(Vector2(lean, 0.0), Vector2(size.x - lean * 2.0, H))
	if alert:
		var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		var glow := _slanted(StyleBoxFlat.new())
		glow.bg_color = Color(col, 0.0)
		glow.shadow_color = Color(col, 0.35 + 0.35 * p)
		glow.shadow_size = int(6.0 + 6.0 * p)
		draw_style_box(glow, r)
	var sb := _slanted(StyleBoxFlat.new())
	sb.bg_color = get_theme_color(&"fill", &"StatusChip") if not alert else Color(col.darkened(0.55), 0.95)
	sb.set_border_width_all(1)
	sb.border_color = Color(col, 0.9)
	draw_style_box(sb, r)
	var block := _slanted(StyleBoxFlat.new())
	block.draw_center = false
	block.border_width_left = 4
	block.border_color = col
	draw_style_box(block, r)
	var x := lean + 12.0
	if icon:
		var s := H - 10.0
		draw_texture_rect(icon, Rect2(Vector2(x, 5.0), Vector2(s, s)), false, col.lightened(0.25))
		x += s + 6.0
	var f := get_theme_font(&"font", &"StatusChip")
	var fs := get_theme_font_size(&"font_size", &"StatusChip")
	draw_string(f, Vector2(x, H * 0.5 + fs * 0.36), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f7ecd8"))
