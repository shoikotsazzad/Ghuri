@tool
class_name SunsetBackdrop
extends Control
## Menu background drawn in code: a sunset sky with two layers of light rays from a low sun
## (wide soft shafts and fine rays) and a flare streak through it, two decks of lit clouds, a
## soft glow behind the hero kite, a few far-off kites and birds, and four depths of town
## skyline fading into the haze (farthest, far with a radio mast, middle with lit windows,
## near silhouettes with water tanks, stair rooms, wires and a palm). Roof edges facing the
## sun catch a warm rim. The layers drift a little with the mouse, so the scene has depth. No
## image assets.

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
## Light rays fanning out from the sun.
@export_range(0, 32, 1) var rays := 14
@export_range(0.0, 0.5, 0.01) var ray_strength := 0.13
## Wide, soft shafts behind the fine rays, turning slowly.
@export_range(0, 12, 1) var wide_rays := 6
@export_range(0.0, 0.5, 0.01) var wide_ray_strength := 0.075
## A flat flare streak through the sun.
@export_range(0.0, 1.0, 0.01) var flare_strength := 0.4
## A soft glow behind the hero kite (the 3D preview drawn over this backdrop): its centre as a
## fraction of the screen, its radius as a fraction of the height, colour and strength.
@export var kite_glow_at := Vector2(0.725, 0.4)
@export_range(0.0, 0.8, 0.01) var kite_glow_size := 0.46
@export var kite_glow_color := Color("ffd08a")
@export_range(0.0, 1.0, 0.01) var kite_glow_strength := 0.6
## Warm rim along roof edges facing the sun.
@export var rim_color := Color("ffb27a")
## Lit windows in the middle skyline: the chance for each window slot, and their colour.
@export_range(0.0, 1.0, 0.01) var lit_windows := 0.14
@export var window_color := Color("ffc276")
## Cloud colour high in the sky and low near the horizon, and the lit rim facing the sun.
@export var cloud_high := Color("c98190")
@export var cloud_low := Color("ffbf8f")
@export var cloud_rim := Color("ffe0b0")
## Skyline colours from far (hazy) to near (dark silhouette).
@export var far_color := Color("8a5c6c")
@export var mid_color := Color("54384c")
@export var near_color := Color("21192a")
## How dark the left side gets behind the menu column, 0..1.
@export_range(0.0, 1.0, 0.01) var left_shade := 0.7
## Number of small kites drifting far away.
@export_range(0, 20, 1) var far_kites := 6
## Birds crossing slowly.
@export_range(0, 12, 1) var birds := 5
## How far the layers drift with the mouse, px (the near layer moves the most).
@export_range(0.0, 60.0, 1.0) var parallax := 18.0
@export var animate := true

var _time := 0.0
var _farthest: Array[PackedVector2Array] = []
var _far: Array[PackedVector2Array] = []
var _mid_blocks: Array[Rect2] = []
var _windows: Array[Rect2] = []
var _mid: Array[PackedVector2Array] = []
var _near: Array[PackedVector2Array] = []
var _wires: Array[PackedVector2Array] = []
var _palm: Array[PackedVector2Array] = []
var _kites: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _birds: Array[Dictionary] = []
var _look := Vector2.ZERO
var _soft: GradientTexture2D


func _ready() -> void:
	# A soft round puff: clouds are built from overlapping ones, so their edges stay soft.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.25), Color(1, 1, 1, 0)])
	_soft = GradientTexture2D.new()
	_soft.gradient = g
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(0.5, 0.0)
	_soft.width = 128
	_soft.height = 128
	resized.connect(_build)
	_build()


func _process(delta: float) -> void:
	if not animate:
		return
	_time += delta
	if not Engine.is_editor_hint() and size.x > 0.0:
		var m := get_local_mouse_position() / size - Vector2(0.5, 0.5)
		_look = _look.lerp(m.clampf(-0.6, 0.6), clampf(delta * 2.5, 0.0, 1.0))
	queue_redraw()


