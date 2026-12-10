@tool
class_name StatusChip
extends Control
## A small pill with an icon and a word, for HUD states ("HOOKED", "SLIPPING", "COMING FOR
## YOUR LINE"). Its kind sets the colour of the edge and icon; `alert` makes it glow and
## pulse. Hidden when the text is empty. Colours come from the theme (type StatusChip).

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
	custom_minimum_size = Vector2(w + (H + 14.0 if icon else 22.0), H)
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	if text == "":
		return
	var col := get_theme_color(KIND_KEYS[kind], &"StatusChip")
	var r := Rect2(Vector2.ZERO, Vector2(size.x, H))
	if alert:
		var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color(col, 0.0)
		glow.shadow_color = Color(col, 0.35 + 0.35 * p)
		glow.shadow_size = int(6.0 + 6.0 * p)
		glow.set_corner_radius_all(int(H * 0.5))
		draw_style_box(glow, r)
	var sb := StyleBoxFlat.new()
	sb.bg_color = get_theme_color(&"fill", &"StatusChip") if not alert else Color(col.darkened(0.55), 0.95)
	sb.set_corner_radius_all(int(H * 0.5))
	sb.set_border_width_all(1)
	sb.border_color = Color(col, 0.9)
	sb.anti_aliasing_size = 1.0
	draw_style_box(sb, r)
	var x := 11.0
	if icon:
		var s := H - 10.0
		draw_texture_rect(icon, Rect2(Vector2(9.0, 5.0), Vector2(s, s)), false, col.lightened(0.25))
		x = 9.0 + s + 6.0
	var f := get_theme_font(&"font", &"StatusChip")
	var fs := get_theme_font_size(&"font_size", &"StatusChip")
	draw_string(f, Vector2(x, H * 0.5 + fs * 0.36), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f7ecd8"))
