@tool
class_name PartIcon
extends Control
## One kite part, drawn in code for the gear check's rows: the kite's outline faint and the
## part bright, in teal once it is on. Colours come from the theme (type PartIcon).

## Which of KiteAssembly's parts it shows.
@export_enum("spine", "bow", "bridle", "line", "tail") var part := "spine":
	set(v):
		part = v
		queue_redraw()
## The part is on the kite.
@export var done := false:
	set(v):
		done = v
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(38, 42)


func _draw() -> void:
	var s := size
	var at := func(x: float, y: float) -> Vector2: return Vector2(x * s.x, y * s.y)
	var top: Vector2 = at.call(0.5, 0.04)
	var right: Vector2 = at.call(0.88, 0.34)
	var bottom: Vector2 = at.call(0.5, 0.74)
	var left: Vector2 = at.call(0.12, 0.34)
	var faint := get_theme_color(&"faint_color", &"PartIcon")
	var col := get_theme_color(&"done_color" if done else &"part_color", &"PartIcon")
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), faint, 1.5, true)
	var knot: Vector2 = at.call(0.78, 0.5)
	match part:
		"spine":
			draw_line(top, bottom, col, 3.0, true)
		"bow":
			var pts := PackedVector2Array()
			var mid: Vector2 = at.call(0.5, 0.14)
			for i in 9:
				var t := i / 8.0
				pts.append(left.lerp(mid, t).lerp(mid.lerp(right, t), t))
			draw_polyline(pts, col, 3.0, true)
		"bridle":
			draw_line(at.call(0.5, 0.24), knot, col, 2.0, true)
			draw_line(at.call(0.5, 0.62), knot, col, 2.0, true)
			draw_circle(knot, 2.5, col)
		"line":
			draw_circle(knot, 2.5, faint)
			draw_line(knot, at.call(0.98, 0.98), col, 2.5, true)
		"tail":
			var pts := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				pts.append(Vector2(bottom.x + sin(t * TAU * 1.2) * s.x * 0.1, lerpf(bottom.y, s.y * 0.99, t)))
			draw_polyline(pts, col, 2.5, true)
