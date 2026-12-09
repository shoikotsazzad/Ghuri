class_name WindArrow
extends Control
## Draws an arrow showing where the wind blows, relative to the camera's view
## (pointing up = blowing away from you, into the screen).

@export var color := Color(1, 1, 1, 0.92)
@export var outline := Color(0, 0, 0, 0.6)

## Wind direction in screen space (x right, y down), set by the HUD.
var screen_direction := Vector2.UP:
	set(v):
		screen_direction = v
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42
	var d := screen_direction.normalized() if screen_direction.length() > 0.01 else Vector2.UP
	var n := Vector2(-d.y, d.x)
	var tip := c + d * r
	var back := c - d * r
	var head := tip - d * r * 0.8
	var pts := PackedVector2Array([
		tip, head + n * r * 0.55, head + n * r * 0.18, back + n * r * 0.18,
		back - n * r * 0.18, head - n * r * 0.18, head - n * r * 0.55])
	draw_colored_polygon(pts, color)
	pts.append(tip)
	draw_polyline(pts, outline, 1.5, true)
