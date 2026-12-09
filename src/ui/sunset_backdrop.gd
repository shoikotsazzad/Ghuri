@tool
class_name SunsetBackdrop
extends Control
## Menu background drawn in code: a sunset sky over a hazy town skyline, with a low sun,
## thin drifting clouds and a few far-off kites. No image assets.

## Sky colours from the top down to the horizon.
@export var sky_colors: PackedColorArray = PackedColorArray([
	Color("1c2840"), Color("33395e"), Color("7e4a63"), Color("d46e48"), Color("f3b079")])
## Where each sky colour sits, 0 = top, 1 = horizon.
@export var sky_stops: PackedFloat32Array = PackedFloat32Array([0.0, 0.32, 0.6, 0.84, 1.0])
## Horizon height, fraction of the screen from the top.
@export_range(0.3, 0.95, 0.01) var horizon := 0.75
## Sun position (fraction of the screen) and radius (fraction of the height).
@export var sun_position := Vector2(0.7, 0.66)
@export_range(0.0, 0.3, 0.005) var sun_radius := 0.075
@export var sun_color := Color("ffe2ad")
@export var glow_color := Color("ffa565")
## Cloud colour high in the sky and low near the horizon.
@export var cloud_high := Color("c98190")
@export var cloud_low := Color("ffbf8f")
## Far skyline (hazy) and near skyline (dark silhouette).
@export var far_color := Color("7a5468")
@export var near_color := Color("21192a")
## How dark the left side gets behind the menu column, 0..1.
@export_range(0.0, 1.0, 0.01) var left_shade := 0.7
## Number of small kites drifting far away.
@export_range(0, 20, 1) var far_kites := 6
@export var animate := true

var _time := 0.0
var _far: Array[PackedVector2Array] = []
var _near: Array[PackedVector2Array] = []
var _wires: Array[PackedVector2Array] = []
var _palm: Array[PackedVector2Array] = []
var _kites: Array[Dictionary] = []


func _ready() -> void:
	resized.connect(_build)
	_build()


func _process(delta: float) -> void:
	if animate:
		_time += delta
		queue_redraw()


func _build() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var base := h * horizon
	_far = _skyline(rng, w, base + h * 0.01, h * 0.035, h * 0.09, 40.0, 110.0, false)
	_near = _skyline(rng, w, h + 2.0, h * 0.11, h * 0.27, 70.0, 190.0, true)
	_build_palm(Vector2(w * 0.885, h * 0.88), h * 0.36)
	_build_wires(w, h)
	_kites.clear()
	for i in far_kites:
		_kites.append({
			"pos": Vector2(rng.randf_range(0.45, 0.98) * w, rng.randf_range(0.12, 0.5) * h),
			"size": rng.randf_range(0.012, 0.026) * h,
			"phase": rng.randf() * TAU,
			"color": [Color("d7263d"), Color("f6c431"), Color("2f7fd0"), Color("3c9d5d"), Color("f28c28")][i % 5],
		})
	queue_redraw()


## Rooftop blocks along a base line, some with water tanks, stair rooms and railings.
func _skyline(rng: RandomNumberGenerator, w: float, bottom: float, min_h: float, max_h: float,
		min_w: float, max_w: float, detail: bool) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	var x := -30.0
	while x < w + 30.0:
		var bw := rng.randf_range(min_w, max_w)
		var bh := rng.randf_range(min_h, max_h)
		var top := bottom - bh
		shapes.append(_rect(x, top, bw + 1.5, bh + 2.0))
		# Parapet lip.
		shapes.append(_rect(x - 3.0, top - 5.0, bw + 6.0, 6.0))
		if detail:
			var r := rng.randf()
			if r < 0.45:
				# Water tank on legs.
				var tw := rng.randf_range(18.0, 30.0)
				var tx := x + rng.randf_range(8.0, maxf(bw - tw - 8.0, 9.0))
				var th := tw * 0.85
				shapes.append(_rect(tx + 3.0, top - 10.0, 3.0, 10.0))
				shapes.append(_rect(tx + tw - 6.0, top - 10.0, 3.0, 10.0))
				shapes.append(_rect(tx, top - 10.0 - th, tw, th))
				shapes.append(_ellipse(Vector2(tx + tw * 0.5, top - 10.0 - th), tw * 0.5, 4.0))
			elif r < 0.7:
				# Stair room (chilekotha).
				var sw := rng.randf_range(34.0, 56.0)
				var sx := x + rng.randf_range(6.0, maxf(bw - sw - 6.0, 7.0))
				shapes.append(_rect(sx, top - 30.0, sw, 30.0))
				shapes.append(_rect(sx - 4.0, top - 34.0, sw + 8.0, 5.0))
			elif r < 0.85:
				# Railing posts.
				var px := x + 6.0
				while px < x + bw - 6.0:
					shapes.append(_rect(px, top - 14.0, 2.5, 14.0))
					px += 12.0
				shapes.append(_rect(x + 4.0, top - 15.0, bw - 8.0, 2.5))
		x += bw + rng.randf_range(-4.0, 10.0)
	return shapes


