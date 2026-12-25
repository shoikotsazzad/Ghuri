@tool
class_name EffectArrow
extends Control
## An up or down arrow for the kite workshop's effect line. Its direction is the way the value
## moves; its colour says whether that is better (green) or worse (red). Colours come from the
## theme (EffectArrow: better, worse, shadow).

## +1 up, -1 down.
@export_range(-1, 1, 1) var direction := 1:
	set(v):
		direction = v
		queue_redraw()
## True when this change is for the better.
@export var better := true:
	set(v):
		better = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(16, 20)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var color := get_theme_color(&"better" if better else &"worse", &"EffectArrow")
	var shadow := get_theme_color(&"shadow", &"EffectArrow")
	var w := minf(size.x, size.y * 0.8)
	var h := minf(size.y, w * 1.25)
	var c := size * 0.5
	var flip := -1.0 if direction >= 0 else 1.0  # screen y runs down
	var tip := c + Vector2(0, flip * h * 0.5)
	var head := c + Vector2(0, flip * h * 0.02)
	var head_pts := PackedVector2Array([tip, head + Vector2(w * 0.5, 0), head - Vector2(w * 0.5, 0)])
	var shaft := Rect2(c.x - w * 0.17, minf(head.y, c.y - flip * h * 0.5), w * 0.34, absf(h * 0.5 + flip * h * 0.02))
	for pass_i in 2:
		var off := Vector2(1, 1.5) if pass_i == 0 else Vector2.ZERO
		var col := shadow if pass_i == 0 else color
		var pts := PackedVector2Array()
		for p in head_pts:
			pts.append(p + off)
		draw_colored_polygon(pts, col)
		draw_rect(Rect2(shaft.position + off, shaft.size), col)
