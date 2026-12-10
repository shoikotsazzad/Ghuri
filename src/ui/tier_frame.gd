@tool
class_name TierFrame
extends Control
## The kite shop's rarity frame, drawn over a kite card's picture area: a soft glow in the
## kite's own colour behind it, a double border in the tier colour with kite-shaped corner
## studs, and a small plate with the tier name. Locked cards dim it. Colours come from the
## theme (type TierFrame).

enum Tier { COMMON, RARE, EPIC, LEGENDARY }

const NAMES := ["COMMON", "RARE", "EPIC", "LEGENDARY"]
const KEYS := [&"common", &"rare", &"epic", &"legendary"]

@export var tier := Tier.COMMON:
	set(v):
		tier = v
		queue_redraw()
## The kite's paper colour, for the glow behind it.
@export var glow_color := Color("d7263d"):
	set(v):
		glow_color = v
		queue_redraw()
@export var locked := false:
	set(v):
		locked = v
		queue_redraw()
## Draw the glow (behind) instead of the frame: put one TierFrame behind the picture with
## this on and one in front with it off.
@export var glow_only := false:
	set(v):
		glow_only = v
		queue_redraw()


func _process(_delta: float) -> void:
	if glow_only and tier >= Tier.EPIC and not locked and is_visible_in_tree():
		queue_redraw()


func tier_color() -> Color:
	return get_theme_color(KEYS[tier], &"TierFrame")


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var col := tier_color()
	if locked:
		col = col.darkened(0.45)
		col.a = 0.7
	if glow_only:
		_draw_glow(r)
		return
	# Double border: a strong outer line and a thin inner one.
	var outer := r.grow(-1.0)
	var inner := r.grow(-6.0)
	_rounded(outer, 10.0, col, 2.0)
	_rounded(inner, 7.0, Color(col, col.a * 0.45), 1.0)
	# Corner studs: small kites, bigger for higher tiers.
	var s := 5.0 + tier * 1.6
	for p in [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]:
		var q: Vector2 = p + (r.get_center() - p).normalized() * 6.0
		var kite := PackedVector2Array([q + Vector2(0, -s), q + Vector2(s * 0.8, 0), q + Vector2(0, s), q + Vector2(-s * 0.8, 0)])
		draw_colored_polygon(kite, col)
		var edge := kite.duplicate()
		edge.append(kite[0])
		draw_polyline(edge, Color(0, 0, 0, 0.45), 1.0, true)
	# Legendary: a sun-ray crest at the top centre.
	if tier == Tier.LEGENDARY:
		var top := Vector2(r.get_center().x, outer.position.y)
		for i in 7:
			var a := lerpf(-PI * 0.85, -PI * 0.15, i / 6.0)
			draw_line(top + Vector2(cos(a), sin(a)) * 7.0, top + Vector2(cos(a), sin(a)) * (16.0 if i % 2 == 0 else 12.0),
				Color(col, col.a * 0.9), 2.0, true)
		draw_circle(top, 6.0, col, true, -1.0, true)
	# Tier plate, top left.
	var font := get_theme_font(&"font", &"TierFrame")
	var fs := get_theme_font_size(&"font_size", &"TierFrame") - 2
	var label := String(NAMES[tier])
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var plate := Rect2(outer.position + Vector2(12.0, 10.0), Vector2(tw + 14.0, fs + 8.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = get_theme_color(&"plate_color", &"TierFrame")
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(1)
	sb.border_color = col
	sb.anti_aliasing_size = 1.0
	draw_style_box(sb, plate)
	draw_string(font, plate.position + Vector2(7.0, fs + 2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw_glow(r: Rect2) -> void:
	var c := r.get_center()
	var g := glow_color if not locked else glow_color.darkened(0.6)
	var rad := minf(r.size.x, r.size.y) * 0.55
	for i in 6:
		var t := 1.0 - i / 6.0
		draw_circle(c, rad * (0.35 + 0.65 * t), Color(g, (0.05 + 0.05 * (1.0 - t)) * (0.5 if locked else 1.0)), true, -1.0, true)
	# Faint rays behind higher tiers.
	if tier >= Tier.EPIC and not locked:
		var col := Color(tier_color(), 0.07)
		for i in 12:
			var a := TAU * i / 12.0 + Time.get_ticks_msec() * 0.0001
			var p1 := c + Vector2(cos(a - 0.08), sin(a - 0.08)) * rad * 1.4
			var p2 := c + Vector2(cos(a + 0.08), sin(a + 0.08)) * rad * 1.4
			draw_colored_polygon(PackedVector2Array([c, p1, p2]), col)


func _rounded(rect: Rect2, radius: float, c: Color, width: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(int(width))
	sb.border_color = c
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing_size = 1.0
	draw_style_box(sb, rect)
