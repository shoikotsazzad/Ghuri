@tool
class_name CheckTick
extends Control
## A round check box drawn in code (gear check items): an empty ring, or a filled disc with a
## tick that pops in when it is checked. Colours come from the theme (type CheckTick).

@export var checked := false:
	set(v):
		if v == checked:
			return
		checked = v
		_animate()

var _amount := 0.0
var _tween: Tween


func _ready() -> void:
	_amount = 1.0 if checked else 0.0
	custom_minimum_size = Vector2(34, 34)


func _set_amount(v: float) -> void:
	_amount = v
	queue_redraw()


func _animate() -> void:
	if not is_inside_tree():
		_amount = 1.0 if checked else 0.0
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if checked:
		_tween.tween_method(_set_amount, _amount, 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_method(_set_amount, _amount, 0.0, 0.15)


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0
	draw_arc(c, r, 0.0, TAU, 48, get_theme_color(&"ring_color", &"CheckTick"), 2.0, true)
	if _amount <= 0.001:
		return
	var k := _amount
	draw_circle(c, r * 1.25 * minf(k, 1.2), get_theme_color(&"glow_color", &"CheckTick") * Color(1, 1, 1, clampf(1.0 - k, 0.0, 1.0)))
	draw_circle(c, r * minf(k, 1.15), get_theme_color(&"fill_color", &"CheckTick"))
	# The tick draws on as it pops in.
	var pts := [c + Vector2(-0.42, 0.02) * r, c + Vector2(-0.12, 0.34) * r, c + Vector2(0.46, -0.3) * r]
	var draw_to := clampf(k, 0.0, 1.0) * 2.0
	var tick := get_theme_color(&"tick_color", &"CheckTick")
	var first: Vector2 = (pts[0] as Vector2).lerp(pts[1], clampf(draw_to, 0.0, 1.0))
	draw_line(pts[0], first, tick, 3.5, true)
	if draw_to > 1.0:
		draw_line(pts[1], (pts[1] as Vector2).lerp(pts[2], draw_to - 1.0), tick, 3.5, true)
