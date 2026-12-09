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
const CUT_SETTINGS := preload("res://tuning/cut.tres")
const AI_SETTINGS := preload("res://tuning/ai_rival.tres")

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
		"cut":
			await test_cut()
		"ai":
			await test_ai()
		"match":
			await test_match()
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


func _new_cut_manager(a: Flyer, b: Flyer) -> CutManager:
	var cm := CutManager.new()
	cm.settings = CUT_SETTINGS
	cm.effects_enabled = false
	_world.add_child(cm)
	cm.register(a)
	cm.register(b)
	return cm


## Point at fraction `f` along a flyer's string.
func _line_point(fl: Flyer, f: float) -> Vector3:
	var pts := fl.line.points
	return pts[clampi(int(round(f * (pts.size() - 1))), 0, pts.size() - 1)]


## Lay a flyer's string out straight from `a` to `b` (no velocity).
func _place_line(fl: Flyer, a: Vector3, b: Vector3) -> void:
	var n := fl.line.segment_count()
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		fl.line.points[i] = p
		fl.line.prev_points[i] = p


## One attack: B hunts A's line and pulls once crossed, A flies idle. Returns
## {winner, victim, contact_time, time, kite} where kite is A's kite at the start.
func _attack_round(a: Flyer, b: Flyer, cm: CutManager, seconds: float, verbose: bool) -> Dictionary:
	a.launch_kite()
	b.launch_kite()
	a.pull = false
	b.pull = false
	await _run(5.0)
	var res := {"victim": null, "attacker": null, "contact_time": -1.0, "time": seconds, "kite": a.kite}
	var on_cut := func(victim: Flyer, attacker: Flyer, _p: Vector3) -> void:
		res["victim"] = victim
		res["attacker"] = attacker
	cm.line_cut.connect(on_cut)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	while t < seconds and res["victim"] == null:
		if b.has_kite_in_air() and a.has_kite_in_air():
			# B's string passes through the target when B's kite sits on the ray from
			# B's hand through it. Fly there and past it, so B's string hooks over A's.
			var target := _line_point(a, 0.7)
			var on_ray := b.hand_position() + (target - b.hand_position()).normalized() * b.line_length
			var sweep := on_ray - b.kite_position()
			var beyond := on_ray + sweep.normalized() * 6.0
			if cm.is_engaged(b):
				if res["contact_time"] < 0.0:
					res["contact_time"] = t
				# Hooked: keep pressing into A's line and pull to saw.
				var pang := _aim(b, cm.press_direction(b))
				b.pull = true
				if verbose:
					var kv := b.kite.linear_velocity
					print("    hooked fracA=%.2f fracB=%.2f press=(%5.2f %5.2f %5.2f) aim_err=%4.0f kite v=(%5.1f %5.1f %5.1f) v.press=%5.1f rateB=%5.1f TB=%4.1f" % [
						cm.contact_fraction(a), cm.contact_fraction(b), cm.press_direction(b).x, cm.press_direction(b).y,
						cm.press_direction(b).z, rad_to_deg(pang), kv.x, kv.y, kv.z, kv.dot(cm.press_direction(b)), b.line_rate, b.tension])
			else:
				var ang := _aim(b, beyond - b.kite_position())
				b.pull = ang < deg_to_rad(30.0)
		if verbose and int(t / dt) % 30 == 0 and b.has_kite_in_air():
			var bk := b.kite_position() - a.hand_position()
			var ak := a.kite_position() - a.hand_position()
			print("    A kite (%5.1f %5.1f %6.1f)  B kite (%5.1f %5.1f %6.1f)  B line %.1f nose (%5.2f %5.2f %5.2f) steer %5.2f" % [
				ak.x, ak.y, ak.z, bk.x, bk.y, bk.z, b.line_length,
				b.kite.nose_direction().x, b.kite.nose_direction().y, b.kite.nose_direction().z, b.steer])
		if verbose and int(t / dt) % 30 == 0:
			print("  t=%4.1f contact=%s hpA=%.2f hpB=%.2f TA=%4.1f TB=%4.1f rateB=%5.1f slide=%5.1f gapB->A=%5.1f" % [
				t, cm.contact_active, CutManager.line_health(a), CutManager.line_health(b), a.tension, b.tension,
				b.line_rate, cm.contact_slide_speed, b.kite_position().distance_to(_line_point(a, 0.65))])
		await get_tree().physics_frame
		t += dt
	res["time"] = t
	cm.line_cut.disconnect(on_cut)
	b.pull = false
	b.steer = 0.0
	return res


