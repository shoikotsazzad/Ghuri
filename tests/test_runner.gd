extends Node3D
## Headless simulation tests. Each test builds a small world (wind, ground,
## flyers), drives the same inputs a player would, prints telemetry and checks
## pass criteria. Run with tests/run_tests.sh or:
##   Godot --headless --path . res://tests/test_runner.tscn --fixed-fps 60 -- --test=flight

const FLYER_SCENE := preload("res://src/flyer/flyer.tscn")
const KITE_SETTINGS := preload("res://tuning/kite.tres")
const LINE_PLAYER := preload("res://tuning/line_player.tres")
const LINE_RIVAL := preload("res://tuning/line_rival.tres")
const WIND_FIELD := preload("res://tuning/wind_field.tres")
const WIND_ROOFTOP := preload("res://tuning/wind_rooftop.tres")

var _failures: Array[String] = []
var _checks := 0
var _world: Node3D
var _crashes := 0


func _ready() -> void:
	var test_name: String = Game.flags.get("test", "flight")
	Kite.seed_base = int(Game.flags.get("seed", "1234"))
	await get_tree().process_frame
	match test_name:
		"flight":
			await test_flight()
		"dive":
			await test_dive_debug()
		"line":
			await test_line()
		_:
			_fail("unknown test '%s'" % test_name)
	_finish()


# ---------------------------------------------------------------- helpers

func _check(ok: bool, what: String) -> void:
	_checks += 1
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		_failures.append(what)


func _fail(what: String) -> void:
	_check(false, what)


func _finish() -> void:
	print("RESULT: %d/%d checks passed" % [_checks - _failures.size(), _checks])
	get_tree().quit(1 if not _failures.is_empty() else 0)


func _new_world(wind_settings: WindSettings) -> Wind:
	if _world:
		_world.queue_free()
		await get_tree().physics_frame
	_world = Node3D.new()
	add_child(_world)
	var wind := Wind.new()
	wind.settings = wind_settings
	_world.add_child(wind)
	var ground := BlockProp.new()
	ground.size = Vector3(800, 1, 800)
	ground.position = Vector3(0, -1, 0)
	_world.add_child(ground)
	return wind


func _new_flyer(pos: Vector3, line: LineSettings) -> Flyer:
	var f := FLYER_SCENE.instantiate() as Flyer
	f.kite_settings = KITE_SETTINGS
	f.line_settings = line
	f.position = pos
	_world.add_child(f)
	f.kite_crashed.connect(func(_f: Flyer) -> void: _crashes += 1)
	return f


## Run the simulation for `seconds`, calling `control(t)` before each physics frame.
func _run(seconds: float, control: Callable = Callable()) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var frames := int(seconds / dt)
	for i in frames:
		if control.is_valid():
			control.call(i * dt)
		await get_tree().physics_frame


func _elevation_deg(f: Flyer) -> float:
	var d := f.kite_position() - f.hand_position()
	return rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0)))


func _telemetry(label: String, f: Flyer) -> String:
	var k := f.kite
	var rel := f.kite_position() - f.hand_position()
	return "%s pos=(%6.1f %5.1f %6.1f) elev=%5.1f line=%5.1f T=%5.2f aoa=%5.1f ctrl=%.2f v=%5.1f nose=(%5.2f %5.2f %5.2f)" % [
		label, rel.x, rel.y, rel.z, _elevation_deg(f), f.line_length, f.tension,
		rad_to_deg(k.angle_of_attack), k.bridle_control, k.linear_velocity.length(),
		k.nose_direction().x, k.nose_direction().y, k.nose_direction().z]


## Steer the kite's nose toward a world direction. Returns the remaining angle (rad).
func _aim(f: Flyer, desired: Vector3) -> float:
	var face := f.kite.face_direction()
	var d := (desired - face * desired.dot(face)).normalized()
	var ang := f.kite.nose_direction().signed_angle_to(d, face)
	f.steer = clampf(-ang * 2.5, -1.0, 1.0)
	return absf(ang)


func _valid(f: Flyer) -> bool:
	return is_instance_valid(f.kite) and f.kite.global_position.is_finite()


# ---------------------------------------------------------------- tests