func _build() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var base := h * horizon
	_far = _skyline(rng, w, base + h * 0.012, h * 0.025, h * 0.075, 30.0, 90.0, false)
	_mid_blocks.clear()
	_mid = _skyline(rng, w, base + h * 0.07, h * 0.05, h * 0.13, 50.0, 140.0, true, _mid_blocks)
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
	_clouds.clear()
	for c in [[0.1, 0.17, 0.3, 0.6], [0.48, 0.24, 0.24, 0.8], [0.8, 0.13, 0.26, 0.5], [0.3, 0.38, 0.2, 1.0],
			[0.9, 0.44, 0.18, 1.1], [0.62, 0.52, 0.22, 1.4], [0.05, 0.5, 0.16, 1.3]]:
		var puffs: Array[Vector3] = []
		var n := rng.randi_range(5, 8)
		for i in n:
			var t := float(i) / (n - 1) - 0.5
			puffs.append(Vector3(t * 0.9 + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.25, 0.1) * (1.0 - absf(t)),
				rng.randf_range(0.16, 0.3) * (1.2 - absf(t))))
		_clouds.append({"x": c[0], "y": c[1], "w": c[2], "depth": c[3], "puffs": puffs})
	_birds.clear()
	for i in birds:
		_birds.append({"x": rng.randf(), "y": rng.randf_range(0.18, 0.42), "speed": rng.randf_range(0.008, 0.016),
			"size": rng.randf_range(0.006, 0.011), "phase": rng.randf() * TAU})
	# The added depth uses its own random numbers, so the layers above keep their shapes.
	var more := RandomNumberGenerator.new()
	more.seed = 7
	_farthest = _skyline(more, w, base - h * 0.004, h * 0.012, h * 0.04, 18.0, 60.0, false)
	_windows.clear()
	for b in _mid_blocks:
		var wy := b.position.y + 9.0
		while wy < b.end.y - 10.0:
			var wx := b.position.x + 7.0
			while wx < b.end.x - 10.0:
				if more.randf() < lit_windows:
					_windows.append(Rect2(wx, wy, 5.0, 7.0))
				wx += 15.0
			wy += 19.0
	queue_redraw()


## Rooftop blocks along a base line, some with water tanks, stair rooms and railings.
## `blocks`, when given, collects each building's main block.
func _skyline(rng: RandomNumberGenerator, w: float, bottom: float, min_h: float, max_h: float,
		min_w: float, max_w: float, detail: bool, blocks: Array[Rect2] = []) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	var x := -60.0
	while x < w + 60.0:
		var bw := rng.randf_range(min_w, max_w)
		var bh := rng.randf_range(min_h, max_h)
		var top := bottom - bh
		shapes.append(_rect(x, top, bw + 1.5, bh + 2.0))
		blocks.append(Rect2(x, top, bw, bh))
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
			var x := lerpf(pole_x, w + 40.0, t)
			pts.append(Vector2(x, y0 + sin(t * PI) * (40.0 + k * 8.0)))
		_wires.append(pts)
		var back := PackedVector2Array()
		for i in 33:
			var t := float(i) / 32.0
			var x := lerpf(pole_x, w * 0.18, t)
			back.append(Vector2(x, y0 + sin(t * PI) * (55.0 + k * 6.0)))
		_wires.append(back)


