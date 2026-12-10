@tool
class_name SegmentBar
extends Range
## A bar made of slanted blocks, for line tension and reel speed in the HUD. Blocks fill
## teal, then accent, then red towards the top of the range; past `warn_at` the lit blocks
## flash and glow red. Same Range API as ProgressBar (value, min_value, max_value). Colours
## come from the theme (type SegmentBar), the slant from the Slash type.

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
	var h := size.y
	var lean := get_theme_constant(&"slant_percent", &"Slash") / 100.0 * h
	var w := (size.x - lean - gap * (n - 1)) / n
	var lit := _shown if not Engine.is_editor_hint() else _fraction()
	var warn := _fraction() >= warn_at
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.014)
	var empty := get_theme_color(&"empty_color", &"SegmentBar")
	var low := get_theme_color(&"low_color", &"SegmentBar")
	var mid := get_theme_color(&"mid_color", &"SegmentBar")
	var high := get_theme_color(&"high_color", &"SegmentBar")
	var glow := get_theme_color(&"glow_color", &"SegmentBar")
	if warn and lit > 0.0:
		# A red glow under the lit run, two soft layers.
		var end := lit * (size.x - lean)
		for grow in [7.0, 3.5]:
			var a := glow.a * pulse * (0.45 if grow > 5.0 else 0.8)
			draw_colored_polygon(_block(0.0, end, h, lean, grow), Color(glow, a))
	for i in n:
		var x0 := i * (w + gap)
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var fill := clampf((lit - t0) / (t1 - t0), 0.0, 1.0)
		var c := low
		if t1 > high_at:
			c = high
		elif t1 > mid_at:
			c = mid
		c *= tint
		draw_colored_polygon(_block(x0, w, h, lean), empty * tint)
		if fill > 0.0:
			if warn:
				c = c.lerp(Color(1.0, 0.85, 0.8), 0.35 * pulse)
			draw_colored_polygon(_block(x0, w * fill, h, lean), c)
			# Top-light on each lit block.
			var th := maxf(h * 0.3, 1.0)
			var top := PackedVector2Array([Vector2(x0 + lean, 0.0), Vector2(x0 + lean + w * fill, 0.0),
				Vector2(x0 + lean * (1.0 - th / h) + w * fill, th), Vector2(x0 + lean * (1.0 - th / h), th)])
			draw_colored_polygon(top, Color(1, 1, 1, 0.2))


## A slanted block `w` wide starting at `x` (its bottom left corner), grown `grow` px on every
## side at the same slant.
static func _block(x: float, w: float, h: float, lean: float, grow := 0.0) -> PackedVector2Array:
	var k := lean / h * grow
	return PackedVector2Array([
		Vector2(x + lean + k - grow, -grow), Vector2(x + lean + w + k + grow, -grow),
		Vector2(x + w - k + grow, h + grow), Vector2(x - k - grow, h + grow)])
