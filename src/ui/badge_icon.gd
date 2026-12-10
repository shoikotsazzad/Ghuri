@tool
class_name BadgeIcon
extends Control
## One profile badge: a round medal with an icon, gold and glowing when earned, a dark
## outline when not yet. The name sits under it; the tooltip says how to earn it.

@export var icon: Texture2D:
	set(v):
		icon = v
		queue_redraw()
@export var earned := false:
	set(v):
		earned = v
		queue_redraw()
@export var title := "":
	set(v):
		title = v
		queue_redraw()


func _draw() -> void:
	var font := get_theme_font(&"font", &"CaptionLabel")
	var fs := get_theme_font_size(&"font_size", &"CaptionLabel") - 1
	var r := minf(size.x * 0.5, (size.y - fs - 8.0) * 0.5) - 3.0
	var c := Vector2(size.x * 0.5, r + 3.0)
	var gold := get_theme_color(&"legendary", &"TierFrame")
	if earned:
		draw_circle(c, r + 3.0, Color(gold, 0.25), true, -1.0, true)
		draw_circle(c, r, gold.darkened(0.15), true, -1.0, true)
		draw_circle(c, r * 0.82, gold, true, -1.0, true)
		draw_arc(c, r * 0.82, PI * 1.1, PI * 1.6, 12, Color(1, 1, 1, 0.5), 2.0, true)
	else:
		draw_circle(c, r, Color(0.07, 0.1, 0.16, 0.9), true, -1.0, true)
		draw_arc(c, r - 1.0, 0.0, TAU, 40, Color(1, 1, 1, 0.14), 1.5, true)
	if icon:
		var s := r * 1.0
		draw_texture_rect(icon, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			Color("1b2638") if earned else Color(1, 1, 1, 0.28))
	var col := Color("f7ecd8") if earned else Color(1, 1, 1, 0.4)
	draw_string(font, Vector2(0.0, size.y - 2.0), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