func test_cut() -> void:
	print("-- cut: B hunts A's line and pulls, A flies idle (field wind, 45 m lines, B upwind)")
	await _new_world(WIND_FIELD)
	# Fights happen on long lines, and here B stands upwind of A so all of A's line
	# is inside B's wind window. (Attacking from the side is the AI test's job.)
	var long_a := LINE_PLAYER.duplicate() as LineSettings
	var long_b := LINE_RIVAL.duplicate() as LineSettings
	long_a.start_length = 45.0
	long_b.start_length = 45.0
	var a := _new_flyer(Vector3.ZERO, long_a)
	var b := _new_flyer(Vector3(6, 0, 12), long_b)
	var cm := _new_cut_manager(a, b)
	cm.log_events = Game.flags.has("verbose")
	var res := await _attack_round(a, b, cm, 25.0, Game.flags.has("verbose"))
	var cut_kite: Kite = res["kite"]
	print("  first contact %.1f s, cut at %.1f s, victim=%s" % [res["contact_time"], res["time"],
		(res["victim"] as Flyer).name if res["victim"] else "none"])
	_check(res["contact_time"] >= 0.0, "cut: lines make contact (%.1f s)" % res["contact_time"])
	_check(res["victim"] == a, "cut: the pulling attacker cuts the idle line")
	_check(not a.has_kite_in_air() and a.line == null, "cut: victim has no kite on a line")

	print("-- cut: the cut kite drifts away downwind")
	var start := cut_kite.global_position if is_instance_valid(cut_kite) else Vector3.ZERO
	await _run(5.0)
	if is_instance_valid(cut_kite):
		var moved := cut_kite.global_position - start
		var down := Wind.current.mean_direction()
		print("  in 5 s: downwind %.1f m, height %.1f -> %.1f m, free=%s" % [
			moved.dot(down), start.y, cut_kite.global_position.y, cut_kite.is_free])
		_check(cut_kite.is_free, "drift: kite is free of the line")
		_check(moved.dot(down) > 8.0, "drift: kite drifts downwind (%.1f m)" % moved.dot(down))
		_check(cut_kite.global_position.is_finite(), "drift: kite state stays finite")
	else:
		_fail("drift: cut kite still exists after 5 s")
	_check(b.has_kite_in_air(), "cut: attacker keeps flying")

	print("-- cut: attacker wins repeated rounds")
	var wins := 0
	var rounds := 3
	for r in rounds:
		var rr := await _attack_round(a, b, cm, 25.0, false)
		var who := "none"
		if rr["victim"] == a:
			wins += 1
			who = "A (idle) cut"
		elif rr["victim"] == b:
			who = "B (attacker) cut"
		print("  round %d: contact %.1f s, ended %.1f s, %s" % [r + 1, rr["contact_time"], rr["time"], who])
	_check(wins >= 2, "cut: pulling attacker wins most rounds (%d/%d)" % [wins, rounds])

	print("-- cut: lines crossing fast between two frames still touch (no tunnelling)")
	await _new_world(WIND_FIELD)
	var p := _new_flyer(Vector3(0, 0, 40), LINE_PLAYER)
	var q := _new_flyer(Vector3(40, 0, 0), LINE_RIVAL)
	p.launch_kite()
	q.launch_kite()
	await get_tree().physics_frame
	for fl in [p, q]:
		(fl as Flyer).set_physics_process(false)
		(fl as Flyer).kite.freeze = true
	var cm2 := _new_cut_manager(p, q)
	# P's string runs along X; Q's string along Z, 1 m above, then 1 m below one frame later.
	_place_line(p, Vector3(-20, 20, 0), Vector3(20, 20, 0))
	_place_line(q, Vector3(0, 21, 20), Vector3(0, 21, -20))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var touching_before := cm2.contact_active
	_place_line(q, Vector3(0, 19, 20), Vector3(0, 19, -20))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mid_q := _line_point(q, 0.5)
	var mid_p := _line_point(p, 0.5)
	print("  before: touching=%s  after crossing: touching=%s, Q at y=%.2f, P at y=%.2f" % [
		touching_before, cm2.contact_active, mid_q.y, mid_p.y])
	_check(not touching_before, "tunnel: lines 1 m apart are not touching")
	_check(cm2.contact_active, "tunnel: a fast crossing is caught as contact")
	_check(mid_q.y > mid_p.y, "tunnel: the lines are held on their original sides")

	print("-- cut: pulling while crossed protects your line (synthetic, lines held still)")
	p.line.health = 1.0
	q.line.health = 1.0
	p.tension = 10.0
	q.tension = 10.0
	p.line_rate = 0.0
	q.line_rate = -5.0  # Q reels in
	cm2.effects_enabled = true  # also exercise sparks and sound while touching
	await _run(1.0)
	var hp := CutManager.line_health(p)
	var hq := CutManager.line_health(q)
	print("  after 1 s: idle line health %.2f, pulling line health %.2f" % [hp, hq])
	_check(cm2.contact_active, "rule: lines stay in contact")
	_check(1.0 - hp > 3.0 * (1.0 - hq), "rule: the idle line wears much faster than the pulling line")