func test_flight() -> void:
	print("-- flight: idle (no input) for 20 s, field wind")
	await _new_world(WIND_FIELD)
	var f := _new_flyer(Vector3.ZERO, LINE_PLAYER)
	f.launch_kite()
	_crashes = 0
	var min_height := 1e9
	for sec in 20:
		await _run(1.0)
		if not _valid(f):
			break
		min_height = minf(min_height, f.kite_position().y)
		if sec % 2 == 1:
			print(_telemetry("  t=%2ds" % (sec + 1), f))
	_check(_valid(f), "idle: kite state stays finite")
	_check(_crashes == 0, "idle: kite does not crash (crashes=%d)" % _crashes)
	_check(min_height > 3.0, "idle: kite stays airborne (min height %.1f m)" % min_height)

	print("-- flight: rhythm (release 1.6 s / pull 0.6 s) for 24 s")
	f.launch_kite()
	_crashes = 0
	var rhythm_min_h := 1e9
	var pump := func(t: float) -> void: f.pull = fmod(t, 2.2) >= 1.6
	for sec in 24:
		await _run(1.0, pump)
		if not _valid(f):
			break
		rhythm_min_h = minf(rhythm_min_h, f.kite_position().y)
		if sec % 3 == 2 or Game.flags.has("verbose"):
			print(_telemetry("  t=%2ds" % (sec + 1), f))
	f.pull = false
	_check(_crashes == 0, "rhythm: kite does not crash (crashes=%d)" % _crashes)
	_check(rhythm_min_h > 5.0, "rhythm: kite stays up (min height %.1f m)" % rhythm_min_h)
	_check(f.line_length > 8.0 and f.line_length < 90.0, "rhythm: line stays in play (%.1f m)" % f.line_length)

	print("-- flight: dive (nose down + pull until 8 m lower), then recover (nose up)")
	f.launch_kite()
	await _run(12.0)
	_crashes = 0
	var h0 := f.kite_position().y
	for i in 180:
		if f.kite_position().y < h0 - 8.0:
			break
		f.pull = _aim(f, Vector3.DOWN) < deg_to_rad(40.0)
		await get_tree().physics_frame
	var h_dive := f.kite_position().y
	print(_telemetry("  after dive ", f))
	var recover_min: Array[float] = [1e9]
	await _run(6.0, func(_t: float) -> void:
		f.pull = _aim(f, Vector3.UP) < deg_to_rad(30.0)
		recover_min[0] = minf(recover_min[0], f.kite_position().y))
	f.pull = false
	f.steer = 0.0
	print(_telemetry("  recovered  ", f))
	print("  height: start %.1f -> after dive %.1f -> lowest %.1f" % [h0, h_dive, recover_min[0]])
	_check(recover_min[0] < h0 - 5.0, "dive: pulling with the nose down dives the kite (dropped %.1f m)" % (h0 - recover_min[0]))
	_check(_crashes == 0 and recover_min[0] > 2.0, "dive: kite pulls out of the dive (lowest %.1f m)" % recover_min[0])
	_check(_elevation_deg(f) > 25.0, "dive: kite climbs back up (elev %.1f deg)" % _elevation_deg(f))

	print("-- flight: aim the nose up-right, then up-left (closed-loop steering)")
	f.launch_kite()
	await _run(5.0)
	var x0 := (f.kite_position() - f.hand_position()).x
	_crashes = 0
	var right_up := Vector3(sin(deg_to_rad(65.0)), cos(deg_to_rad(65.0)), 0.0)
	var left_up := Vector3(-right_up.x, right_up.y, 0.0)
	await _run(3.0, func(_t: float) -> void: f.pull = _aim(f, right_up) < deg_to_rad(25.0))
	var x1 := (f.kite_position() - f.hand_position()).x
	print(_telemetry("  after right", f))
	await _run(4.0, func(_t: float) -> void: f.pull = _aim(f, left_up) < deg_to_rad(25.0))
	var x2 := (f.kite_position() - f.hand_position()).x
	print(_telemetry("  after left ", f))
	f.steer = 0.0
	f.pull = false
	print("  lateral x: start %.1f -> after right %.1f -> after left %.1f" % [x0, x1, x2])
	_check(x1 > x0 + 3.0, "steer: aiming right moves the kite right (dx=%.1f m)" % (x1 - x0))
	_check(x2 < x1 - 3.0, "steer: aiming left moves the kite left (dx=%.1f m)" % (x2 - x1))
	_check(_crashes == 0, "steer: no crash while steering (crashes=%d)" % _crashes)

	print("-- flight: holding pull for 4 s")
	f.launch_kite()
	await _run(5.0)
	var len0 := f.line_length
	var max_t: Array[float] = [0.0]  # array: lambdas capture locals by value
	await _run(4.0, func(_t: float) -> void:
		f.pull = true
		max_t[0] = maxf(max_t[0], f.tension))
	f.pull = false
	print(_telemetry("  after hold ", f))
	_check(f.line_length < len0 - 3.0, "hold: line is reeled in (%.1f -> %.1f m)" % [len0, f.line_length])
	_check(max_t[0] > 4.0, "hold: pulling builds real tension (max %.1f N)" % max_t[0])


