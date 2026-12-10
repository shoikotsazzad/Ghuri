@tool
class_name BadgeIcon
extends Control
## One profile badge: a kite-shaped medal with an icon, gold and glowing when earned, dark
## with a faint edge when not yet. The name sits under it; the tooltip says how to earn it.
## Colours come from the theme (type BadgeIcon).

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


static func _diamond(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])


func _draw() -> void:
	var font := get_theme_font(&"font", &"CaptionLabel")
	var fs := get_theme_font_size(&"font_size", &"CaptionLabel") - 1
	var r := minf(size.x * 0.5, (size.y - fs - 8.0) * 0.5) - 4.0
	var c := Vector2(size.x * 0.5, r + 4.0)
	if earned:
		var gold := get_theme_color(&"earned_color", &"BadgeIcon")
		var light := get_theme_color(&"earned_light", &"BadgeIcon")
		var glow := get_theme_color(&"glow_color", &"BadgeIcon")
		for i in 4:
			draw_colored_polygon(_diamond(c, r + 7.0 - i * 1.6), Color(glow, glow.a * (0.25 + i * 0.18)))
		draw_colored_polygon(_diamond(c, r), gold.darkened(0.28))
		draw_colored_polygon(_diamond(c, r * 0.84), gold)
		# Light on the upper left facet.
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.84), c, c + Vector2(-r * 0.84, 0)]),
			Color(light, 0.45))
		var edge := _diamond(c, r * 0.84)
		edge.append(edge[0])
		draw_polyline(edge, Color(light, 0.9), 1.5, true)
	else:
		draw_colored_polygon(_diamond(c, r), get_theme_color(&"locked_fill", &"BadgeIcon"))
		var edge := _diamond(c, r - 1.0)
		edge.append(edge[0])
		draw_polyline(edge, get_theme_color(&"locked_edge", &"BadgeIcon"), 1.5, true)
	if icon:
		var s := r * 0.92
		draw_texture_rect(icon, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			get_theme_color(&"icon_earned" if earned else &"icon_locked", &"BadgeIcon"))
	var col := Color("f7ecd8") if earned else Color(1, 1, 1, 0.4)
	draw_string(font, Vector2(0.0, size.y - 2.0), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)