## A world built from a real match location (props, wind, flyer spots).
func _new_location(id: String) -> Location:
	if _world:
		_world.queue_free()
		await get_tree().physics_frame
	_world = Node3D.new()
	add_child(_world)
	var path: String = Game.LOCATIONS[id]["scene"]
	var loc := (load(path) as PackedScene).instantiate() as Location
	_world.add_child(loc)
	var wind := Wind.new()
	wind.settings = loc.wind_settings
	_world.add_child(wind)
	return loc


func _new_ai(f: Flyer, opponent: Flyer, cm: CutManager) -> AIPilot:
	var ai := AIPilot.new()
	ai.settings = AI_SETTINGS
	ai.opponent = opponent
	ai.cuts = cm
	f.add_child(ai)
	return ai


func _place(f: Flyer, spot: Marker3D) -> void:
	f.global_transform = spot.global_transform


## Run until a line is cut or time runs out. Returns {victim, time, crashes}.
func _fight(a: Flyer, b: Flyer, cm: CutManager, seconds: float, label: String, ais: Array) -> Dictionary:
	var res := {"victim": null, "time": seconds}
	var on_cut := func(victim: Flyer, _att: Flyer, _p: Vector3) -> void:
		if res["victim"] == null:
			res["victim"] = victim
	cm.line_cut.connect(on_cut)
	_crashes = 0
	var crash_relaunch := func(f: Flyer) -> void: f.launch_kite()
	for f in [a, b]:
		(f as Flyer).kite_crashed.connect(crash_relaunch)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	var verbose := Game.flags.has("verbose")
	while t < seconds and res["victim"] == null:
		if int(t / dt) % 60 == 0 and (verbose or int(t / dt) % 600 == 0):
			var line := "  %s t=%4.0f" % [label, t]
			for f in [a, b]:
				var fl := f as Flyer
				var h: float = fl.kite_position().y - fl.hand_position().y if fl.has_kite_in_air() else 0.0
				line += "  %s: h=%4.1f line=%4.1f hp=%.2f" % [fl.name, h, fl.line_length, CutManager.line_health(fl)]
			for ai in ais:
				line += "  %s=%s" % [(ai as AIPilot).flyer.name, (ai as AIPilot).state_name()]
			print(line)
		await get_tree().physics_frame
		t += dt
	res["time"] = t
	res["crashes"] = _crashes
	cm.line_cut.disconnect(on_cut)
	for f in [a, b]:
		(f as Flyer).kite_crashed.disconnect(crash_relaunch)
	return res


func test_ai() -> void:
	for id in ["rooftop", "field"]:
		print("-- ai: AI rival attacks an idle player (%s, real spots)" % id)
		var loc := await _new_location(id)
		var p := _new_flyer(Vector3.ZERO, LINE_PLAYER)
		var r := _new_flyer(Vector3.ZERO, LINE_RIVAL)
		p.name = "Player"
		r.name = "Rival"
		_place(p, loc.player_spot)
		_place(r, loc.rival_spot)
		var cm := _new_cut_manager(p, r)
		var ai := _new_ai(r, p, cm)
		ai.debug = Game.flags.has("ai-debug")
		p.launch_kite()
		r.launch_kite()
		var res := await _fight(p, r, cm, 60.0, id, [ai])
		var who: String = (res["victim"] as Flyer).name if res["victim"] else "nobody"
		print("  -> %s cut after %.1f s (crashes %d)" % [who, res["time"], res["crashes"]])
		_check(res["victim"] == p, "ai (%s): rival cuts the idle player within 60 s (%.1f s)" % [id, res["time"]])
		_check(res["crashes"] <= 1, "ai (%s): rival flies without crashing (crashes=%d)" % [id, res["crashes"]])

	print("-- ai: AI vs AI (rooftop)")
	var loc2 := await _new_location("rooftop")
	var p2 := _new_flyer(Vector3.ZERO, LINE_PLAYER)
	var r2 := _new_flyer(Vector3.ZERO, LINE_RIVAL)
	p2.name = "Player"
	r2.name = "Rival"
	_place(p2, loc2.player_spot)
	_place(r2, loc2.rival_spot)
	var cm2 := _new_cut_manager(p2, r2)
	var ai_p := _new_ai(p2, r2, cm2)
	var ai_r := _new_ai(r2, p2, cm2)
	p2.launch_kite()
	r2.launch_kite()
	var res2 := await _fight(p2, r2, cm2, 90.0, "ai-ai", [ai_p, ai_r])
	var who2: String = (res2["victim"] as Flyer).name if res2["victim"] else "nobody"
	print("  -> %s cut after %.1f s (crashes %d)" % [who2, res2["time"], res2["crashes"]])
	_check(res2["victim"] != null, "ai vs ai: someone gets cut within 90 s (%.1f s)" % res2["time"])
	_check(res2["crashes"] <= 2, "ai vs ai: few crashes (crashes=%d)" % res2["crashes"])