## Offset of a layer at this depth (0 = sky, 1 = nearest) for the current mouse look.
func _shift(depth: float) -> Vector2:
	return -_look * parallax * depth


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
	# Sun: wide haze, rays, then the disc.
	draw_set_transform(_shift(0.15))
	var sun := Vector2(w * sun_position.x, h * sun_position.y)
	var r := h * sun_radius
	_puff(sun, Vector2(w * 0.5, h * 0.2), Color(glow_color, 0.16))
	_draw_wide_rays(sun, w)
	_draw_rays(sun, r, w, h)
	_puff(sun, Vector2(r, r) * 7.0, Color(glow_color, 0.22))
	_puff(sun, Vector2(r, r) * 3.6, Color(glow_color, 0.35))
	_puff(sun, Vector2(r, r) * 2.0, Color(sun_color, 0.45))
	draw_circle(sun, r, sun_color)
	draw_circle(sun + Vector2(-r * 0.2, -r * 0.25), r * 0.55, Color(1, 1, 1, 0.18))
	# Flare: a flat soft streak and a thin bright line through the sun.
	if flare_strength > 0.0:
		_puff(sun, Vector2(w * 0.32, r * 0.42), Color(sun_color, 0.32 * flare_strength))
		draw_polygon(PackedVector2Array([sun + Vector2(-w * 0.3, 0), sun + Vector2(0, -1.2), sun + Vector2(w * 0.3, 0),
			sun + Vector2(0, 1.2)]), PackedColorArray([Color(sun_color, 0.0), Color(1, 1, 1, 0.8 * flare_strength),
			Color(sun_color, 0.0), Color(1, 1, 1, 0.8 * flare_strength)]))
	# Clouds: far deck first (smaller, hazier), then the near deck.
	for c in _clouds:
		_draw_cloud(c, w, h, base, sun)
	# Glow behind the hero kite, breathing slowly.
	if kite_glow_strength > 0.0:
		draw_set_transform(_shift(0.2))
		var kc := Vector2(w * kite_glow_at.x, h * kite_glow_at.y)
		var kr := h * kite_glow_size * (1.0 + 0.04 * sin(_time * 1.3))
		_puff(kc, Vector2(kr, kr), Color(kite_glow_color, kite_glow_strength * 0.55))
		_puff(kc, Vector2(kr, kr) * 0.55, Color(kite_glow_color, kite_glow_strength * 0.7))
		_puff(kc, Vector2(kr, kr) * 0.28, Color(1, 1, 1, kite_glow_strength * 0.45))
	# Birds, far kites.
	draw_set_transform(_shift(0.3))
	for b in _birds:
		var bx := fposmod(b["x"] + _time * b["speed"], 1.2) - 0.1
		var p := Vector2(bx * w, b["y"] * h + sin(_time * 0.7 + b["phase"]) * h * 0.01)
		var s: float = b["size"] * h
		var flap := sin(_time * 6.0 + b["phase"]) * 0.35
		draw_polyline(PackedVector2Array([p + Vector2(-s, -s * (0.4 + flap)), p, p + Vector2(s, -s * (0.4 + flap))]),
			Color(near_color, 0.7), maxf(s * 0.18, 1.2), true)
	for k in _kites:
		var p: Vector2 = k["pos"] + Vector2(sin(_time * 0.6 + k["phase"]) * 8.0, cos(_time * 0.9 + k["phase"]) * 5.0)
		var s: float = k["size"]
		draw_line(p + Vector2(0, s * 0.5), Vector2(p.x + s * 6.0, base + h * 0.04), Color(1, 1, 1, 0.12), 1.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.6), p + Vector2(s * 0.5, 0),
			p + Vector2(0, s * 0.5), p + Vector2(-s * 0.5, 0)]), Color(k["color"], 0.85))
	# Farthest skyline, nearly lost in the haze; the far one with a radio mast; a band of
	# haze; the middle skyline with lit windows; more haze.
	draw_set_transform(_shift(0.25))
	var farthest := far_color.lerp(low, 0.55)
	for shape in _farthest:
		draw_colored_polygon(shape, farthest)
	draw_set_transform(_shift(0.35))
	_draw_mast(Vector2(w * 0.405, base + h * 0.012), h * 0.2, far_color)
	for shape in _far:
		draw_colored_polygon(shape, far_color)
	_rims(_far, sun, w, 0.3)
	draw_set_transform(Vector2.ZERO)
	_haze(base - h * 0.01, h * 0.06, low, 0.45)
	draw_set_transform(_shift(0.6))
	for shape in _mid:
		draw_colored_polygon(shape, mid_color)
	_rims(_mid, sun, w, 0.45)
	for win in _windows:
		var flicker := 0.75 + 0.25 * sin(_time * 0.9 + win.position.x * 0.37)
		draw_rect(win, Color(window_color, 0.55 * flicker))
		draw_rect(win.grow(2.0), Color(window_color, 0.1 * flicker))
	# Warm rim light along the middle roofs facing the sun.
	draw_set_transform(Vector2.ZERO)
	_haze(base + h * 0.03, h * 0.08, low.lerp(mid_color, 0.4), 0.35)
	# Near layer: wires, the pole, the roofs, the palm.
	draw_set_transform(_shift(1.0))
	for wire in _wires:
		draw_polyline(wire, Color(near_color, 0.8), 1.3, true)
	draw_rect(Rect2(w * 0.56 - 3.0, h * 0.6, 6.0, h * 0.42), near_color)
	draw_rect(Rect2(w * 0.56 - 22.0, h * 0.618, 44.0, 4.0), near_color)
	for shape in _near:
		draw_colored_polygon(shape, near_color)
	_rims(_near, sun, w, 0.35)
	var sway := sin(_time * 0.8) * 0.012 if animate else 0.0
	var palm_foot := Vector2(w * 0.885, h * 0.88)
	draw_set_transform(_shift(1.0) + palm_foot, sway, Vector2.ONE)
	for shape in _palm:
		var moved := PackedVector2Array()
		for p in shape:
			moved.append(p - palm_foot)
		draw_colored_polygon(moved, near_color)
	draw_set_transform(Vector2.ZERO)
	# Shade the left side so the menu column reads, and a soft vignette.
	if left_shade > 0.0:
		var shade := Color(sky_colors[0].darkened(0.3), left_shade)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.55, 0), Vector2(w * 0.55, h), Vector2(0, h)]),
			PackedColorArray([shade, Color(shade, 0.0), Color(shade, 0.0), shade]))
	var v := Color(0.02, 0.03, 0.06, 0.35)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.12), Vector2(0, h * 0.12)]),
		PackedColorArray([v, v, Color(v, 0.0), Color(v, 0.0)]))
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.86), Vector2(w, h * 0.86), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(v, 0.0), Color(v, 0.0), v, v]))


