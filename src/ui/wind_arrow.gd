class_name WindArrow
extends Control
## Round wind dial: an arrow showing where the wind blows, relative to
## the camera's view (pointing up = blowing away from you, into the screen).

## Arrow colour (the HUD sets the theme teal).
@export var color := Color("f2a65a")
## Dial face colour.
@export var dial_color := Color(0.953, 0.925, 0.875, 0.12)
## Dial ring colour.
@export var ring_color := Color(0.953, 0.925, 0.875, 0.35)

## Wind direction in screen space (x right, y down), set by the HUD.
var screen_direction := Vector2.UP:
	set(v):
		screen_direction = v
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 1.0
	draw_circle(c, radius, dial_color)
	draw_arc(c, radius, 0.0, TAU, 48, ring_color, 1.5, true)
	var r := radius * 0.72
	var d := screen_direction.normalized() if screen_direction.length() > 0.01 else Vector2.UP
	var n := Vector2(-d.y, d.x)
	var tip := c + d * r
	var back := c - d * r
	var head := tip - d * r * 0.75
	draw_colored_polygon(PackedVector2Array([
		tip, head + n * r * 0.5, head + n * r * 0.16, back + n * r * 0.16,
		back - n * r * 0.16, head - n * r * 0.16, head - n * r * 0.5]), color)