func _build_palm(foot: Vector2, height: float) -> void:
	_palm.clear()
	# Curved trunk as a strip.
	var trunk := PackedVector2Array()
	var left := PackedVector2Array()
	var steps := 14
	for i in steps + 1:
		var t := float(i) / steps
		var p := foot + Vector2(-height * 0.18 * t * t, -height * t)
		var half := lerpf(height * 0.028, height * 0.016, t)
		trunk.append(p + Vector2(half, 0))
		left.append(p - Vector2(half, 0))
	left.reverse()
	trunk.append_array(left)
	_palm.append(trunk)
	var crown := foot + Vector2(-height * 0.18, -height)
	for i in 9:
		var a := lerpf(-PI * 0.95, -PI * 0.05, float(i) / 8.0) + (0.15 if i % 2 == 0 else -0.1)
		var length := height * (0.38 if i % 3 != 1 else 0.3)
		var frond := PackedVector2Array()
		var back := PackedVector2Array()
		for j in 9:
			var t := float(j) / 8.0
			var dir := Vector2(cos(a), sin(a))
			var p := crown + dir * length * t + Vector2(0, length * 0.45 * t * t)
			var n := Vector2(-dir.y, dir.x) * length * 0.07 * sin(t * PI)
			frond.append(p + n)
			back.append(p - n)
		back.reverse()
		frond.append_array(back)
		_palm.append(frond)


func _build_wires(w: float, h: float) -> void:
	_wires.clear()
	var pole_x := w * 0.56
	var pole_top := h * 0.62
	for k in 3:
		var pts := PackedVector2Array()
		var y0 := pole_top + k * 9.0
		for i in 33:
			var t := float(i) / 32.0
			var x := lerpf(pole_x, w + 20.0, t)
			pts.append(Vector2(x, y0 + sin(t * PI) * (40.0 + k * 8.0)))
		_wires.append(pts)
		var back := PackedVector2Array()
		for i in 33:
			var t := float(i) / 32.0
			var x := lerpf(pole_x, w * 0.18, t)
			back.append(Vector2(x, y0 + sin(t * PI) * (55.0 + k * 6.0)))
		_wires.append(back)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var base := h * horizon
	# Sky bands.
	for i in sky_colors.size() - 1:
		var y0 := base * sky_stops[i]
		var y1 := base * sky_stops[i + 1]
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([sky_colors[i], sky_colors[i], sky_colors[i + 1], sky_colors[i + 1]]))
	var low := sky_colors[sky_colors.size() - 1]
	draw_rect(Rect2(0, base - 1.0, w, h - base + 1.0), low)
	# Sun with a soft glow.
	var sun := Vector2(w * sun_position.x, h * sun_position.y)
	var r := h * sun_radius
	for g in [[5.5, 0.05], [3.6, 0.09], [2.3, 0.16], [1.5, 0.3]]:
		draw_circle(sun, r * g[0], Color(glow_color, g[1]))
	draw_circle(sun, r, sun_color)
	# Thin clouds drifting slowly, lit rose high up and peach near the sun. Each is a few
	# stacked ellipses fading out, so the edges stay soft.
	var drift := _time * 6.0
	for c in [[0.12, 0.2, 0.3], [0.52, 0.29, 0.24], [0.8, 0.16, 0.26], [0.34, 0.42, 0.2], [0.92, 0.47, 0.18]]:
		var cx := fposmod(c[0] * w + drift * (0.6 + c[2]), w + 600.0) - 300.0
		var cy: float = c[1] * h
		var cw: float = c[2] * w
		var lit := clampf(cy / base, 0.0, 1.0)
		var col := cloud_high.lerp(cloud_low, lit)
		for layer in 4:
			var grow := 1.0 + layer * 0.45
			draw_colored_polygon(_ellipse(Vector2(cx, cy), cw * 0.5 * (1.0 + layer * 0.12), h * 0.006 * grow),
				Color(col, 0.16 / (1.0 + layer * 0.9)))
		draw_colored_polygon(_ellipse(Vector2(cx + cw * 0.1, cy + h * 0.008), cw * 0.3, h * 0.004),
			Color(sun_color, 0.12))
	# Far kites bobbing on long strings.
	for k in _kites:
		var p: Vector2 = k["pos"] + Vector2(sin(_time * 0.6 + k["phase"]) * 8.0, cos(_time * 0.9 + k["phase"]) * 5.0)
		var s: float = k["size"]
		draw_line(p + Vector2(0, s * 0.5), Vector2(p.x + s * 6.0, base + h * 0.04), Color(1, 1, 1, 0.12), 1.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.6), p + Vector2(s * 0.5, 0),
			p + Vector2(0, s * 0.5), p + Vector2(-s * 0.5, 0)]), Color(k["color"], 0.85))
	# Far skyline in the haze, then the near silhouettes.
	for shape in _far:
		draw_colored_polygon(shape, far_color)
	draw_rect(Rect2(0, base + h * 0.005, w, h * 0.04), Color(low, 0.35))
	for wire in _wires:
		draw_polyline(wire, Color(near_color, 0.8), 1.3, true)
	draw_rect(Rect2(w * 0.56 - 3.0, h * 0.6, 6.0, h * 0.4), near_color)
	draw_rect(Rect2(w * 0.56 - 22.0, h * 0.618, 44.0, 4.0), near_color)
	for shape in _near:
		draw_colored_polygon(shape, near_color)
	for shape in _palm:
		draw_colored_polygon(shape, near_color)
	# Shade the left side so the menu column reads.
	if left_shade > 0.0:
		var shade := Color(sky_colors[0].darkened(0.3), left_shade)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Vector2(0, h)]),
			PackedColorArray([shade, Color(shade, 0.0), Color(shade, 0.0), shade]))


static func _rect(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])


static func _ellipse(c: Vector2, rx: float, ry: float, steps := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * i / steps
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