## Wide soft shafts: a few broad fans from the sun, turning slowly, under the fine rays.
func _draw_wide_rays(sun: Vector2, w: float) -> void:
	var reach := w * 1.1
	for i in wide_rays:
		var a := lerpf(PI * 1.08, PI * 1.92, (i + 0.5) / wide_rays) + sin(_time * 0.04 + i * 2.1) * 0.08
		var spread := 0.07 + 0.04 * (0.5 + 0.5 * sin(i * 3.1))
		var strength := wide_ray_strength * (0.6 + 0.4 * sin(_time * 0.21 + i * 0.9))
		var c0 := Color(glow_color, strength)
		var c1 := Color(glow_color, 0.0)
		draw_polygon(PackedVector2Array([sun, sun + Vector2(cos(a - spread), sin(a - spread)) * reach,
			sun + Vector2(cos(a + spread), sin(a + spread)) * reach]), PackedColorArray([c0, c1, c1]))


## A warm line along the top edge of each block, brighter toward the sun.
func _rims(shapes: Array[PackedVector2Array], sun: Vector2, w: float, strength: float) -> void:
	for shape in shapes:
		if shape.size() != 4 or not is_equal_approx(shape[0].y, shape[1].y):
			continue
		var mid_x := (shape[0].x + shape[1].x) * 0.5
		var near := 1.0 - clampf(absf(mid_x - sun.x) / (w * 0.55), 0.0, 1.0)
		var a := strength * (0.25 + 0.75 * near * near)
		draw_line(shape[0] + Vector2(0, 0.6), shape[1] + Vector2(0, 0.6), Color(rim_color, a), 1.4, true)


## A lattice radio mast standing on the far rooftops, with a red light blinking at its top.
func _draw_mast(foot: Vector2, height: float, col: Color) -> void:
	var top := foot + Vector2(0, -height)
	var half := height * 0.06
	var left := foot + Vector2(-half, 0)
	var right := foot + Vector2(half, 0)
	draw_line(left, top, col, 2.0, true)
	draw_line(right, top, col, 2.0, true)
	var steps := 9
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var a := left.lerp(top, t0)
		var b := right.lerp(top, t1)
		var c := right.lerp(top, t0)
		var d := left.lerp(top, t1)
		draw_line(a, b, Color(col, 0.8), 1.0, true)
		draw_line(c, d, Color(col, 0.8), 1.0, true)
	draw_rect(Rect2(top + Vector2(-half * 0.9, height * 0.12), Vector2(half * 1.8, 2.0)), col)
	var blink := 0.5 + 0.5 * sin(_time * 2.6)
	draw_circle(top, 2.2, Color(1.0, 0.25, 0.2, 0.5 + 0.5 * blink), true, -1.0, true)
	_puff(top, Vector2(9, 9), Color(1.0, 0.3, 0.2, 0.35 * blink))


