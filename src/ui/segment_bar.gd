@tool
class_name SegmentBar
extends Range
## A bar made of blocks, for line tension and reel speed in the HUD. Blocks fill teal, then
## accent, then red towards the top of the range; past `warn_at` the lit blocks glow and
## pulse. Same Range API as ProgressBar (value, min_value, max_value). Colours come from the
## theme (type SegmentBar).

@export_range(4, 40) var segments := 14:
	set(v):
		segments = v
		queue_redraw()
## Gap between blocks, px.
@export var gap := 3.0
## Fraction of the range where the colour turns from teal to accent, and from accent to red.
@export_range(0.0, 1.0) var mid_at := 0.5
@export_range(0.0, 1.0) var high_at := 0.8
## Above this fraction the lit blocks glow and pulse.
@export_range(0.0, 1.0) var warn_at := 0.85
## Tint over the whole bar (the HUD lightens it while reeling too fast).
@export var tint := Color.WHITE:
	set(v):
		tint = v
		queue_redraw()

var _shown := 0.0


func _ready() -> void:
	value_changed.connect(func(_v: float) -> void: queue_redraw())
	changed.connect(queue_redraw)
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	var f := _fraction()
	# Ease the lit length so the bar doesn't flicker block by block.
	_shown = move_toward(_shown, f, delta * 3.5) if absf(_shown - f) < 0.25 else lerpf(_shown, f, 0.5)
	if f >= warn_at or absf(_shown - f) > 0.001:
		queue_redraw()


func _fraction() -> float:
	var span := max_value - min_value
	return clampf((value - min_value) / span, 0.0, 1.0) if span > 0.0 else 0.0


func _draw() -> void:
	var n := segments
	var w := (size.x - gap * (n - 1)) / n
	var h := size.y
	var lit := _shown if not Engine.is_editor_hint() else _fraction()
	var warn := _fraction() >= warn_at
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.014)
	var empty := get_theme_color(&"empty_color", &"SegmentBar")
	var low := get_theme_color(&"low_color", &"SegmentBar")
	var mid := get_theme_color(&"mid_color", &"SegmentBar")
	var high := get_theme_color(&"high_color", &"SegmentBar")
	var glow := get_theme_color(&"glow_color", &"SegmentBar")
	for i in n:
		var r := Rect2(i * (w + gap), 0.0, w, h)
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var fill := clampf((lit - t0) / (t1 - t0), 0.0, 1.0)
		var c := low
		if t1 > high_at:
			c = high
		elif t1 > mid_at:
			c = mid
		c *= tint
		draw_rect(r, empty * tint)
		if fill > 0.0:
			if warn:
				draw_rect(r.grow(2.0), Color(glow, glow.a * pulse), true)
			var lr := Rect2(r.position, Vector2(r.size.x * fill, r.size.y))
			draw_rect(lr, c)
			# Top-light on each lit block.
			draw_rect(Rect2(lr.position, Vector2(lr.size.x, maxf(h * 0.3, 1.0))), Color(1, 1, 1, 0.18))
