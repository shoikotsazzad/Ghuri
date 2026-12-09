@tool
class_name KiteIcon
extends Control
## A small flat ghuri drawn in two paper colours with a dark border, for HUD cards.

@export var body_color := Color("6a3fa4"):
	set(v):
		body_color = v
		queue_redraw()
@export var top_color := Color("e2508e"):
	set(v):
		top_color = v
		queue_redraw()
@export var outline_color := Color("111a28"):
	set(v):
		outline_color = v
		queue_redraw()
## Tilt, degrees.
@export_range(-45.0, 45.0, 1.0) var tilt_deg := -8.0:
	set(v):
		tilt_deg = v
		queue_redraw()


func _draw() -> void:
	var h := minf(size.y, size.x * 1.15)
	var c := size * 0.5
	draw_set_transform(c, deg_to_rad(tilt_deg), Vector2.ONE)
	var top := Vector2(0, -h * 0.5)
	var right := Vector2(h * 0.43, -h * 0.03)
	var bottom := Vector2(0, h * 0.4)
	var left := Vector2(-h * 0.43, -h * 0.03)
	var bow := PackedVector2Array()
	var bow_mid := Vector2(0, -h * 0.22)
	for i in 9:
		var t := i / 8.0
		bow.append(left.lerp(bow_mid, t).lerp(bow_mid.lerp(right, t), t))
	var body := PackedVector2Array([bottom])
	body.append_array(bow)
	var cap := PackedVector2Array([top])
	var rev := bow.duplicate()
	rev.reverse()
	cap.append_array(rev)
	draw_colored_polygon(body, body_color)
	draw_colored_polygon(cap, top_color)
	var tail := PackedVector2Array([bottom + Vector2(0, -h * 0.03), bottom + Vector2(h * 0.11, h * 0.13), bottom + Vector2(-h * 0.11, h * 0.13)])
	draw_colored_polygon(tail, top_color)
	var w := maxf(h * 0.05, 1.2)
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), outline_color, w, true)
	draw_line(top, bottom, Color(outline_color, 0.7), w * 0.7, true)
	draw_polyline(bow, Color(outline_color, 0.7), w * 0.7, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
