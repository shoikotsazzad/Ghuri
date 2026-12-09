extends Control
## Title screen: pick a location and start a match. The background is drawn in
## code (sky, sun, rooftop skyline, a ghuri on its line). No image assets.

const SKY_TOP := Color(0.29, 0.49, 0.77)
const SKY_MID := Color(0.96, 0.69, 0.44)
const SKY_LOW := Color(0.99, 0.85, 0.62)
const SKYLINE := Color(0.16, 0.10, 0.12)
const KITE_BODY := Color(0.80, 0.16, 0.14)
const KITE_TOP := Color(0.98, 0.80, 0.22)
const KITE_TAIL := Color(0.16, 0.20, 0.28)
const STICK := Color(0.33, 0.22, 0.12)

@onready var _rooftop_button: Button = %RooftopButton
@onready var _field_button: Button = %FieldButton
@onready var _quit_button: Button = %QuitButton

var _time := 0.0
var _skyline: Array[Rect2] = []


func _ready() -> void:
	_rooftop_button.pressed.connect(Game.start_match.bind("rooftop"))
	_field_button.pressed.connect(Game.start_match.bind("field"))
	_quit_button.pressed.connect(get_tree().quit)
	_rooftop_button.grab_focus()
	resized.connect(_build_skyline)
	_build_skyline()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_tree().quit()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				Game.start_match("rooftop")
			KEY_2:
				Game.start_match("field")


func _build_skyline() -> void:
	_skyline.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := -20.0
	while x < size.x + 40.0:
		var w := rng.randf_range(60.0, 160.0)
		var h := rng.randf_range(0.10, 0.26) * size.y
		_skyline.append(Rect2(x, size.y - h, w + 2.0, h))
		x += w
	queue_redraw()


func _draw() -> void:
	var s := size
	var horizon := s.y * 0.72
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, horizon), Vector2(0, horizon)]),
		PackedColorArray([SKY_TOP, SKY_TOP, SKY_MID, SKY_MID]))
	draw_polygon(
		PackedVector2Array([Vector2(0, horizon), Vector2(s.x, horizon), Vector2(s.x, s.y), Vector2(0, s.y)]),
		PackedColorArray([SKY_MID, SKY_MID, SKY_LOW, SKY_LOW]))
	draw_circle(Vector2(s.x * 0.80, horizon - s.y * 0.04), s.y * 0.085, Color(1.0, 0.93, 0.72, 0.85))
	for r in _skyline:
		draw_rect(r, SKYLINE)
		draw_rect(Rect2(r.position.x + 4.0, r.position.y - 8.0, r.size.x - 8.0, 8.0), SKYLINE)

	var kite_pos := Vector2(s.x * 0.70, s.y * 0.30) + Vector2(sin(_time * 0.9) * 16.0, cos(_time * 1.3) * 10.0)
	var hand := Vector2(s.x * 0.92, s.y * 0.86)
	var sag := (kite_pos + hand) * 0.5 + Vector2(-30.0, 40.0)
	var pts := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		pts.append(kite_pos.lerp(sag, t).lerp(sag.lerp(hand, t), t))
	draw_polyline(pts, Color(0.95, 0.95, 0.95, 0.8), 2.0, true)
	_draw_ghuri(kite_pos, s.y * 0.17, sin(_time * 0.7) * 0.15)


func _draw_ghuri(center: Vector2, h: float, angle: float) -> void:
	draw_set_transform(center, angle, Vector2.ONE)
	var top := Vector2(0, -h * 0.55)
	var right := Vector2(h * 0.5, -h * 0.05)
	var bottom := Vector2(0, h * 0.45)
	var left := Vector2(-h * 0.5, -h * 0.05)
	var bow_mid := Vector2(0, -h * 0.25)
	draw_colored_polygon(PackedVector2Array([left, right, bottom]), KITE_BODY)
	draw_colored_polygon(PackedVector2Array([left, top, right, bow_mid]), KITE_TOP)
	draw_colored_polygon(PackedVector2Array([bottom, bottom + Vector2(-h * 0.13, h * 0.17), bottom + Vector2(h * 0.13, h * 0.17)]), KITE_TAIL)
	draw_line(top, bottom, STICK, 3.0, true)
	var bow := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		bow.append(left.lerp(bow_mid, t).lerp(bow_mid.lerp(right, t), t))
	draw_polyline(bow, STICK, 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