func test_dive_debug() -> void:
	await _new_world(WIND_FIELD)
	var f := _new_flyer(Vector3.ZERO, LINE_PLAYER)
	f.launch_kite()
	await _run(6.0)
	var h0 := f.kite_position().y
	var t := 0.0
	var phase := "dive"
	for i in 480:
		if phase == "dive" and f.kite_position().y < h0 - 8.0:
			phase = "recover"
		var ang := _aim(f, Vector3.DOWN if phase == "dive" else Vector3.UP)
		f.pull = ang < deg_to_rad(40.0 if phase == "dive" else 30.0)
		if i % 6 == 0:
			var k := f.kite
			print("%5.2f %-7s h=%5.1f vy=%6.1f v=%5.1f aim=%5.0f pull=%d steer=%5.2f T=%5.1f ctrl=%.2f line=%5.1f rate=%5.1f aoa=%5.1f wroll=%6.1f" % [
				t, phase, f.kite_position().y, k.linear_velocity.y, k.linear_velocity.length(), rad_to_deg(ang), int(f.pull), f.steer,
				f.tension, k.bridle_control, f.line_length, f.line_rate, rad_to_deg(k.angle_of_attack),
				rad_to_deg(k.angular_velocity.dot(k.face_direction()))])
		await get_tree().physics_frame
		t += 1.0 / 60.0


func _polyline_length(pts: PackedVector3Array) -> float:
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	return total


## Largest distance of any string point from the straight hand-to-kite chord.
func _max_sag(pts: PackedVector3Array) -> float:
	var a := pts[0]
	var b := pts[pts.size() - 1]
	var worst := 0.0
	for p in pts:
		var closest := Geometry3D.get_closest_point_to_segment(p, a, b)
		worst = maxf(worst, p.distance_to(closest))
	return worst


func test_line() -> void:
	print("-- line: string follows the kite in steady flight (10 s)")
	await _new_world(WIND_ROOFTOP)
	var f := _new_flyer(Vector3(0, 12, 0), LINE_PLAYER)
	f.launch_kite()
	await _run(10.0)
	var pts := f.line.points
	var finite := true
	var above := true
	for p in pts:
		finite = finite and p.is_finite()
		above = above and p.y >= 0.0
	print("  points=%d line=%.1f m polyline=%.1f m sag=%.2f m T=%.1f N" % [
		pts.size(), f.line_length, _polyline_length(pts), _max_sag(pts), f.tension])
	_check(pts.size() == LINE_PLAYER.segments + 1, "line: has segments + 1 points")
	_check(finite and above, "line: all points finite and above ground")
	_check(pts[0].distance_to(f.hand_position()) < 0.01, "line: start pinned to the hand")
	_check(pts[pts.size() - 1].distance_to(f.kite.bridle_position()) < 0.3, "line: end follows the kite bridle")
	var ratio := _polyline_length(pts) / f.line_length
	_check(ratio > 0.97 and ratio < 1.06, "line: drawn length matches paid-out line (ratio %.3f)" % ratio)
	_check(_max_sag(pts) > 0.05, "line: bows in the wind even when taut (%.2f m)" % _max_sag(pts))

	print("-- line: slack line sags (kite pulled in, then released)")
	await _run(0.8, func(_t: float) -> void: f.pull = true)
	var slack_sag: Array[float] = [0.0]
	await _run(1.5, func(_t: float) -> void:
		f.pull = false
		slack_sag[0] = maxf(slack_sag[0], _max_sag(f.line.points)))
	print("  max sag after release: %.2f m (T now %.1f N)" % [slack_sag[0], f.tension])
	_check(slack_sag[0] > 0.4, "line: visibly sags when slack (%.2f m)" % slack_sag[0])

	print("-- line: cost of one string step")
	var t0 := Time.get_ticks_usec()
	for i in 600:
		f.line.simulate(1.0 / 60.0)
	var per_step := (Time.get_ticks_usec() - t0) / 600.0
	print("  %.0f us per step (%d segments, %d iterations)" % [per_step, LINE_PLAYER.segments, LINE_PLAYER.constraint_iterations])
	_check(per_step < 600.0, "line: one step costs under 0.6 ms (%.0f us)" % per_step)

	print("-- line: cutting splits the string in two")
	var n := f.line.segment_count()
	var piece := f.line.cut_at(n / 2)
	_world.add_child(piece)
	print("  hand side %d points (end pinned=%s), kite side %d points (start pinned=%s)" % [
		f.line.points.size(), f.line.pin_end, piece.points.size(), piece.pin_start])
	_check(f.line.points.size() + piece.points.size() == n + 1, "cut: no points lost")
	_check(f.line.pin_start and not f.line.pin_end, "cut: hand side keeps the hand, end free")
	_check(piece.pin_end and not piece.pin_start, "cut: kite side keeps the kite, start free")
	_check(not f.line.is_fighting() and not piece.is_fighting(), "cut: neither piece can fight")