func _draw_rays(sun: Vector2, r: float, w: float, h: float) -> void:
	var reach := w * 0.9
	for i in rays:
		var a := lerpf(PI * 1.05, PI * 1.95, (i + 0.5) / rays) + sin(_time * 0.07 + i * 1.7) * 0.05
		var spread := 0.02 + 0.025 * (0.5 + 0.5 * sin(i * 2.3))
		var strength := ray_strength * (0.55 + 0.45 * sin(_time * 0.35 + i * 1.3))
		var p1 := sun + Vector2(cos(a - spread), sin(a - spread)) * reach
		var p2 := sun + Vector2(cos(a + spread), sin(a + spread)) * reach
		var c0 := Color(sun_color, strength)
		var c1 := Color(glow_color, 0.0)
		draw_polygon(PackedVector2Array([sun + Vector2(cos(a), sin(a)) * r * 0.8, p1, p2]),
			PackedColorArray([c0, c1, c1]))


func _draw_cloud(c: Dictionary, w: float, h: float, base: float, sun: Vector2) -> void:
	var depth: float = c["depth"]
	var drift := _time * 5.0 * (0.4 + depth * 0.5)
	var cw: float = c["w"] * w * (0.7 + depth * 0.3)
	var cx := fposmod(c["x"] * w + drift, w + cw * 2.0) - cw
	var cy: float = c["y"] * h
	draw_set_transform(_shift(0.1 + depth * 0.15))
	var lit := clampf(cy / base, 0.0, 1.0)
	var body := cloud_high.lerp(cloud_low, lit)
	var alpha := 0.5 + 0.25 * clampf(depth - 0.5, 0.0, 1.0)
	var toward := (sun - Vector2(cx, cy)).normalized()
	var puffs: Array = c["puffs"]
	# Shadowed underside first, then the body, then the lit rim on the sun side. Each puff is
	# a soft round texture, wider than tall.
	for p: Vector3 in puffs:
		var pc := Vector2(cx + p.x * cw, cy + p.y * cw * 0.35)
		_puff(pc + Vector2(0, cw * 0.035), Vector2(p.z * cw * 0.62, p.z * cw * 0.34), Color(body.darkened(0.3), alpha * 0.5))
	for p: Vector3 in puffs:
		var pc := Vector2(cx + p.x * cw, cy + p.y * cw * 0.35)
		_puff(pc, Vector2(p.z * cw * 0.58, p.z * cw * 0.32), Color(body, alpha * 0.75))
	for p: Vector3 in puffs:
		var pc := Vector2(cx + p.x * cw, cy + p.y * cw * 0.35)
		_puff(pc + toward * p.z * cw * 0.1 - Vector2(0, p.z * cw * 0.05), Vector2(p.z * cw * 0.36, p.z * cw * 0.16),
			Color(cloud_rim, 0.35 * alpha))
	draw_set_transform(Vector2.ZERO)


func _puff(c: Vector2, half: Vector2, col: Color) -> void:
	if _soft:
		draw_texture_rect(_soft, Rect2(c - half, half * 2.0), false, col)


func _haze(y: float, height: float, c: Color, a: float) -> void:
	var w := size.x
	draw_polygon(PackedVector2Array([Vector2(0, y - height), Vector2(w, y - height), Vector2(w, y), Vector2(0, y),
		Vector2(0, y + height), Vector2(w, y + height)]).slice(0, 4),
		PackedColorArray([Color(c, 0.0), Color(c, 0.0), Color(c, a), Color(c, a)]))
	draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(w, y), Vector2(w, y + height), Vector2(0, y + height)]),
		PackedColorArray([Color(c, a), Color(c, a), Color(c, 0.0), Color(c, 0.0)]))


static func _rect(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])


static func _ellipse(c: Vector2, rx: float, ry: float, steps := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * i / steps
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