func test_match() -> void:
	var scene := load("res://src/match/match.tscn") as PackedScene
	for id in ["rooftop", "field"]:
		print("-- match: full match on %s, both kites flown by the AI (--autopilot)" % id)
		if _world:
			_world.queue_free()
			_world = null
			await get_tree().physics_frame
		Game.selected_location = id
		Game.autopilot = true
		var m := scene.instantiate() as Match
		add_child(m)
		var cuts_seen: Array[int] = [0, 0]  # player, rival (arrays: lambdas capture by value)
		var crashes: Array[int] = [0]
		m.scored.connect(func(att: Flyer, _v: Flyer) -> void:
			cuts_seen[0 if att == m.player else 1] += 1)
		m.kite_crashed.connect(func(_f: Flyer) -> void: crashes[0] += 1)
		await get_tree().physics_frame
		var locked := not m.player.controls_enabled and not m.rival.controls_enabled and not m.cuts.enabled
		_check(m.phase == Match.Phase.COUNTDOWN and locked, "match (%s): countdown locks controls and cutting" % id)
		var dt := 1.0 / Engine.physics_ticks_per_second
		var t := 0.0
		var finite := true
		var playing_seen := false
		while m.phase != Match.Phase.FINISHED and t < m.settings.duration + m.settings.countdown + 10.0:
			await get_tree().physics_frame
			t += dt
			playing_seen = playing_seen or m.phase == Match.Phase.PLAYING
			if int(t / dt) % 600 == 0:
				print("  t=%5.1f clock=%5.1f score %d-%d phase=%s" % [t, m.time_left, m.player_cuts, m.rival_cuts,
					Match.Phase.keys()[m.phase]])
			for f in [m.player, m.rival]:
				var fl := f as Flyer
				if fl.has_kite_in_air() and not fl.kite.global_position.is_finite():
					finite = false
		var result_name: String = Match.Result.keys()[m.result]
		print("  finished at t=%.1f s: %d-%d %s (crashes %d)" % [t, m.player_cuts, m.rival_cuts, result_name, crashes[0]])
		var by_score := m.settings.cuts_to_win > 0 and maxi(m.player_cuts, m.rival_cuts) >= m.settings.cuts_to_win
		_check(playing_seen, "match (%s): the fight starts after the countdown" % id)
		_check(m.phase == Match.Phase.FINISHED, "match (%s): the match finishes" % id)
		_check(by_score or m.time_left <= 0.0, "match (%s): it ends on time or on %d cuts" % [id, m.settings.cuts_to_win])
		_check(m.player_cuts == cuts_seen[0] and m.rival_cuts == cuts_seen[1], "match (%s): score matches the cuts" % id)
		var want := Match.Result.DRAW
		if m.player_cuts > m.rival_cuts:
			want = Match.Result.PLAYER_WIN
		elif m.rival_cuts > m.player_cuts:
			want = Match.Result.RIVAL_WIN
		_check(m.result == want, "match (%s): result matches the score (%s)" % [id, result_name])
		_check(m.player_cuts + m.rival_cuts >= 1, "match (%s): at least one cut happens" % id)
		_check(finite, "match (%s): kite states stay finite" % id)
		_check(not m.player.controls_enabled and not m.cuts.enabled, "match (%s): controls lock at the end" % id)
		m.queue_free()
		Engine.time_scale = 1.0
		await get_tree().physics_frame
	Game.autopilot = false

