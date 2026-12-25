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
const ONLINE_SETTINGS := preload("res://tuning/online.tres")
const LOOPBACK_NET := preload("res://tests/loopback_net.gd")
const LOOPBACK_REFEREE := preload("res://tests/loopback_referee.gd")
const LOOPBACK_PROFILES := preload("res://tests/loopback_profiles.gd")

var _failures: Array[String] = []
var _checks := 0
var _world: Node3D
var _crashes := 0


func _ready() -> void:
	var test_name: String = Game.flags.get("test", "flight")
	Kite.seed_base = int(Game.flags.get("seed", "1234"))
	if Game.flags.has("physics-hz"):  # run_tests.sh name@fps:hz
		Engine.physics_ticks_per_second = int(Game.flags["physics-hz"])
		Engine.max_physics_steps_per_frame = maxi(8, Engine.physics_ticks_per_second / 15)
		print("physics at %d Hz" % Engine.physics_ticks_per_second)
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
		"launch":
			await test_launch()
		"launch_trace":
			await test_launch_trace()
		"menus":
			await test_menus()
		"prep":
			await test_prep()
		"local":
			await test_local()
		"online":
			await test_online()
		"story":
			await test_story()
		"festival":
			await test_festival()
		"audio":
			await test_audio()
		"weather":
			await test_weather()
		"chase":
			await test_chase()
		"workshop":
			await test_workshop()
		"kites":
			await test_kites()
		"kite_trace":
			await test_kite_trace()
		"spools":
			await test_spools()
		"rivalry":
			await test_rivalry()
		"faces":
			await test_faces()
		"safety":
			await test_safety()
		"social":
			await test_social()
		"save":
			await test_save()
		"input":
			await test_input()
		"storm":
			await test_storm()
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
		if id == "field":
			Game.add_penalty("Player", 0.15)  # as if the player nosedived last match
		var m := scene.instantiate() as Match
		add_child(m)
		var cuts_seen: Array[int] = [0, 0]  # player, rival (arrays: lambdas capture by value)
		var crashes: Array[int] = [0]
		m.scored.connect(func(att: Flyer, _v: Flyer) -> void:
			cuts_seen[0 if att == m.player else 1] += 1)
		m.kite_crashed.connect(func(_f: Flyer) -> void: crashes[0] += 1)
		var launches: Array[int] = [0]
		for fl: Flyer in [m.player, m.rival]:
			fl.kite_launched.connect(func(_f: Flyer) -> void: launches[0] += 1)
		await get_tree().physics_frame
		var grounded := (m.player.kite_state == Flyer.KiteState.GROUNDED or m.player.kite_state == Flyer.KiteState.HELD) \
			and m.rival.kite_state != Flyer.KiteState.FLYING
		_check(m.phase == Match.Phase.LAUNCH and grounded and not m.cuts.enabled and m.player.controls_enabled,
			"match (%s): starts in the launch phase, kites on the ground, no cutting" % id)
		if id == "field":
			_check(is_equal_approx(m.player.handling, 0.85) and Game.take_penalty("Player") == 0.0,
				"match (%s): last match's nosedive penalty applies once (handling %.2f)" % [id, m.player.handling])
		var dt := 1.0 / Engine.physics_ticks_per_second
		var t := 0.0
		var finite := true
		var playing_seen := false
		var launch_end := -1.0
		var clock_in_launch := m.time_left
		var both_up := false
		var limit := m.settings.duration + m.settings.countdown + m.settings.launch_time_limit + 10.0
		while m.phase != Match.Phase.FINISHED and t < limit:
			await get_tree().physics_frame
			t += dt
			if m.phase == Match.Phase.LAUNCH:
				clock_in_launch = m.time_left
			elif launch_end < 0.0:
				launch_end = t
				both_up = m.player.has_kite_in_air() and m.rival.has_kite_in_air()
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
		print("  launch phase took %.1f s (both up: %s), %d launches in the match" % [launch_end, both_up, launches[0]])
		_check(both_up and launch_end < m.settings.launch_time_limit,
			"match (%s): both kites launch from the ground (%.1f s)" % [id, launch_end])
		_check(is_equal_approx(clock_in_launch, m.settings.duration), "match (%s): the clock waits for the launch" % id)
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
		# After the result: both kites land and the lines wind onto the spools.
		# The reel takes over pack_up_delay after the result. A kite already
		# crashing at the whistle (diving low) may still hit the ground in that
		# coasting window: that crash is the match's, not the pack-up's.
		var coast := m.player.launch_settings.pack_up_delay
		var crashes_at_end := crashes[0]
		var pack_t := 0.0
		while not m.all_packed and pack_t < 120.0:
			await get_tree().physics_frame
			pack_t += dt
			if pack_t <= coast:
				if crashes[0] > crashes_at_end:
					print("  (a kite already diving at the whistle crashed %.2f s after it: not counted)" % pack_t)
				crashes_at_end = crashes[0]
			if int(pack_t / dt) % 300 == 0:
				var parts: Array[String] = []
				for fl: Flyer in [m.player, m.rival]:
					var rel := fl.kite_position() - fl.hand_position()
					parts.append("%s %s line=%.1f rel=(%.1f %.1f %.1f) T=%.1f" % [fl.name, Flyer.KiteState.keys()[fl.kite_state],
						fl.line_length, rel.x, rel.y, rel.z, fl.tension])
				print("  pack t=%4.1f  %s" % [pack_t, "   ".join(parts)])
		print("  packed up %.1f s after the result (player %s, rival %s)" % [pack_t,
			Flyer.KiteState.keys()[m.player.kite_state], Flyer.KiteState.keys()[m.rival.kite_state]])
		_check(m.all_packed, "match (%s): both kites land and pack away after the match (%.0f s)" % [id, pack_t])
		_check(crashes[0] == crashes_at_end, "match (%s): no crash while packing up (after the reel starts)" % id)
		m.queue_free()
		Engine.time_scale = 1.0
		await get_tree().physics_frame
	Game.autopilot = false


# ---------------------------------------------------------------- launch and landing

const LAUNCH := preload("res://tuning/launch.tres")
const STATE_NAMES := ["NONE", "GROUNDED", "HELD", "HELPER", "FLYING", "PACKED"]

## Per-run watch: biggest frame-to-frame kite move, lowest/highest height, events.
var _watch := {}


func _new_launch_flyer(pos: Vector3) -> Flyer:
	var f := _new_flyer(pos, LINE_PLAYER)
	f.launch_settings = LAUNCH
	f.kite_settings = KITE_SETTINGS.duplicate()
	f.kite_landed.connect(func(_f: Flyer) -> void: _watch["landed"] = int(_watch.get("landed", 0)) + 1)
	f.nosedive_started.connect(func(_f: Flyer) -> void: _watch["nosedive"] = true)
	f.nosedive_crashed.connect(func(_f: Flyer) -> void: _watch["nosedive_crash"] = true)
	f.kite_packed.connect(func(_f: Flyer) -> void: _watch["packed"] = true)
	return f


func _reset_watch() -> void:
	_watch = {"jump": 0.0, "max_h": -1e9, "prev": null, "warnings": {}, "states": [], "finite": true}
	_crashes = 0


## Track the kite each frame: jumps, height, warnings, state changes.
func _observe(f: Flyer) -> void:
	var st: String = STATE_NAMES[f.kite_state]
	var states: Array = _watch["states"]
	if states.is_empty() or states[-1] != st:
		states.append(st)
	if f.has_kite():
		var p := f.kite.global_position
		if not p.is_finite():
			_watch["finite"] = false
		if _watch["prev"] != null:
			_watch["jump"] = maxf(float(_watch["jump"]), p.distance_to(_watch["prev"]))
		_watch["prev"] = p
		_watch["max_h"] = maxf(float(_watch["max_h"]), p.y - f.hand_position().y)
	else:
		_watch["prev"] = null
	if f.warning != Flyer.Warning.NONE:
		(_watch["warnings"] as Dictionary)[Flyer.Warning.keys()[f.warning]] = true


func _launch_line(label: String, f: Flyer) -> String:
	var h := f.kite_position().y - f.hand_position().y
	var v := f.kite.linear_velocity.length() if f.has_kite() else 0.0
	return "  %s state=%s h=%5.1f line=%5.1f T=%5.1f v=%4.1f lift=%.2f warn=%s" % [
		label, STATE_NAMES[f.kite_state], h, f.line_length, f.tension, v,
		f.kite.lift_scale if f.has_kite() else 0.0, Flyer.Warning.keys()[f.warning]]


func _height(f: Flyer) -> float:
	return f.kite_position().y - f.hand_position().y


func test_launch() -> void:
	var verbose := Game.flags.has("verbose")
	var max_jump := KITE_SETTINGS.max_speed / Engine.physics_ticks_per_second * 1.1
	await _new_world(WIND_FIELD)

	# --- Hand launch in a normal field wind: lift, release, let line out.
	print("-- launch: hand launch (hold pull to lift, release, let line out)")
	_reset_watch()
	var f := _new_launch_flyer(Vector3.ZERO)
	f.ground_kite()
	var start_pos := f.kite.global_position
	await _run(0.5, func(_t: float) -> void: _observe(f))
	_check(f.kite_state == Flyer.KiteState.GROUNDED and f.kite.global_position.distance_to(start_pos) < 0.01,
		"hand: the kite starts still on the ground")
	await _run(1.0, func(_t: float) -> void:
		f.pull = true
		_observe(f))
	_check(f.kite_state == Flyer.KiteState.HELD and absf(f.kite.global_position.y - LAUNCH.chest_height) < 0.15,
		"hand: holding pull lifts the kite to chest height (%.2f m)" % f.kite.global_position.y)
	var clock := [0.0]
	var low_line_h := [0.0]
	for i in 10:
		await _run(2.0, func(_t: float) -> void:
			clock[0] += 1.0 / 60.0
			_player_climb(f, clock[0])
			if f.has_kite_in_air() and f.line_length < LAUNCH.min_climb_line - LAUNCH.climb_line_band:
				low_line_h[0] = maxf(low_line_h[0], _height(f))
			_observe(f))
		if verbose:
			print(_launch_line("t=%2ds" % ((i + 1) * 2), f))
	print(_launch_line("after 20 s", f) + " highest on a short line %.1f m" % low_line_h[0])
	_check(low_line_h[0] < 3.0, "hand: on a short line the kite stays low (max %.1f m above the hand)" % low_line_h[0])
	_check(f.has_kite_in_air() and _height(f) > 8.0, "hand: with enough line out it climbs away (h=%.1f m)" % _height(f))
	_check(f.line_length > LAUNCH.min_climb_line + 2.0, "hand: line runs out as it climbs (%.1f m)" % f.line_length)
	_check(_crashes == 0 and not _watch.has("landed"), "hand: no crash, no fall back (crashes=%d)" % _crashes)
	_check(float(_watch["jump"]) < max_jump and _watch["finite"],
		"hand: no jumps (largest step %.2f m/frame)" % float(_watch["jump"]))
	f.queue_free()

	# --- Too little wind: the kite can't climb and falls back to the ground.
	print("-- launch: weak wind (1.8 m/s)")
	var weak := WIND_FIELD.duplicate() as WindSettings
	weak.base_speed = 1.8
	weak.gust_strength = 0.0
	weak.gust_variation = 0.0
	await _new_world(weak)
	_reset_watch()
	f = _new_launch_flyer(Vector3.ZERO)
	f.ground_kite()
	await _run(1.0, func(_t: float) -> void:
		f.pull = true
		_observe(f))
	await _run(10.0, func(_t: float) -> void:
		f.pull = false
		_observe(f))
	print(_launch_line("after 10 s", f) + " max_h=%.1f states=%s warnings=%s" % [
		float(_watch["max_h"]), _watch["states"], (_watch["warnings"] as Dictionary).keys()])
	_check(float(_watch["max_h"]) < 2.0, "weak: the kite never climbs (max %.1f m above the hand)" % float(_watch["max_h"]))
	_check(f.kite_state == Flyer.KiteState.GROUNDED and _crashes == 0, "weak: it settles back on the ground, no crash")
	f.queue_free()

	# --- Helper launch: the helper walks out, a tug lifts it.
	print("-- launch: helper launch (walk out, tug)")
	await _new_world(WIND_FIELD)
	_reset_watch()
	f = _new_launch_flyer(Vector3.ZERO)
	f.use_helper = true
	f.ground_kite()
	var waited := 0.0
	while not f.helper_ready() and waited < 15.0:
		await _run(0.25, func(_t: float) -> void: _observe(f))
		waited += 0.25
	var out := Flyer._flat_distance(f.kite_position(), f.global_position)
	_check(f.helper_ready() and absf(out - LAUNCH.helper_distance) < 1.0,
		"helper: walks the kite out to %.1f m (%.1f m, %.1f s)" % [LAUNCH.helper_distance, out, waited])
	await _run(0.1, func(_t: float) -> void:
		f.pull = true
		_observe(f))
	await _run(12.0, func(t: float) -> void:
		f.pull = t < 1.5
		if f.has_kite_in_air():
			_aim(f, Vector3.UP)
		_observe(f))
	print(_launch_line("after 12 s", f))
	_check(f.has_kite_in_air() and _height(f) > 8.0, "helper: the tug lifts it and it climbs (h=%.1f m)" % _height(f))
	_check(_crashes == 0 and float(_watch["jump"]) < max_jump,
		"helper: no crash, no jumps (largest step %.2f m/frame)" % float(_watch["jump"]))
	f.queue_free()

	# --- Letting out line with no tension: the kite drops.
	print("-- launch: let out slack line")
	_reset_watch()
	f = _new_launch_flyer(Vector3.ZERO)
	f.launch_kite()
	await _run(6.0, func(_t: float) -> void:
		_aim(f, Vector3.UP)
		_observe(f))
	var h0 := _height(f)
	f.line_length += 12.0
	var min_lift := [1.0]
	await _run(3.0, func(_t: float) -> void:
		_aim(f, Vector3.UP)
		min_lift[0] = minf(min_lift[0], f.kite.lift_scale)
		_observe(f))
	print(_launch_line("after 3 s slack", f) + " h0=%.1f" % h0)
	_check(min_lift[0] < 0.5, "slack: lift fades below the tension threshold (%.2f)" % min_lift[0])
	_check(_height(f) < h0 - 2.0, "slack: the kite drops (%.1f -> %.1f m)" % [h0, _height(f)])
	f.queue_free()

	# --- Bridle height: low sinks, high dives and spins.
	print("-- launch: bridle height")
	var bridle := {}
	for b: float in [0.5, 0.2, 0.85]:
		_reset_watch()
		f = _new_launch_flyer(Vector3.ZERO)
		f.kite_settings.bridle_height = b
		f.launch_kite()
		var spin := [0.0]
		var elev := [0.0]
		await _run(15.0, func(t: float) -> void:
			if f.has_kite_in_air():
				spin[0] += absf(f.kite.angular_velocity.dot(f.kite.face_direction())) / 900.0
				if t > 5.0:
					elev[0] += _elevation_deg(f) / 600.0
			_observe(f))
		bridle[b] = {"spin": spin[0], "elev": elev[0], "warn": (_watch["warnings"] as Dictionary).keys(),
			"crashes": _crashes, "landed": _watch.has("landed")}
		print("  bridle %.2f: mean elevation %.1f deg, mean roll rate %.2f rad/s, warnings %s, crashes %d, landed %s" % [
			b, elev[0], spin[0], bridle[b]["warn"], _crashes, bridle[b]["landed"]])
		f.queue_free()
	_check(float(bridle[0.2]["elev"]) < float(bridle[0.5]["elev"]) - 8.0 or bridle[0.2]["landed"],
		"bridle: a low bridle flies lower or sinks to the ground")
	_check((bridle[0.2]["warn"] as Array).has("SINKING"), "bridle: the HUD warns the low-bridle kite is sinking")
	_check(float(bridle[0.85]["spin"]) > float(bridle[0.5]["spin"]) * 1.5,
		"bridle: a high bridle spins more (%.2f vs %.2f rad/s)" % [float(bridle[0.85]["spin"]), float(bridle[0.5]["spin"])])
	_check((bridle[0.85]["warn"] as Array).has("DIVING") or int(bridle[0.85]["crashes"]) > 0,
		"bridle: a high bridle dives (warning or crash)")

	# --- Gentle landing: hold reel, keep the nose up.
	print("-- launch: gentle landing (hold reel)")
	_reset_watch()
	f = _new_launch_flyer(Vector3.ZERO)
	f.launch_kite()
	await _run(5.0, func(_t: float) -> void:
		_aim(f, Vector3.UP)
		_observe(f))
	var max_t := [0.0]
	waited = 0.0
	while f.kite_state == Flyer.KiteState.FLYING and waited < 40.0:
		await _run(1.0, func(_t: float) -> void:
			f.reel = true
			if f.has_kite_in_air():
				_aim(f, Vector3.UP)
				max_t[0] = maxf(max_t[0], f.tension)
			_observe(f))
		waited += 1.0
		if verbose:
			print(_launch_line("t=%2ds" % int(waited), f))
	print(_launch_line("down after %.0f s" % waited, f) + " max tension %.1f N" % max_t[0])
	_check(f.kite_state == Flyer.KiteState.GROUNDED or f.kite_state == Flyer.KiteState.HELD,
		"land: reeling brings the kite down (%s after %.0f s)" % [STATE_NAMES[f.kite_state], waited])
	_check(_crashes == 0 and not _watch.has("nosedive"), "land: no crash, no nosedive")
	_check(max_t[0] <= LAUNCH.reel_max_tension + 0.01, "land: the line stays light (max %.1f N)" % max_t[0])
	await _run(15.0, func(_t: float) -> void:
		f.reel = true
		_observe(f))
	_check(f.kite_state == Flyer.KiteState.HELD or f.kite_in_reach(),
		"land: the kite ends up at the flyer (%s, %.1f m)" % [STATE_NAMES[f.kite_state],
			Flyer._flat_distance(f.kite_position(), f.global_position)])
	_check(float(_watch["jump"]) < max_jump and _watch["finite"],
		"land: no jumps (largest step %.2f m/frame)" % float(_watch["jump"]))
	f.queue_free()

	# --- Reeling too fast: nosedive, visible crash.
	print("-- launch: crank too fast (reel + pull)")
	_reset_watch()
	f = _new_launch_flyer(Vector3.ZERO)
	f.launch_kite()
	await _run(5.0, func(_t: float) -> void:
		_aim(f, Vector3.UP)
		_observe(f))
	var dive_at := [-1.0]
	waited = 0.0
	while _crashes == 0 and waited < 20.0:
		await _run(0.5, func(t: float) -> void:
			f.reel = true
			f.pull = true
			if _watch.has("nosedive") and dive_at[0] < 0.0:
				dive_at[0] = waited + t
			_observe(f))
		waited += 0.5
	f.reel = false
	f.pull = false
	print(_launch_line("after %.1f s" % waited, f) + " nosedive at %.2f s" % dive_at[0])
	_check(_watch.has("nosedive") and dive_at[0] < 1.0, "nosedive: cranking too fast tips the kite over (%.2f s)" % dive_at[0])
	_check(_crashes == 1 and _watch.has("nosedive_crash"), "nosedive: it crashes, reported as a nosedive crash")
	_check(f.get_children().any(func(c: Node) -> bool: return c is DustPuff), "nosedive: the crash throws up dust")
	f.queue_free()

	# --- Pack-up after the match: lands and winds onto the spool by itself.
	print("-- launch: pack up")
	_reset_watch()
	f = _new_launch_flyer(Vector3.ZERO)
	f.launch_kite()
	await _run(5.0, func(_t: float) -> void:
		_aim(f, Vector3.UP)
		_observe(f))
	f.start_pack_up()
	f.controls_enabled = false
	waited = 0.0
	while f.kite_state != Flyer.KiteState.PACKED and waited < 60.0:
		await _run(1.0, func(_t: float) -> void: _observe(f))
		waited += 1.0
	print("  packed after %.0f s, states %s" % [waited, _watch["states"]])
	_check(f.kite_state == Flyer.KiteState.PACKED and f.kite == null and f.line == null,
		"pack: the kite lands and the line winds onto the spool (%.0f s)" % waited)
	_check(_crashes == 0 and float(_watch["jump"]) < max_jump,
		"pack: no crash, no jumps (largest step %.2f m/frame)" % float(_watch["jump"]))
	f.queue_free()


## Tuning aid: print a hand launch (or --helper) every 0.1 s.
func test_launch_trace() -> void:
	await _new_world(WIND_ROOFTOP if Game.flags.has("rooftop") else WIND_FIELD)
	_reset_watch()
	var f := _new_launch_flyer(Vector3(0, 0, 0))
	f.ground_kite()
	await _run(1.0, func(_t: float) -> void: f.pull = true)
	var steps := int(float(Game.flags.get("seconds", "6")) * 10.0)
	var clock := [0.0]
	for i in steps:
		await _run(0.1, func(dt: float) -> void:
			clock[0] += 1.0 / 60.0
			_player_climb(f, clock[0])
			_observe(f))
		var k := f.kite
		var rel := f.kite_position() - f.hand_position()
		print("  t=%.1f %s rel=(%5.1f %5.1f %5.1f) line=%5.2f T=%5.2f v=(%5.1f %5.1f %5.1f) lift=%.2f ctrl=%.2f aoa=%5.1f nose=(%5.2f %5.2f %5.2f)" % [
			(i + 1) * 0.1, STATE_NAMES[f.kite_state], rel.x, rel.y, rel.z, f.line_length, f.tension,
			k.linear_velocity.x, k.linear_velocity.y, k.linear_velocity.z, k.lift_scale, k.bridle_control,
			rad_to_deg(k.angle_of_attack), k.nose_direction().x, k.nose_direction().y, k.nose_direction().z])


## What a player does after letting the kite go: nose up, let line out, and once
## enough is out, climb with short pulls until it is well up.
func _player_climb(f: Flyer, t: float) -> void:
	f.pull = false
	if not f.has_kite_in_air():
		return
	_aim(f, Vector3.UP)
	# Pull in the power zone (low in the window), release higher up so line runs out.
	if f.line_length >= f.launch_settings.min_climb_line and _elevation_deg(f) < 50.0:
		f.pull = fmod(t, 1.0) < 0.4


# ---------------------------------------------------------------- menus

## Menus and progression: the level curve and XP rules, the kite list and its locks, the
## pause menu freezing a fight mid-way, and the result screen recording XP at the end
## (tests never save the profile).
func test_menus() -> void:
	var p := Profile.PROGRESSION
	var curve_ok := p.level_for_xp(0) == 1 and p.xp_for_level(2) == p.first_level_xp
	for xp in [0, 1, 199, 200, 499, 500, 5000, 100000]:
		var lv := p.level_for_xp(xp)
		curve_ok = curve_ok and xp >= p.xp_for_level(lv) and (lv >= p.max_level or xp < p.xp_for_level(lv + 1))
	_check(curve_ok, "menus: the level curve is consistent (level 2 at %d XP)" % p.xp_for_level(2))
	var r := Profile.xp_for_match(Match.Result.PLAYER_WIN, 3, 100.0)
	var want := p.xp_win + 3 * p.xp_per_cut + roundi(100.0 * p.xp_per_survival_second)
	_check(int(r["total"]) == want, "menus: a win with 3 cuts and 100 s up is worth %d XP (got %d)" % [want, int(r["total"])])
	var kites := Profile.KITES
	var ids := {}
	var with_physics := 0
	for k in kites.kites:
		ids[k.id] = true
		if k.kite_settings:
			with_physics += 1
	_check(kites.kites.size() >= 5 and kites.starter().xp_required == 0,
		"menus: %d kites, and the starter needs no XP" % kites.kites.size())
	_check(ids.size() == kites.kites.size() and with_physics == kites.kites.size(),
		"menus: kite ids are unique and every kite has physics")
	_check(kites.find("no_such_kite") == kites.starter(), "menus: an unknown kite id falls back to the starter")
	var keep_xp := Profile.xp
	var keep_kite := Profile.kite_id
	Profile.xp = 0
	var top := kites.regular()[-1]
	_check(not Profile.select_kite(top) and Profile.selected_kite() == kites.starter(),
		"menus: a locked kite can't be chosen (%s needs %d XP)" % [top.display_name, top.xp_required])
	Profile.xp = top.xp_required
	_check(Profile.select_kite(top) and Profile.selected_kite() == top, "menus: with enough XP it can")
	Profile.xp = keep_xp
	Profile.kite_id = keep_kite

	# The licences page (Settings): the engine's notice, its parts, the assets and the music.
	var notices := LicencesPanel.notices()
	var wanted := ["Copyright (c) 2014-present Godot Engine contributors", "FreeType", "Jolt",
		"Kevin MacLeod", "ambientCG", "Poly Haven", "Nakama", "SIL OFL 1.1", "Apache"]
	var absent := wanted.filter(func(w: String) -> bool: return not notices.contains(w))
	_check(absent.is_empty(), "menus: the licences page has the engine's notice, its parts and the assets (%d chars)%s" % [
		notices.length(), "" if absent.is_empty() else " missing %s" % [absent]])

	# A real match: pause it mid-fight, resume, then let it finish.
	Game.selected_location = "field"
	Game.autopilot = true
	Game.flags["match-seconds"] = "20"
	var m := (load("res://src/match/match.tscn") as PackedScene).instantiate() as Match
	add_child(m)
	Game.flags.erase("match-seconds")
	var frames := 0
	while m.phase != Match.Phase.PLAYING and frames < 60 * 90:
		await get_tree().physics_frame
		frames += 1
	for i in 120:
		await get_tree().physics_frame
	var pm := m.get_node("PauseMenu") as PauseMenu
	var esc := InputEventAction.new()
	esc.action = "menu"
	esc.pressed = true
	Input.parse_input_event(esc)
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := m.time_left
	var kite0 := m.player.kite.global_position if m.player.kite else Vector3.ZERO
	_check(get_tree().paused and pm.is_open(), "menus: Esc mid-fight opens the pause menu and pauses the game")
	for i in 60:
		await get_tree().process_frame
	var kite1 := m.player.kite.global_position if m.player.kite else Vector3.ZERO
	_check(is_equal_approx(m.time_left, t0) and kite0.distance_to(kite1) < 0.001,
		"menus: while paused the clock and the kite stand still")
	Input.parse_input_event(esc)
	await get_tree().process_frame
	await get_tree().process_frame
	var t1 := m.time_left
	for i in 60:
		await get_tree().physics_frame
	_check(not get_tree().paused and not pm.is_open() and t1 - m.time_left > 0.9,
		"menus: Esc again resumes (clock ran %.2f s in 60 frames)" % (t1 - m.time_left))
	frames = 0
	while m.phase != Match.Phase.FINISHED and frames < 60 * 60:
		await get_tree().physics_frame
		frames += 1
	var rs := m.get_node("ResultScreen") as ResultScreen
	var expect := Profile.xp_for_match(m.result, m.player_cuts, m.player_air_time)
	_check(not rs.report.is_empty() and int(rs.report["total"]) == int(expect["total"]),
		"menus: the result records %s XP (%s, %d cuts, %.0f s up)" % [
			rs.report.get("total", "no"), Match.Result.keys()[m.result], m.player_cuts, m.player_air_time])
	_check(not bool(rs.report.get("saved", true)) and Profile.xp == keep_xp, "menus: tests never save the profile")
	_check(not pm.can_pause(), "menus: the pause menu stays shut after the result")
	for i in roundi((rs.show_delay + 0.6) * 60.0):
		await get_tree().physics_frame
	_check((rs.get_node("%Root") as Control).visible, "menus: the result screen appears after the result banner")
	m.queue_free()
	Game.autopilot = false
	await get_tree().physics_frame


# ---------------------------------------------------------------- walk and gear check

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _new_match(location: String, prep: Game.Prep) -> Match:
	Game.selected_location = location
	Game.next_prep = prep
	var m := (load("res://src/match/match.tscn") as PackedScene).instantiate() as Match
	add_child(m)
	await get_tree().physics_frame
	return m


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_prep() -> void:
	Game.autopilot = false
	var keep_skip := Profile.skip_walk
	Profile.skip_walk = false
	for id in ["rooftop", "field"]:
		var m: Match = await _new_match(id, Game.Prep.FULL)
		var spot := m.location.player_spot.global_position
		_check(m.phase == Match.Phase.PREP and m.prep == Match.Prep.WALK,
			"prep (%s): from the menu the match opens with the walk to the spot" % id)
		_check(m.player.kite_state == Flyer.KiteState.CARRIED and not m.player.has_line()
			and not m.player.controls_enabled and not m.cuts.enabled,
			"prep (%s): kite carried, no line tied yet, controls and cutting off" % id)
		var start := m.player.global_position
		var path := 0.0
		var prev := start
		var far_kite := 0.0
		var frames := 0
		while m.prep == Match.Prep.WALK and frames < 60 * 60:
			await get_tree().physics_frame
			frames += 1
			path += _flat(prev, m.player.global_position)
			prev = m.player.global_position
			if m.player.kite_state == Flyer.KiteState.CARRIED:
				far_kite = maxf(far_kite, m.player.kite.global_position.distance_to(m.player.global_position + Vector3.UP * 0.9))
		var down := Wind.current.mean_direction()
		_check(m.prep == Match.Prep.GEAR and _flat(m.player.global_position, spot) < 0.05
			and absf(m.player.global_position.y - spot.y) < 0.05,
			"prep (%s): walks %.1f m to the spot in %.1f s" % [id, path, frames / 60.0])
		_check(far_kite < 0.9, "prep (%s): the kite stays at the side all the way (%.2f m from the hip)" % [id, far_kite])
		_check((-m.player.global_basis.z).dot(down) > 0.99, "prep (%s): at the spot they face downwind" % id)
		await _frames(30)
		_check(m.player.kite_state == Flyer.KiteState.GROUNDED and not m.player.has_line()
			and _flat(m.player.kite_position(), spot + down * m.player.launch_settings.ground_distance) < 0.15,
			"prep (%s): the kite is laid on the ground in front for the gear check" % id)
		# The gear check: each press of pull fits the next part; no launch until all five are on.
		for i in 4:
			Game.press_action("pull")
			await _frames(10)
		_check(m.phase == Match.Phase.PREP, "prep (%s): with 4 of 5 parts on the match can't start" % id)
		Game.press_action("pull")
		await _frames(10)
		_check(m.phase == Match.Phase.PREP, "prep (%s): all five parts on, it waits for START" % id)
		Game.press_action("pull")
		await _frames(10)
		_check(m.phase == Match.Phase.LAUNCH and m.player.kite_state == Flyer.KiteState.GROUNDED
			and m.player.has_line() and m.player.controls_enabled and m.rival.has_line(),
			"prep (%s): START launches: kites down with lines tied, controls on" % id)
		_check(m.time_left == m.settings.duration, "prep (%s): the clock didn't run before the launch" % id)
		m.queue_free()
		await get_tree().physics_frame
	# Pull during the walk skips it.
	var s: Match = await _new_match("field", Game.Prep.FULL)
	await _frames(40)
	Game.press_action("pull")
	await _frames(5)
	_check(s.prep == Match.Prep.GEAR and _flat(s.player.global_position, s.location.player_spot.global_position) < 0.05,
		"prep: pull during the walk skips straight to the spot and the gear check")
	s.queue_free()
	await get_tree().physics_frame
	# A restart (or Play Again) goes straight to the launch.
	var r: Match = await _new_match("rooftop", Game.Prep.NONE)
	_check(r.phase == Match.Phase.LAUNCH and r.player.kite_state == Flyer.KiteState.GROUNDED,
		"prep: a restart skips the walk and the gear check")
	r.queue_free()
	await get_tree().physics_frame
	await _assembly_checks()
	# "Skip the walk" in Settings leaves just the gear check.
	Profile.skip_walk = true
	var g: Match = await _new_match("field", Game.Prep.FULL)
	_check(g.phase == Match.Phase.PREP and g.prep == Match.Prep.GEAR and g.walk == null,
		"prep: with Skip the walk on, the match opens at the gear check")
	g.queue_free()
	Profile.skip_walk = keep_skip
	await get_tree().physics_frame



## The kite goes together in order (spine, bow, bridle, flying line, tail); the launch is
## refused, with the reason in plain words, while the bridle is missing or the order is wrong.
func _assembly_checks() -> void:
	var a := KiteAssembly.new()
	_check(a.is_complete() and a.launch_block() == "", "assembly: a new kite comes complete (restarts and the AI skip the check)")
	a.clear()
	var early := a.fit("bridle")
	_check(early.begins_with("Wrong order") and not a.has("bridle") and a.launch_block() == KiteAssembly.NO_BRIDLE,
		"assembly: the bridle before the spine is refused ('%s'); with no bridle the launch says '%s'" % [early, a.launch_block()])
	var order_ok := a.fit("spine") == "" and a.fit("bow") == ""
	var line_early := a.fit("line")
	_check(order_ok and line_early.contains("tie the bridle first") and not a.has("line"),
		"assembly: spine and bow go on; the flying line before the bridle is refused ('%s')" % line_early)
	a.fit("bridle")
	a.fit("line")
	var no_tail := a.launch_block()
	a.fit("tail")
	var off := a.remove("bridle")
	_check(no_tail.contains("tail isn't on yet") and a.is_complete() and off.begins_with("Take the tail off first")
		and a.has("bridle") and a.remove("tail") == "" and not a.has("tail"),
		"assembly: a missing tail blocks the launch ('%s'); only the last part on comes off ('%s')" % [no_tail, off])
	var wrong := KiteAssembly.new()
	wrong.fitted = ["spine", "bridle", "bow", "line", "tail"]
	var skipped := KiteAssembly.new()
	skipped.fitted = ["spine", "bow", "line", "tail"]
	_check(wrong.launch_block() == KiteAssembly.OUT_OF_ORDER and skipped.launch_block() == KiteAssembly.NO_BRIDLE,
		"assembly: parts on out of order block the launch ('%s'), and so does a missing bridle" % wrong.launch_block())
	# In a match: the gear check takes the player's kite apart; the match refuses to launch it.
	var m: Match = await _new_match("rooftop", Game.Prep.GEAR)
	await _frames(20)
	var gc := m.get_node("GearCheck") as GearCheck
	var said := []
	m.launch_blocked.connect(func(msg: String) -> void: said.append(msg))
	m.begin_launch()
	await _frames(2)
	var note := gc._players[0]["note"] as Label
	_check(m.phase == Match.Phase.PREP and said == [KiteAssembly.NO_BRIDLE] and note.text == KiteAssembly.NO_BRIDLE
		and m.player.assembly.fitted.is_empty() and m.rival.assembly.is_complete(),
		"assembly (match): the player's kite comes apart at the gear check; launching it bare is refused and said: '%s'" % note.text)
	gc._toggle(0, "spine")
	gc._toggle(0, "bridle")
	await _frames(2)
	_check(m.player.assembly.fitted == ["spine"] and not bool(gc._players[0]["checks"]["bridle"])
		and note.text.begins_with("Wrong order: fit the bow first") and String(note.theme_type_variation) == "WorseLabel",
		"assembly (gear check): a click on the bridle before the bow is refused, in the warning colour: '%s'" % note.text)
	for i in 4:
		Game.press_action("pull")
		await _frames(6)
	var icons_on := true
	for id: String in GearCheck.ITEMS:
		icons_on = icons_on and (gc._players[0]["icons"][id] as PartIcon).done
	var kp := gc._players[0]["preview"] as KitePreview
	_check(m.player.assembly.is_complete() and icons_on and kp.parts == KiteModel.ALL_PARTS
		and note.text == "Every part on, in order. Ready to launch.",
		"assembly (gear check): pull fits the rest in order; every icon ticked, the picture shows the whole kite")
	# A bridle gone missing at the last moment still stops the launch.
	m.player.assembly.fitted = ["spine", "bow", "line", "tail"]
	m.begin_launch()
	await _frames(2)
	_check(m.phase == Match.Phase.PREP and said.size() == 2 and said[1] == KiteAssembly.NO_BRIDLE,
		"assembly (match): with the bridle missing the launch is blocked")
	m.player.assembly.fitted = ["spine", "bow", "bridle", "line", "tail"]
	m.begin_launch()
	await _frames(2)
	_check(m.phase == Match.Phase.LAUNCH and m.player.has_line(), "assembly (match): put together right, it launches")
	m.queue_free()
	await get_tree().physics_frame


# ---------------------------------------------------------------- local two-player

func _new_local_match(location: String, prep: Game.Prep) -> LocalMatch:
	Game.selected_location = location
	Game.next_prep = prep
	var m := (load("res://src/match/local_match.tscn") as PackedScene).instantiate() as LocalMatch
	add_child(m)
	await get_tree().physics_frame
	return m


## Hold an action at this strength, or let go of it (0).
func _hold(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, minf(strength, 1.0))
	else:
		Input.action_release(action)


func _release_all() -> void:
	for prefix in ["p1_", "p2_"]:
		for a in ["pull", "reel", "steer_left", "steer_right", "helper_launch", "ratchet"]:
			Input.action_release(prefix + a)


## A key, gamepad button or other event, pressed or let go, through the real input pipeline.
func _send(e: InputEvent, pressed: bool) -> void:
	var ev := e.duplicate() as InputEvent
	if ev is InputEventKey:
		(ev as InputEventKey).pressed = pressed
	elif ev is InputEventJoypadButton:
		(ev as InputEventJoypadButton).pressed = pressed
	elif ev is InputEventMouseButton:
		(ev as InputEventMouseButton).pressed = pressed
	Input.parse_input_event(ev)


func _key_event(code: Key, location := KEY_LOCATION_UNSPECIFIED) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.location = location
	return e


func _pad_event(device: int, button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = button
	return e


func _mouse_event(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = Vector2(800, 450)
	return e


## Which of these actions an event (sent on its own) turns on.
func _actions_hit(e: InputEvent, actions: Array) -> Array:
	_send(e, true)
	await _frames(2)
	var on: Array = []
	for a: String in actions:
		if Input.is_action_pressed(a):
			on.append(a)
	_send(e, false)
	await _frames(2)
	return on


## One player flying with their own keys, like a person would: lift and release a kite at
## their feet, tug a helper's kite, keep a young kite's nose up while it takes line, then
## let line out the way flyers do (reel released, swing the kite down through the power
## zone, let it rise again) until there is `want_line` out. `state` keeps their own timers.
func _human_keys(f: Flyer, prefix: String, t: float, state: Dictionary, want_line := 26.0) -> void:
	var pull := false
	var reel := false
	var steer := 0.0
	# Like a person (and the AI), take a moment after the kite changes state: let go first,
	# so the next press is a fresh one.
	if int(state.get("kite_state", -1)) != f.kite_state:
		state["kite_state"] = f.kite_state
		state["changed_at"] = t
	var settled := t - float(state.get("changed_at", -10.0)) >= 0.3
	match f.kite_state:
		Flyer.KiteState.GROUNDED when not settled:
			pass
		Flyer.KiteState.GROUNDED:
			if f.kite_in_reach():
				pull = true  # pick it up
			elif f.line_length >= f.launch_settings.min_climb_line:
				pull = int(t * 60.0) % 2 == 0  # tap: stand it up and tug
			else:
				reel = true  # too little line to tug it up: haul it in
		Flyer.KiteState.HELD:
			pull = f.lift_amount() < 0.98
		Flyer.KiteState.HELPER:
			if f.helper_ready():
				pull = true
				state["tug_at"] = t
		Flyer.KiteState.FLYING:
			var aim := Vector3.UP
			var h := f.kite_position().y - f.hand_position().y
			var line := f.line_length
			# Too low: climb (nose up, pulsing pull) until safe again, like the AI's RECOVER.
			if h < minf(AI_SETTINGS.recover_height, line * 0.4):
				state["recover"] = true
			elif h >= minf(AI_SETTINGS.recover_exit, line * 0.6):
				state["recover"] = false
			var young := f.is_launching() and line < f.launch_settings.min_climb_line
			if t - float(state.get("tug_at", -10.0)) < 1.5:
				pull = true
			elif bool(state.get("recover", false)) and not young:
				pull = fmod(t, AI_SETTINGS.climb_period) < AI_SETTINGS.climb_pull_time
			elif not young and line < want_line:
				var bottom := maxf(minf(AI_SETTINGS.recover_exit + 2.0, line * 0.55), AI_SETTINGS.swing_floor)
				var down_swing: bool = state.get("down", true)
				if down_swing and h < bottom:
					down_swing = false
				elif not down_swing and h > maxf(minf(AI_SETTINGS.recover_exit + 12.0, line * 0.8), bottom + 2.0):
					down_swing = true
					state["side"] = -float(state.get("side", 1.0))
				state["down"] = down_swing
				if down_swing:
					var dw := Wind.current.mean_direction()
					var side := dw.cross(Vector3.UP).normalized() * float(state.get("side", 1.0))
					aim = (dw * 0.6 + side * 0.6 + Vector3.DOWN * 0.5).normalized()
			var face := f.kite.face_direction()
			var d := aim - face * aim.dot(face)
			if d.length_squared() > 1e-6:
				steer = clampf(-f.kite.nose_direction().signed_angle_to(d.normalized(), face) * AI_SETTINGS.steer_gain, -1.0, 1.0)
	# Chasing a cut kite: ride the bike there, then hold pull through the recovery.
	var game := f.get_parent() as Match
	var chase := game.chase_of(f) if game else null
	if chase:
		pull = chase.stage == KiteChase.Stage.RECOVER
		_hold(prefix + "bike", 1.0 if chase.can_ride() else 0.0)
	else:
		_hold(prefix + "bike", 0.0)
	_hold(prefix + "pull", 1.0 if pull else 0.0)
	_hold(prefix + "reel", 1.0 if reel else 0.0)
	_hold(prefix + "steer_left", maxf(-steer, 0.0))
	_hold(prefix + "steer_right", maxf(steer, 0.0))


## Local two-player: the gear check and the controls route to their own player only, keys
## and gamepads by device, each helper handles only their own kite, both players can pause,
## and a whole match runs for both people: launch, fight, a cut and a new kite, the result
## and the pack-up.
func test_local() -> void:
	Game.autopilot = false
	var gc_players := func(m: Match) -> Array:
		return (m.get_node("GearCheck") as GearCheck)._players
	var ticked := func(entry: Dictionary) -> int:
		var n := 0
		for id: String in GearCheck.ITEMS:
			if bool(entry["checks"][id]):
				n += 1
		return n
	# Keys and gamepads by device, before any match exists (so the presses touch nothing).
	var all_actions := ["p1_pull", "p2_pull", "p1_steer_left", "p2_steer_left", "p1_steer_right",
		"p2_steer_right", "p1_reel", "p2_reel", "p1_helper_launch", "p2_helper_launch", "p1_ratchet",
		"p2_ratchet", "menu"]
	var routes := [
		[_key_event(KEY_SPACE), ["p1_pull"], "Space"],
		[_key_event(KEY_ENTER), ["p2_pull"], "Enter"],
		[_key_event(KEY_KP_ENTER), ["p2_pull"], "keypad Enter"],
		[_key_event(KEY_A), ["p1_steer_left"], "A"],
		[_key_event(KEY_LEFT), ["p2_steer_left"], "Left"],
		[_key_event(KEY_KP_4), ["p2_steer_left"], "keypad 4"],
		[_key_event(KEY_KP_6), ["p2_steer_right"], "keypad 6"],
		[_key_event(KEY_S), ["p1_reel"], "S"],
		[_key_event(KEY_DOWN), ["p2_reel"], "Down"],
		[_key_event(KEY_KP_2), ["p2_reel"], "keypad 2"],
		[_key_event(KEY_SHIFT, KEY_LOCATION_RIGHT), ["p2_helper_launch"], "right Shift"],
		[_key_event(KEY_SHIFT, KEY_LOCATION_LEFT), [], "left Shift"],
		[_key_event(KEY_E), ["p1_ratchet"], "E"],
		[_key_event(KEY_CTRL, KEY_LOCATION_RIGHT), ["p2_ratchet"], "right Ctrl"],
		[_key_event(KEY_ALT, KEY_LOCATION_RIGHT), ["p2_ratchet"], "right Alt"],
		[_key_event(KEY_ALT, KEY_LOCATION_LEFT), [], "left Alt"],
		[_key_event(KEY_KP_0), ["p2_ratchet"], "keypad 0"],
		[_mouse_event(MOUSE_BUTTON_LEFT), [], "left mouse button"],
		[_pad_event(0, JOY_BUTTON_A), ["p1_pull"], "gamepad 1 A"],
		[_pad_event(1, JOY_BUTTON_A), ["p2_pull"], "gamepad 2 A"],
		[_pad_event(1, JOY_BUTTON_DPAD_LEFT), ["p2_steer_left"], "gamepad 2 d-pad left"],
		[_pad_event(0, JOY_BUTTON_START), ["menu"], "gamepad 1 Start"],
		[_pad_event(1, JOY_BUTTON_START), ["menu"], "gamepad 2 Start"],
	]
	var routing_ok := true
	for r: Array in routes:
		var hit: Array = await _actions_hit(r[0], all_actions)
		if hit != r[1]:
			routing_ok = false
			print("  %s turned on %s (expected %s)" % [r[2], hit, r[1]])
	_check(routing_ok, "local: keys and gamepads reach only their own player's actions")
	for id in ["rooftop", "field"]:
		print("-- local (%s): two players on one PC" % id)
		var m := await _new_local_match(id, Game.Prep.GEAR)
		var p1 := m.player
		var p2 := m.rival
		var in1 := p1.get_node_or_null("PlayerInput") as PlayerInput
		var in2 := p2.get_node_or_null("PlayerInput") as PlayerInput
		_check(m.is_two_player() and in1 != null and in2 != null and in1.prefix == "p1_" and in2.prefix == "p2_"
			and p1.get_node_or_null("AIPilot") == null and p2.get_node_or_null("AIPilot") == null,
			"local (%s): each flyer reads its own player's keys, no AI" % id)
		var k2 := m.rival_kite
		_check(p2.line_settings == p1.line_settings and k2 != null
			and p2.kite_second and p2.kite_body_color == k2.variant(true).body_color and p2.kite_tail_color == k2.variant(true).tail_color,
			"local (%s): one line tuning file for both; player 2 in the same kite flies its next colourway" % id)
		_check(m.phase == Match.Phase.PREP and m.prep == Match.Prep.GEAR and m.walk == null
			and gc_players.call(m).size() == 2,
			"local (%s): no walk; a gear check panel for each player" % id)
		# Each player's pull ticks their own list only.
		for i in 3:
			Game.press_action("p1_pull")
			await _frames(8)
		var gp: Array = gc_players.call(m)
		_check(ticked.call(gp[0]) == 3 and ticked.call(gp[1]) == 0,
			"local (%s): player 1's pull ticks only player 1's gear (%d / %d)" % [id, ticked.call(gp[0]), ticked.call(gp[1])])
		for i in 6:
			Game.press_action("p2_pull")
			await _frames(8)
		_check(ticked.call(gp[1]) == 5 and bool(gp[1]["ready"]) and ticked.call(gp[0]) == 3 and m.phase == Match.Phase.PREP,
			"local (%s): player 2 ticks theirs and is ready; the match waits for player 1" % id)
		for i in 3:
			Game.press_action("p1_pull")
			await _frames(8)
		await _frames(60)
		_check(m.phase == Match.Phase.LAUNCH and p1.has_line() and p2.has_line()
			and p1.kite_state == Flyer.KiteState.GROUNDED and p2.kite_state == Flyer.KiteState.GROUNDED,
			"local (%s): both ready: the launch starts, both kites down with lines tied" % id)
		# Simultaneous inputs go to their owner only.
		_hold("p1_steer_right", 1.0)
		_hold("p2_steer_left", 1.0)
		_hold("p2_reel", 1.0)
		await _frames(2)
		_check(p1.steer > 0.9 and p2.steer < -0.9 and p2.reel and not p1.reel and not p1.pull and not p2.pull,
			"local (%s): held together, each player's keys move only their own flyer" % id)
		_release_all()
		await _frames(2)
		# Player 2 calls their helper: it carries player 2's kite and leaves player 1's alone.
		var p1_kite_at := p1.kite_position()
		Game.press_action("p2_helper_launch")
		var waited := 0
		while not p2.helper_ready() and waited < 60 * 15:
			await get_tree().physics_frame
			waited += 1
		_check(p2.helper_ready() and p2.helper.visible and not p1.helper.visible
			and p1.kite_state == Flyer.KiteState.GROUNDED and p1.kite_position().distance_to(p1_kite_at) < 0.01,
			"local (%s): player 2's helper takes out only player 2's kite (%.1f s); player 1's stays put" % [id, waited / 60.0])
		_check(Flyer._flat_distance(p2.kite_position(), p2.global_position) < Flyer._flat_distance(p2.kite_position(), p1.global_position),
			"local (%s): the helper holds it on player 2's side" % id)
		if id == "field":
			# Both helpers out at once: each holds their own kite.
			Game.press_action("p1_helper_launch")
			waited = 0
			while not p1.helper_ready() and waited < 60 * 15:
				await get_tree().physics_frame
				waited += 1
			var near1 := Flyer._flat_distance(p1.kite_position(), p1.global_position)
			var near2 := Flyer._flat_distance(p2.kite_position(), p2.global_position)
			var reach := p1.launch_settings.helper_distance + 1.0
			_check(p1.helper_ready() and p2.helper_ready() and near1 < reach and near2 < reach
				and near1 < Flyer._flat_distance(p1.kite_position(), p2.global_position)
				and near2 < Flyer._flat_distance(p2.kite_position(), p1.global_position),
				"local (%s): both helpers out, each with their own kite (%.1f m, %.1f m)" % [id, near1, near2])
			# On the field both players launch from their helpers (the rooftop has a hand launch).
		# Both players can pause: Esc, or Start on either gamepad.
		var pause := m.get_node("PauseMenu") as PauseMenu
		var pause_ok := true
		for e: InputEvent in [_key_event(KEY_ESCAPE), _pad_event(0, JOY_BUTTON_START), _pad_event(1, JOY_BUTTON_START)]:
			_send(e, true)
			await _frames(2)
			_send(e, false)
			var opened := pause.is_open() and get_tree().paused
			_send(e, true)
			await _frames(2)
			_send(e, false)
			await _frames(1)
			pause_ok = pause_ok and opened and not pause.is_open() and not get_tree().paused
		_check(pause_ok, "local (%s): Esc and Start on either gamepad pause and resume the match" % id)
		# One player pauses while the other is still pumping pull: that pull doesn't resume.
		pause.open()
		await _frames(2)
		_send(_key_event(KEY_SPACE), true)
		await _frames(2)
		_send(_key_event(KEY_SPACE), false)
		await _frames(2)
		var still := pause.is_open() and get_tree().paused
		pause.resume()
		await _frames(2)
		_check(still, "local (%s): a pull pressed as the pause menu opens doesn't take Resume" % id)
		# Both players launch with their own keys.
		var states: Array[Dictionary] = [{}, {}]
		var t := 0.0
		var dt := 1.0 / 60.0
		var launch_limit := m.settings.launch_time_limit + 5.0
		var verbose := Game.flags.has("verbose")
		m.phase_time = 0.0  # the checks above used up launch time: give the launch its full window
		while m.phase == Match.Phase.LAUNCH and t < launch_limit:
			_human_keys(p1, "p1_", t, states[0])
			_human_keys(p2, "p2_", t, states[1])
			await get_tree().physics_frame
			t += dt
			if verbose and int(t / dt) % 60 == 0:
				for f: Flyer in [p1, p2]:
					print("  t=%4.1f %s %s line=%5.1f h=%5.1f T=%5.1f pull=%s steer=%5.2f launching=%s warn=%s" % [t, f.name,
						Flyer.KiteState.keys()[f.kite_state], f.line_length,
						f.kite_position().y - f.hand_position().y, f.tension, f.pull, f.steer, f.is_launching(),
						Flyer.Warning.keys()[f.warning]])
		var both_up := p1.is_kite_up(m.settings.launch_ready_line, m.settings.launch_ready_height) \
			and p2.is_kite_up(m.settings.launch_ready_line, m.settings.launch_ready_height)
		_check(m.phase == Match.Phase.COUNTDOWN and both_up and t < m.settings.launch_time_limit,
			"local (%s): both players launch with their own keys (both up after %.1f s)" % [id, t])
		if id == "rooftop":
			_release_all()
			m.queue_free()
			await get_tree().physics_frame
			continue
		# The fight: a cut scores for player 1; player 2 chases the kite (on the bike), recovers
		# it and launches it again.
		while m.phase != Match.Phase.PLAYING and t < launch_limit + 10.0:
			_human_keys(p1, "p1_", t, states[0])
			_human_keys(p2, "p2_", t, states[1])
			await get_tree().physics_frame
			t += dt
		_check(m.phase == Match.Phase.PLAYING and m.cuts.enabled, "local (%s): the fight starts after the countdown" % id)
		var relaunched: Array[int] = [0]
		m.kite_relaunched.connect(func(f: Flyer) -> void:
			if f == p2:
				relaunched[0] += 1)
		m.cuts.debug_cut(p2, p1)
		var t_cut := t
		var chase2 := m.chase_of(p2)
		var chased := chase2 != null
		var rode := [false]
		while t - t_cut < 45.0 and not (relaunched[0] > 0 and p2.is_kite_up(10.0, 4.0)):
			if is_instance_valid(chase2) and chase2.riding:
				rode[0] = true
			_human_keys(p1, "p1_", t, states[0])
			_human_keys(p2, "p2_", t, states[1])
			await get_tree().physics_frame
			t += dt
		_check(m.player_cuts == 1 and m.rival_cuts == 0 and chased and rode[0] and relaunched[0] == 1
			and p2.has_kite_in_air(),
			"local (%s): player 1 cuts player 2 (1-0); player 2 rides after the kite on their own bike key, recovers it with their pull and flies it again (%.1f s)" % [id, t - t_cut])
		# Time up: the result, then both pack up.
		m.time_left = 0.3
		while m.phase != Match.Phase.FINISHED and t - t_cut < 60.0:
			_human_keys(p1, "p1_", t, states[0])
			_human_keys(p2, "p2_", t, states[1])
			await get_tree().physics_frame
			t += dt
		_release_all()
		_check(m.phase == Match.Phase.FINISHED and m.result == Match.Result.PLAYER_WIN
			and not p1.controls_enabled and not p2.controls_enabled,
			"local (%s): at time-up player 1 wins 1-0 and the controls lock" % id)
		_check(m.player_air_time > 1.0 and m.rival_air_time > 1.0,
			"local (%s): time up counted for both players (%.1f s, %.1f s)" % [id, m.player_air_time, m.rival_air_time])
		# The result screen records both players' XP (never saved in tests).
		var rs := m.get_node("ResultScreen") as ResultScreen
		var want: Array[Dictionary] = [
			Profile.player(0).xp_for_match(PlayerRecord.Outcome.WIN, 1, m.player_air_time,
				m.player_early_snaps, Profile.player(0).selected_spool()),
			Profile.player(1).xp_for_match(PlayerRecord.Outcome.LOSS, 0, m.rival_air_time,
				m.rival_early_snaps, Profile.player(1).selected_spool())]
		var got: Array[int] = []
		for r: Dictionary in rs.reports:
			got.append(int(r["total"]) if not bool(r["saved"]) else -1)
		_check(got == [int(want[0]["total"]), int(want[1]["total"])],
			"local (%s): the result records XP for both players, unsaved in tests (%s, expected +%d, +%d)" % [
				id, str(got), int(want[0]["total"]), int(want[1]["total"])])
		var t_end := t
		while not m.all_packed and t - t_end < 60.0:
			await get_tree().physics_frame
			t += dt
		_check(m.all_packed, "local (%s): both players pack their kites away (%.1f s)" % [id, t - t_end])
		var root := rs.get_node("%Root") as Control
		while not root.visible and t - t_end < rs.show_delay + 1.0:
			await get_tree().physics_frame
			t += dt
		var columns := rs.find_child("Players", true, false)
		_check(root.visible and columns != null and columns.get_child_count() == 2,
			"local (%s): the result screen shows a column for each player" % id)
		var to_setup := false
		for c: Dictionary in (rs.get_node("%ChangeKiteButton") as Button).pressed.get_connections():
			to_setup = to_setup or (c["callable"] as Callable).get_method() == &"open_local_setup"
		_check(to_setup, "local (%s): Change Kite on the result screen goes back to the two-player setup" % id)
		m.queue_free()
		await get_tree().physics_frame



# ---------------------------------------------------------------- online

## Online play without a server: the packets, playback of the friend's kite, the server
## clock, cutting only your own line, and whole matches between two OnlineMatches (each in its
## own physics world) over a loopback stand-in for the server with delay and jitter.
func test_online() -> void:
	print("-- online: packets")
	await _new_world(WIND_FIELD)
	var f := _new_flyer(Vector3.ZERO, LINE_PLAYER)
	f.launch_kite()
	await _run(2.0)
	f.pull = true
	f.steer = -0.5
	await get_tree().physics_frame
	var data := NetSnapshot.encode_state(f, 12.5)
	var s := NetSnapshot.decode_state(data)
	var q := f.kite.global_transform.basis.orthonormalized().get_rotation_quaternion()
	var same := (not s.is_empty() and (s["pos"] as Vector3).distance_to(f.kite.global_position) < 1e-3
		and rad_to_deg((s["rot"] as Quaternion).angle_to(q)) < 0.1
		and (s["vel"] as Vector3).distance_to(f.kite.linear_velocity) < 1e-3
		and is_equal_approx(float(s["t"]), 12.5) and int(s["life"]) == f.kite_life
		and int(s["state"]) == Flyer.KiteState.FLYING and bool(s["pull"]) and bool(s["has_line"])
		and absf(float(s["steer"]) + 0.5) < 0.01 and absf(float(s["line_length"]) - f.line_length) < 1e-3)
	_check(data.size() == NetSnapshot.STATE_SIZE and same,
		"online: a STATE packet (%d bytes) carries the kite and flyer exactly" % data.size())
	var l := NetSnapshot.decode_line(NetSnapshot.encode_line(f.line, 12.5, f.kite_life))
	var pts: PackedVector3Array = l.get("points", PackedVector3Array())
	_check(pts.size() == NetSnapshot.LINE_POINTS and pts[0].distance_to(f.line.points[0]) < 1e-3
		and pts[-1].distance_to(f.line.points[-1]) < 1e-3,
		"online: a LINE packet carries %d points from hand to kite" % pts.size())
	_check(NetSnapshot.decode_state(data.slice(0, 40)).is_empty(), "online: a short packet is refused")

	print("-- online: playback of the friend's kite")
	var np := NetPuppet.new()
	np.settings = ONLINE_SETTINGS
	np.clock = func() -> float: return 0.0
	# A kite going round a 10 m circle at 2 rad/s, sent 20 times a second.
	var circle := func(t: float) -> Vector3: return Vector3(10.0 * cos(2.0 * t), 20.0, 10.0 * sin(2.0 * t))
	var circle_v := func(t: float) -> Vector3: return Vector3(-20.0 * sin(2.0 * t), 0.0, 20.0 * cos(2.0 * t))
	for i in 41:
		var t := i * 0.05
		np.push_snapshot(_snapshot(t, circle.call(t), circle_v.call(t)))
	var worst := 0.0
	var rt := 0.1
	while rt < 1.95:
		worst = maxf(worst, (np.sample(rt)["pos"] as Vector3).distance_to(circle.call(rt)))
		rt += 0.013
	_check(worst < 0.05, "online: between snapshots the kite follows its path (worst %.3f m)" % worst)
	var last: Vector3 = circle.call(2.0)
	var ahead := (np.sample(2.1)["pos"] as Vector3).distance_to(last + circle_v.call(2.0) * 0.1)
	var held := (np.sample(3.0)["pos"] as Vector3).distance_to(last + circle_v.call(2.0) * ONLINE_SETTINGS.extrapolate_limit)
	_check(ahead < 1e-3 and held < 1e-3, "online: late snapshots: it carries on for %.2f s, then holds" %
		ONLINE_SETTINGS.extrapolate_limit)
	np.free()

	print("-- online: the server clock from pings")
	var now := Time.get_unix_time_from_system()
	Online._best_trip = INF
	Online._on_pong(now - 0.08, now - 0.04 + 5.0)
	var first := Online.clock_offset
	now = Time.get_unix_time_from_system()
	Online._on_pong(now - 0.4, now - 0.2 + 5.3)  # a slow, skewed sample
	_check(absf(first - 5.0) < 0.01 and absf(Online.clock_offset - 5.0) < 0.01,
		"online: the clock offset comes from the quick pings (%.3f s), slow ones are ignored" % Online.clock_offset)
	Online._best_trip = INF
	Online.clock_offset = 0.0
	Online.round_trip = -1.0

	print("-- online: each PC saws and cuts only its own line")
	await _new_world(WIND_FIELD)
	var mine := _new_flyer(Vector3(0, 0, 40), LINE_PLAYER)
	var theirs := _new_flyer(Vector3(40, 0, 0), LINE_PLAYER)
	mine.launch_kite()
	theirs.launch_kite()
	await get_tree().physics_frame
	for fl: Flyer in [mine, theirs]:
		fl.set_physics_process(false)
		fl.kite.freeze = true
	theirs.puppet = true
	var cm := _new_cut_manager(mine, theirs)
	var cut_victims: Array[Flyer] = []
	cm.line_cut.connect(func(v: Flyer, _a: Flyer, _p: Vector3) -> void: cut_victims.append(v))
	_place_line(mine, Vector3(-20, 20, 0), Vector3(20, 20, 0))
	_place_line(theirs, Vector3(0, 20.02, 20), Vector3(0, 20.02, -20))
	for fl: Flyer in [mine, theirs]:
		fl.tension = 10.0
		fl.line_rate = -3.0
	theirs.line.health = 0.4
	await _run(1.0)
	var mine_h := CutManager.line_health(mine)
	_check(cm.contact_active and mine_h < 1.0 and is_equal_approx(CutManager.line_health(theirs), 0.4),
		"online: crossed lines saw this PC's line (health %.2f) but not the friend's (%.2f, from their PC)" % [
			mine_h, CutManager.line_health(theirs)])
	theirs.line.health = 0.0
	await _run(0.3)
	_check(cut_victims.is_empty() and theirs.has_kite_in_air(), "online: the friend's line isn't cut here, even at no health")
	_check(cm.apply_remote_cut(theirs, mine, Vector3(0, 20.01, 5.0)) and cut_victims == [theirs]
		and not theirs.has_kite_in_air(), "online: their PC's cut splits their line here")

	await _online_progress()
	await _online_fight()
	await _online_winning_cut()
	await _online_friend_leaves()
	await _online_link_drop()


## XP on the online account (Part D), against the stand-in server: the first login takes this
## PC's progress, matches wait in the queue while the server is down and merge when it is
## back, a match sent twice counts once, the server's caps, a match finished during a sync,
## an online match saved here while its RESULT was missing, the kite choice, another account,
## the queue file, and the result screen's note. Player 1 records in memory (no file written).
func _online_progress() -> void:
	print("-- online: XP on the account, the offline queue and the merge")
	var server: RefCounted = LOOPBACK_PROFILES.new()
	var sync := ProgressSync.new()
	sync.call_server = server.caller("acc-a")
	var me := Profile.player(0)
	var win := PlayerRecord.Outcome.WIN
	Profile.record_in_memory = true
	me.reset()
	Profile.account_id = ""
	Profile.carried = false
	Profile.gear_dirty = false
	Profile.queue.clear()
	var stored := func(account: String, key: String) -> Variant:
		return (server.store.get(account, {}) as Dictionary).get(key, -1)

	var r := Profile.record_for(0, win, 2, 1, 80.0)  # 100 + 2 x 30 + 40 = 200
	_check(r["where"] == "pc" and Profile.queue.is_empty() and me.xp == 200,
		"online: before any account, a match is saved on this PC only (%d XP)" % me.xp)
	var ok: bool = await sync.sync("acc-a", true)
	_check(ok and stored.call("acc-a", "xp") == 200 and stored.call("acc-a", "matches") == 1 and me.xp == 200
		and Profile.queue.is_empty() and Profile.carried and Profile.account_id == "acc-a",
		"online: the first login takes this PC's progress to the account (%s XP there, once)" % stored.call("acc-a", "xp"))

	server.down = true
	r = Profile.record_for(0, PlayerRecord.Outcome.LOSS, 0, 2, 30.0)  # 15 + 15
	ok = await sync.sync("acc-a", true)
	_check(not ok and r["where"] == "queued" and Profile.is_queued(r["entry"]) and me.xp == 230
		and stored.call("acc-a", "xp") == 200,
		"online: with the server down the match waits in the queue (%d XP here, 200 there)" % me.xp)
	server.down = false
	ok = await sync.sync("acc-a", true)
	_check(ok and Profile.queue.is_empty() and stored.call("acc-a", "xp") == 230 and me.xp == 230 and me.matches == 2,
		"online: back online, the queue merges into the account (%s XP there)" % stored.call("acc-a", "xp"))

	server.lose_answers = true
	r = Profile.record_for(0, win, 3, 0, 120.0)  # 100 + 90 + 60 = 250: a hat-trick
	var lost_ok: bool = await sync.sync("acc-a", true)
	var queued_after_loss := Profile.is_queued(r["entry"])
	server.lose_answers = false
	ok = await sync.sync("acc-a", true)
	_check(not lost_ok and queued_after_loss and ok and Profile.queue.is_empty() and stored.call("acc-a", "xp") == 480
		and me.xp == 480, "online: a match sent twice (its answer lost) counts once (%s XP)" % stored.call("acc-a", "xp"))
	_check((stored.call("acc-a", "badges") as Array).has("hat_trick") and me.has_badge("hat_trick")
		and me.has_badge("first_win") and me.has_badge("first_cut"),
		"online: badges are earned on the account (first win, first cut, hat-trick)")

	var capped: Dictionary = server.call_rpc("acc-a", "profile_merge", {"entries": [
		{"id": "x1", "outcome": "win", "cuts": 9, "against": 0, "survival": 900.0, "early_snaps": 0, "spool": "plain"},
		{"id": "x2", "outcome": "win", "cuts": 0, "against": 2, "survival": 10.0, "early_snaps": 0, "spool": "plain"}]})
	var res: Array = capped.get("results", [])
	_check(res.size() == 2 and res[0]["status"] == "added" and int(res[0]["xp"]) == 250 and res[1]["status"] == "refused",
		"online: the server caps a match at what one can give (3 cuts, 120 s: 250 XP) and refuses a win without the cuts")
	Profile.take_account(capped["profile"])

	# A match finished while a sync is on its way stays queued, and still counts here.
	var before := me.xp
	sync.call_server = func(rpc_name: String, payload: Dictionary) -> Dictionary:
		await get_tree().physics_frame
		return server.call_rpc("acc-a", rpc_name, payload)
	var done := [false]
	var run := func() -> void:
		await sync.sync("acc-a", true)
		done[0] = true
	run.call()
	r = Profile.record_for(0, PlayerRecord.Outcome.DRAW, 1, 1, 60.0)  # 40 + 30 + 30 = 100
	while not done[0]:
		await get_tree().physics_frame
	var during_ok: bool = Profile.is_queued(r["entry"]) and me.xp == before + 100 and stored.call("acc-a", "xp") == before
	ok = await sync.sync("acc-a", true)
	_check(during_ok and ok and Profile.queue.is_empty() and stored.call("acc-a", "xp") == before + 100,
		"online: a match finished during a sync stays queued and still counts here, then goes up")
	sync.call_server = server.caller("acc-a")

	# An online match whose RESULT went missing: the server recorded it, this PC saved it with
	# the match id, and the account counts it once.
	before = int(stored.call("acc-a", "xp"))
	var on_server: Dictionary = server.record("acc-a", "match-1", {"outcome": "win", "cuts": 1, "against": 0,
		"survival": 50.0, "early_snaps": 0, "spool": "plain"})  # 100 + 30 + 25 = 155
	r = Profile.record_for(0, win, 1, 0, 50.0, 0, "online", "match-1")
	ok = await sync.sync("acc-a", true)
	_check(on_server["report"] != null and r["entry"] == "match-1" and ok and stored.call("acc-a", "xp") == before + 155
		and me.xp == before + 155, "online: an online match saved here while its RESULT was missing counts once")

	# The server's RESULT: it becomes Player 1's progress and the result screen's report.
	before = me.xp
	var rec: Dictionary = server.record("acc-a", "match-2", {"outcome": "loss", "cuts": 0, "against": 3,
		"survival": 40.0, "early_snaps": 0, "spool": "plain"})  # 15 + 20 = 35
	var report: Dictionary = rec["report"]
	var result := {"match_id": "match-2", "outcome": "loss", "xp": report["xp"], "old_xp": report["old_xp"],
		"new_xp": report["new_xp"], "badges": report["badges"], "profile": server.public(rec["progress"])}
	result = JSON.parse_string(JSON.stringify(result))
	var shown := Profile.apply_online_result(result)
	_check(shown["where"] == "account" and int(shown["total"]) == 35 and int(shown["old_xp"]) == before
		and me.xp == before + 35 and me.history[-1]["xp"] == 35,
		"online: the server's RESULT becomes Player 1's progress and the result screen's numbers (+35 XP)")

	# The kite: a new one goes to the account; a locked one is refused there.
	Profile.select_kite(Profile.KITES.find("twin_eyes"))
	ok = await sync.sync("acc-a", true)
	var chose: bool = ok and stored.call("acc-a", "kite") == "twin_eyes" and not Profile.gear_dirty
	me.kite_id = "night_hawk"  # a tampered save: the server checks the unlock
	Profile.gear_dirty = true
	ok = await sync.sync("acc-a", true)
	_check(chose and ok and stored.call("acc-a", "kite") == "twin_eyes" and me.kite_id == "twin_eyes",
		"online: a new kite goes to the account; a locked one is refused there")

	# Another account on this PC: it takes over Player 1, and the first account's waiting match
	# stays queued for it (no second carry).
	server.down = true
	r = Profile.record_for(0, win, 1, 0, 20.0)
	server.down = false
	sync.call_server = server.caller("acc-b")
	ok = await sync.sync("acc-b", true)
	_check(ok and me.xp == 0 and Profile.queued_for("acc-a").size() == 1 and stored.call("acc-b", "matches") == 0,
		"online: another account takes over Player 1; the first account's waiting match stays queued for it")
	sync.call_server = server.caller("acc-a")
	before = int(stored.call("acc-a", "xp"))
	ok = await sync.sync("acc-a", true)
	_check(ok and Profile.queue.is_empty() and stored.call("acc-a", "xp") == before + 140 and me.xp == before + 140,
		"online: back on the first account, its match goes up (+140 XP)")

	# The queue file, and the note on the result screen.
	r = Profile.record_for(0, win, 2, 0, 10.0)
	var path := "user://test_offline_queue.cfg"
	var wrote := Profile.write_queue(path) == OK
	var ids := Profile.queue.map(func(e: Dictionary) -> String: return e["id"])
	Profile.read_queue(path)
	_check(wrote and Profile.queue.map(func(e: Dictionary) -> String: return e["id"]) == ids and ids.size() == 1,
		"online: the queue is kept in a file and read back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var notes := [ResultScreen.save_note({"where": "account"}, {}, "rafi"),
		ResultScreen.save_note({"where": "queued"}, {}, "rafi"), ResultScreen.save_note({"where": "pc"}, {}, ""),
		ResultScreen.save_note({"where": "none", "why": "autopilot"}, {}, ""),
		ResultScreen.save_note({"where": "account"}, {"where": "pc"}, "rafi")]
	print("  notes: " + "  |  ".join(notes))
	_check(notes[0] == "XP SAVED TO YOUR ONLINE ACCOUNT (RAFI)" and notes[1].begins_with("XP SAVED ON THIS PC: IT SYNCS")
		and notes[2] == "XP SAVED ON THIS PC" and notes[3].begins_with("DEMO MATCH") and notes[4].begins_with("PLAYER 1: XP SAVED TO")
		and notes[4].ends_with("PLAYER 2: XP SAVED ON THIS PC"),
		"online: the result screen says where the XP went (the account, the queue, this PC, not saved)")

	Profile.record_in_memory = false
	Profile.account_id = ""
	Profile.carried = false
	Profile.gear_dirty = false
	Profile.queue.clear()
	me.reset()


## A decoded STATE for the playback test (a flying kite).
func _snapshot(t: float, pos: Vector3, vel: Vector3) -> Dictionary:
	return {"t": t, "life": 1, "state": Flyer.KiteState.FLYING, "pull": false, "reel": false,
		"ratchet": false, "helper": false, "packing": false, "controls": true, "launching": false,
		"nosedive": false, "has_line": true, "steer": 0.0, "pos": pos, "rot": Quaternion.IDENTITY,
		"vel": vel, "line_length": 40.0, "line_rate": 0.0, "tension": 5.0, "health": 1.0, "lift": 0.0,
		"shrink": 1.0, "helper_pos": Vector3.ZERO, "helper_yaw": 0.0}


## Two OnlineMatches (host and guest, each in its own world) and a loopback referee.
func _online_pair(location: String) -> Dictionary:
	if _world:
		_world.queue_free()
		_world = null
		await get_tree().physics_frame
	Game.autopilot = true
	Game.selected_location = location
	var referee := LOOPBACK_REFEREE.new()
	add_child(referee)
	var ends: Array = []
	for i in 2:
		var e := LOOPBACK_NET.new()
		e.user_id = "host-id" if i == 0 else "guest-id"
		e.username = "hosty" if i == 0 else "guesty"
		e.clock_error = 0.008 if i == 0 else -0.006  # each PC's server clock is a little off
		e.spool_id = Game.player_spool(0).id  # both PCs fly Player 1's spool here (one Profile)
		add_child(e)
		ends.append(e)
	referee.begin(ends[0], ends[1], location, 4242)
	var matches: Array[OnlineMatch] = []
	for e: Node in ends:
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.size = Vector2i(320, 180)
		add_child(vp)
		var m := (load("res://src/match/online_match.tscn") as PackedScene).instantiate() as OnlineMatch
		m.net = e
		vp.add_child(m)
		matches.append(m)
	return {"referee": referee, "ends": ends, "matches": matches}


func _free_pair(pair: Dictionary) -> void:
	for m: OnlineMatch in pair["matches"]:
		m.get_parent().queue_free()
	for e: Node in pair["ends"]:
		e.queue_free()
	(pair["referee"] as Node).queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _online_fight() -> void:
	print("-- online: a whole match between two PCs (the AI flies each side; 40 ms each way, jitter)")
	var pair: Dictionary = await _online_pair("field")
	var a: OnlineMatch = pair["matches"][0]
	var b: OnlineMatch = pair["matches"][1]
	var referee: Node = pair["referee"]
	await get_tree().physics_frame
	_check(a.player.global_position.distance_to(b.rival.global_position) < 0.01
		and a.rival.global_position.distance_to(b.player.global_position) < 0.01 and a.rival.puppet and b.rival.puppet,
		"online: one shared world: each PC's puppet stands where the other PC's player does")
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	var phase_frames := [{}, {}]
	var clock_gap := 0.0
	var wind_gap := 0.0
	# Each side's own kite over its shared clock, to check the other side's puppet against.
	var history := [[], []]
	var track_err := [0.0, 0.0]
	var tracked := [0, 0]
	var own_cuts := [0, 0]
	var puppet_cuts := [0, 0]
	for i in 2:
		var m: OnlineMatch = [a, b][i]
		var idx := i
		m.cuts.line_cut.connect(func(v: Flyer, _att: Flyer, _p: Vector3) -> void:
			if v == m.player:
				own_cuts[idx] += 1
			else:
				puppet_cuts[idx] += 1)
	var limit := 300.0
	while not (a.phase == Match.Phase.FINISHED and b.phase == Match.Phase.FINISHED) and t < limit:
		await get_tree().physics_frame
		t += dt
		for i in 2:
			var m: OnlineMatch = [a, b][i]
			if not phase_frames[i].has(m.phase):
				phase_frames[i][m.phase] = t
			if m.player.has_kite_in_air():
				history[i].append([m.shared_time(), m.player.kite.global_position, m.player.kite_life])
				if history[i].size() > 600:
					history[i].pop_front()
		if a.phase == Match.Phase.PLAYING and b.phase == Match.Phase.PLAYING:
			clock_gap = maxf(clock_gap, absf(a.time_left - b.time_left))
		wind_gap = maxf(wind_gap, absf(a.wind.time - b.wind.time))
		# The puppet on each side against the other side's kite, at the time it plays back.
		for i in 2:
			var viewer: OnlineMatch = [a, b][i]
			var puppet := viewer.rival
			var hist: Array = history[1 - i]
			if not puppet.has_kite_in_air() or hist.size() < 2:
				continue
			var at := viewer.shared_time() - (puppet.get_node("NetPuppet") as NetPuppet).delay()
			var real := _history_at(hist, at, puppet.kite_life)
			if real.is_finite():
				track_err[i] = maxf(track_err[i], puppet.kite.global_position.distance_to(real))
				tracked[i] += 1
		if int(t / dt) % 1200 == 0:
			print("  t=%5.1f  host %s %d-%d  guest %s %d-%d  server %s" % [t, Match.Phase.keys()[a.phase],
				a.player_cuts, a.rival_cuts, Match.Phase.keys()[b.phase], b.player_cuts, b.rival_cuts, referee.phase])
	var steps := ""
	for ph: Match.Phase in [Match.Phase.LAUNCH, Match.Phase.COUNTDOWN, Match.Phase.PLAYING, Match.Phase.FINISHED]:
		steps += "  %s %.2f/%.2f" % [Match.Phase.keys()[ph], phase_frames[0].get(ph, -1.0), phase_frames[1].get(ph, -1.0)]
	print("  phases (host/guest, s):" + steps)
	print("  finished at %.1f s: host %d-%d, guest %d-%d, server says %s" % [t, a.player_cuts, a.rival_cuts,
		b.player_cuts, b.rival_cuts, referee.result])
	print("  cuts of own line: host %d guest %d; of the puppet's: host %d guest %d" % [own_cuts[0], own_cuts[1],
		puppet_cuts[0], puppet_cuts[1]])
	print("  puppet vs the real kite: host sees guest within %.2f m (%d frames), guest sees host within %.2f m (%d)" % [
		track_err[0], tracked[0], track_err[1], tracked[1]])
	var together := true
	for ph: Match.Phase in [Match.Phase.LAUNCH, Match.Phase.COUNTDOWN, Match.Phase.PLAYING]:
		together = together and phase_frames[0].has(ph) and phase_frames[1].has(ph) \
			and absf(float(phase_frames[0][ph]) - float(phase_frames[1][ph])) <= 2.5 * dt
	_check(together, "online: both PCs launch, count down and start the fight together")
	_check(clock_gap < 0.05, "online: both clocks agree during the fight (within %.3f s)" % clock_gap)
	_check(wind_gap < 0.05, "online: both PCs fly in the same wind at the same time (within %.3f s)" % wind_gap)
	_check(tracked[0] > 600 and tracked[1] > 600 and track_err[0] < 0.8 and track_err[1] < 0.8,
		"online: each puppet kite follows the friend's real kite (within %.2f / %.2f m)" % [track_err[0], track_err[1]])
	_check(a.phase == Match.Phase.FINISHED and b.phase == Match.Phase.FINISHED, "online: both PCs finish the match")
	_check(a.player_cuts + a.rival_cuts >= 1, "online: at least one cut happens (%d)" % (a.player_cuts + a.rival_cuts))
	_check(own_cuts[0] == puppet_cuts[1] and own_cuts[1] == puppet_cuts[0],
		"online: every cut decided on one PC is shown on the other")
	_check(a.player_cuts == b.rival_cuts and a.rival_cuts == b.player_cuts and a.rival_cuts == own_cuts[0]
		and b.rival_cuts == own_cuts[1], "online: both PCs show the same score, one point per cut (%d-%d)" % [
			a.player_cuts, a.rival_cuts])
	var mirrored := ((a.result == Match.Result.PLAYER_WIN and b.result == Match.Result.RIVAL_WIN)
		or (a.result == Match.Result.RIVAL_WIN and b.result == Match.Result.PLAYER_WIN)
		or (a.result == Match.Result.DRAW and b.result == Match.Result.DRAW))
	_check(mirrored, "online: both PCs agree on the result (host %s, guest %s)" % [
		Match.Result.keys()[a.result], Match.Result.keys()[b.result]])
	var t_end := t
	print("  at the end: host kite %s on %.1f m, guest kite %s on %.1f m" % [Flyer.KiteState.keys()[a.player.kite_state],
		a.player.line_length, Flyer.KiteState.keys()[b.player.kite_state], b.player.line_length])
	while not (a.all_packed and b.all_packed) and t - t_end < 90.0:
		await get_tree().physics_frame
		t += dt
	_check(a.all_packed and b.all_packed, "online: both pack up, and each sees the friend's kite packed (%.1f s)" % (t - t_end))
	# XP: the server recorded both players' match and sent each their RESULT, which each result
	# screen shows.
	var xp_ok := true
	var air_gap := 0.0
	var got: Array[int] = []
	for m: OnlineMatch in [a, b]:
		var r := m.server_result
		var outcome := Profile.outcome_for(m.result, 0)
		if r.is_empty():
			xp_ok = false
			continue
		var want := PlayerRecord.new().xp_for_match(outcome, int(r["cuts"]), float(r["survival"]), int(r["early_snaps"]),
			Game.player_spool(0))
		xp_ok = xp_ok and String(r["outcome"]) == PlayerRecord.OUTCOME_NAMES[outcome] and int(r["cuts"]) == m.player_cuts \
			and int(r["against"]) == m.rival_cuts and int((r["xp"] as Dictionary)["total"]) == int(want["total"])
		air_gap = maxf(air_gap, absf(float(r["survival"]) - m.player_air_time))
		got.append(int((r["xp"] as Dictionary)["total"]))
		var screen := m.get_node("ResultScreen") as ResultScreen
		xp_ok = xp_ok and screen.report.get("where", "") == "account" and int(screen.report.get("total", -1)) == got[-1]
	print("  RESULT: host %s, guest %s; time up %.1f / %.1f s on the server, %.1f / %.1f s on the PCs" % [
		str(got[0]) if got.size() > 0 else "-", str(got[1]) if got.size() > 1 else "-",
		float(a.server_result.get("survival", -1.0)), float(b.server_result.get("survival", -1.0)), a.player_air_time,
		b.player_air_time])
	_check(xp_ok and got.size() == 2, "online: the server records both players' match, and each result screen shows its XP")
	_check(xp_ok and air_gap < 0.5, "online: the server's time up matches each PC's own count (within %.2f s)" % air_gap)
	await _free_pair(pair)


## Where a kite was at shared time `at` (life `life`), from its history; INF when unknown.
func _history_at(hist: Array, at: float, life: int) -> Vector3:
	for k in range(hist.size() - 1, 0, -1):
		var h0: Array = hist[k - 1]
		var h1: Array = hist[k]
		if float(h0[0]) <= at and at <= float(h1[0]):
			if int(h0[2]) != life or int(h1[2]) != life:
				return Vector3.INF
			var u := (at - float(h0[0])) / maxf(float(h1[0]) - float(h0[0]), 1e-6)
			return (h0[1] as Vector3).lerp(h1[1], u)
	return Vector3.INF


## The cut that wins the match: the server's finish comes right behind the cut, before the
## other PC's playback reaches it. The cut must still show there, and before the result.
func _online_winning_cut() -> void:
	print("-- online: a cut wins the match (first to one cut)")
	var pair: Dictionary = await _online_pair("field")
	var a: OnlineMatch = pair["matches"][0]
	var b: OnlineMatch = pair["matches"][1]
	var referee: Node = pair["referee"]
	referee.match_settings = (referee.match_settings as MatchSettings).duplicate()
	referee.match_settings.cuts_to_win = 1
	# The server records the match but RESULT never arrives: the host saves it here, for the
	# account. (One Profile serves both PCs in this process, so only the host's screen records.)
	referee.lose_results = true
	Profile.record_in_memory = true
	Profile.account_id = "host-id"
	Profile.queue.clear()
	b.get_node("ResultScreen").queue_free()
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	while not (a.phase == Match.Phase.PLAYING and b.phase == Match.Phase.PLAYING and b.player.has_kite_in_air()
			and a.rival.has_kite_in_air()) and t < 90.0:
		await get_tree().physics_frame
		t += dt
	var shown := []  # the host's phase when its copy of the guest's line was cut
	a.cuts.line_cut.connect(func(v: Flyer, _att: Flyer, _p: Vector3) -> void:
		if v == a.rival:
			shown.append(a.phase))
	b.cuts.debug_cut(b.player, b.rival)  # the guest's PC cuts the guest's own line
	t = 0.0
	while not (a.phase == Match.Phase.FINISHED and b.phase == Match.Phase.FINISHED) and t < 3.0:
		await get_tree().physics_frame
		t += dt
	print("  finished after %.2f s: host %s %d-%d, guest %s %d-%d; the host saw the cut %s" % [t,
		Match.Result.keys()[a.result], a.player_cuts, a.rival_cuts, Match.Result.keys()[b.result], b.player_cuts,
		b.rival_cuts, "before the result" if shown == [Match.Phase.PLAYING] else str(shown)])
	_check(a.result == Match.Result.PLAYER_WIN and b.result == Match.Result.RIVAL_WIN and a.player_cuts == 1
		and b.rival_cuts == 1, "online: the cut wins the match on both PCs")
	_check(shown == [Match.Phase.PLAYING] and not a.rival.has_kite(),
		"online: the winning cut shows on the friend's PC, before the result")
	var t_end := t
	while not (a.all_packed and b.all_packed) and t - t_end < 90.0:
		await get_tree().physics_frame
		t += dt
	_check(a.all_packed and b.all_packed and a.rival.kite_state == Flyer.KiteState.PACKED,
		"online: both pack up; the cut flyer counts as packed on both PCs (%.1f s)" % (t - t_end))
	while t - t_end < 7.0:  # past the result screen's wait for RESULT
		await get_tree().physics_frame
		t += dt
	var screen := a.get_node("ResultScreen") as ResultScreen
	var saved_here: bool = screen.report.get("where", "") == "queued" and screen.report.get("entry", "") == referee.match_id \
		and Profile.is_queued(referee.match_id)
	var sync := ProgressSync.new()
	sync.call_server = referee.profiles.caller("host-id")
	var account_xp := int((referee.profiles.store["host-id"] as Dictionary)["xp"])
	var ok: bool = await sync.sync("host-id", false)
	_check(saved_here and ok and Profile.queue.is_empty() and Profile.player(0).xp == account_xp
		and int((referee.profiles.store["host-id"] as Dictionary)["xp"]) == account_xp,
		"online: with RESULT lost the match is saved here with its id, and the account counts it once (%d XP)" % account_xp)
	Profile.record_in_memory = false
	Profile.account_id = ""
	Profile.queue.clear()
	Profile.player(0).reset()
	await _free_pair(pair)


func _online_friend_leaves() -> void:
	print("-- online: the friend leaves mid-match")
	var pair: Dictionary = await _online_pair("rooftop")
	var a: OnlineMatch = pair["matches"][0]
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	while a.phase != Match.Phase.LAUNCH and t < 10.0:
		await get_tree().physics_frame
		t += dt
	await _run(3.0)
	(pair["ends"][1] as Node).leave_match()  # the guest closes the game
	t = 0.0
	while a.phase != Match.Phase.FINISHED and t < 3.0:
		await get_tree().physics_frame
		t += dt
	print("  host: %s, result %s, \"%s\" after %.2f s" % [Match.Phase.keys()[a.phase], Match.Result.keys()[a.result],
		a.end_reason, t])
	_check(a.phase == Match.Phase.FINISHED and a.result == Match.Result.NONE and a.end_reason.begins_with("Guesty left"),
		"online: the host's match ends with no result when the guest leaves")
	_check(Profile.outcome_for(a.result, 0) == PlayerRecord.Outcome.NO_CONTEST,
		"online: it counts as no contest (no result XP)")
	_check(a.rival.kite_state == Flyer.KiteState.PACKED and not a.rival.has_kite() and not a.rival.helper.visible,
		"online: the guest's kite and helper are put away on the host's PC")
	await _run(0.3)
	var screen := a.get_node("ResultScreen") as ResultScreen
	_check(screen.report.get("why", "") == "no_fight" and a.server_result.is_empty()
		and ((pair["referee"] as Node).get("profiles").store as Dictionary).is_empty(),
		"online: called off before the fight, nothing is recorded and the result screen says so")
	await _run(screen.show_delay + 0.3)
	_check((screen.get_node("%Winner") as Label).text.ends_with("The fight never began, so nothing counts.")
		and (screen.get_node("%SurvivedNote") as Label).text == "The fight never began.",
		"online: its result screen doesn't claim the cuts and time up count")
	await _free_pair(pair)


## The host's link drops mid-fight without a word (Wi-Fi gone): nothing more goes either way
## and nobody is told. Each PC must end the match on its own, blame the right link, and show
## no contest; the server records the match once when the guest leaves.
func _online_link_drop() -> void:
	print("-- online: the host's link drops mid-fight, without a word")
	var pair: Dictionary = await _online_pair("rooftop")
	var a: OnlineMatch = pair["matches"][0]
	var b: OnlineMatch = pair["matches"][1]
	var referee: Node = pair["referee"]
	var s := OnlineMatch.SETTINGS
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	while a.phase != Match.Phase.PLAYING and t < 120.0:
		await get_tree().physics_frame
		t += dt
	_check(a.phase == Match.Phase.PLAYING, "online drop: the fight began (%.0f s)" % t)
	await _run(2.0)
	referee.drop(pair["ends"][0])
	await _run(s.lost_after + 0.5)
	var ca := a.connection()
	var cb := b.connection()
	print("  after %.1f s: host chip %s, guest chip %s" % [s.lost_after + 0.5, ca, cb])
	_check(int(ca["state"]) == 2 and String(ca["who"]) == "you" and int(cb["state"]) == 2 and String(cb["who"]) == "friend",
		"online drop: the host sees its own link lost, the guest sees the host gone quiet")
	_check(a.phase == Match.Phase.PLAYING and b.phase == Match.Phase.PLAYING,
		"online drop: neither ends the match before friend_gone_after")
	t = 0.0
	while not (a.phase == Match.Phase.FINISHED and b.phase == Match.Phase.FINISHED) and t < s.friend_gone_after + 2.0:
		await get_tree().physics_frame
		t += dt
	print("  host: %s \"%s\"; guest: %s \"%s\"" % [Match.Result.keys()[a.result], a.end_reason,
		Match.Result.keys()[b.result], b.end_reason])
	_check(a.result == Match.Result.NONE and a.end_reason == "The connection to the server dropped"
		and b.result == Match.Result.NONE and b.end_reason.begins_with("Nothing heard from hosty"),
		"online drop: both end with no result, each naming the right link")
	var sa := a.get_node("ResultScreen") as ResultScreen
	await _run(sa.show_delay + s.result_wait + 0.5)  # it waits for a RESULT that never comes
	var wa := sa.get_node("%Winner") as Label
	var wb := (b.get_node("ResultScreen") as ResultScreen).get_node("%Winner") as Label
	_check(wa.text.contains("still count") and wb.text.contains("still count"),
		"online drop: the result screens say cuts and time up still count (the fight began)")
	var store: Dictionary = referee.get("profiles").store
	_check(store.has("host-id") and store.has("guest-id") and a.server_result.is_empty() and b.server_result.is_empty(),
		"online drop: the server recorded both players' match when the guest left; no RESULT got through")
	await _run(referee.get("server_notice_after") as float)  # the server notices the dead link: no harm
	_check(a.phase == Match.Phase.FINISHED and b.phase == Match.Phase.FINISHED,
		"online drop: the server noticing the dead link later changes nothing")
	await _free_pair(pair)


# ---------------------------------------------------------------- story

func test_story() -> void:
	Game.autopilot = false
	var penalty_before := Profile.player(0).nosedive_penalty
	var done_before := Profile.story_done
	Profile.story_done = 0
	await _story_text()
	await _story_full_run()
	await _story_pause_menu()
	await _story_landing_retry()
	await _story_safety_valve()
	_check(Profile.player(0).nosedive_penalty == penalty_before,
		"story: a nosedive in the story leaves no penalty for the next match")
	Profile.story_done = done_before


func _new_story(chapter: int) -> StoryMatch:
	Game.story_chapter = chapter
	var m := (load("res://src/match/story_match.tscn") as PackedScene).instantiate() as StoryMatch
	add_child(m)
	await get_tree().physics_frame
	m.director.stay_at_end = true
	return m


func _end_story(m: StoryMatch) -> void:
	get_tree().paused = false
	Input.action_release("pull")
	Input.action_release("reel")
	m.queue_free()
	await get_tree().physics_frame


func _story_ui(m: StoryMatch) -> StoryUi:
	return m.get_node("StoryUi") as StoryUi


## Press pull through cards and lines until a task is up or a question is asked (or `seconds`
## of game time pass, counting paused time).
func _read_to_task(m: StoryMatch, seconds := 30.0) -> void:
	var d := m.director
	var frames := 0
	while frames < int(seconds * 60.0) and not d.finished:
		if not d.choices.is_empty() or (d.task != "" and not d.blocking):
			return
		if d.blocking:
			Game.press_action("pull")
			await _frames(8)
			frames += 8
		else:
			await get_tree().physics_frame
			frames += 1


## Wait (up to `seconds` of game time) until `cond` holds; returns whether it does.
func _wait_for(cond: Callable, seconds: float) -> bool:
	var frames := 0
	while not cond.call() and frames < int(seconds * 60.0):
		await get_tree().physics_frame
		frames += 1
	return cond.call()


## Every line, task and option fits where it's shown, every step the chapters use has its
## words, and every word is English with its keys filled in.
func _story_text() -> void:
	var script_data := StoryMatch.SCRIPT
	var values := {"target_line": "30", "start_line": "40", "wind": "6.5", "tail": "medium tail"}
	var m: StoryMatch = await _new_story(1)
	var ui := _story_ui(m)
	await _frames(2)
	var box := ui.dialogue_box()
	var too_long: Array[String] = []
	var unfilled: Array[String] = []
	var speakers := ["UNCLE", "YOU", "LITTLE BROTHER", "RIVAL"]
	var bad_speaker: Array[String] = []
	var not_english: Array[String] = []
	var task_font := ui.task_plate().get_theme_font(&"font", &"TaskLabel")
	var task_size := ui.task_plate().get_theme_font_size(&"font_size", &"TaskLabel")
	var widest_task := 0.0
	var count := 0
	for e: Dictionary in script_data.all_text():
		var raw := String(e["text"])
		var where := "ch%d %s" % [e["chapter"], e["step"]]
		for ch in raw:
			if ch.unicode_at(0) > 0x7f:
				not_english.append("%s: '%s'" % [where, raw])
				break
		match String(e["kind"]):
			"line":
				var parts := StoryScript.split_line(raw)
				if not speakers.has(parts[0]):
					bad_speaker.append("%s: '%s'" % [where, raw])
				var text := StoryUi.format_text(parts[1], values)
				if text.contains("{"):
					unfilled.append("%s: '%s'" % [where, text])
				var rows := box.rows_for(text)
				if rows > box.max_rows:
					too_long.append("%s (%d rows): '%s'" % [where, rows, text])
			"task":
				var t := StoryUi.format_text(raw, values)
				if t.contains("{"):
					unfilled.append("%s: '%s'" % [where, t])
				# The plate: the task in Bebas plus room for "30 / 30 M" and the icon.
				var w := task_font.get_string_size(t.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, task_size).x
				widest_task = maxf(widest_task, w)
				if w > 1000.0:
					too_long.append("%s (task, %d px): '%s'" % [where, roundi(w), t])
		count += 1
	for l in too_long + unfilled + bad_speaker + not_english:
		print("    ", l)
	_check(count > 60, "story text: %d lines, tasks and options checked" % count)
	_check(too_long.is_empty(), "story text: every line fits the dialogue box in %d rows, every task the plate (%d don't)" % [
		box.max_rows, too_long.size()])
	_check(unfilled.is_empty(), "story text: every {key} and {number} is filled in (%d aren't)" % unfilled.size())
	_check(bad_speaker.is_empty(), "story text: every line has a speaker from the cast (%d don't)" % bad_speaker.size())
	_check(not_english.is_empty(), "story text: all plain English text, no other script (%d lines aren't)" % not_english.size())
	# Every step each chapter uses is there, with the words it needs.
	var missing: Array[String] = []
	_check(script_data.chapters.size() == StoryDirector.NEEDS.size(), "story text: %d chapters, as the director runs" % script_data.chapters.size())
	for c in mini(script_data.chapters.size(), StoryDirector.NEEDS.size()):
		var ch := script_data.chapters[c]
		if ch.title == "" or ch.tagline == "":
			missing.append("chapter %d: title or line" % (c + 1))
		var needs: Dictionary = StoryDirector.NEEDS[c]
		for id: String in needs:
			var found: StoryStep = null
			for st in ch.steps:
				if st.id == id:
					found = st
			if found == null:
				missing.append("chapter %d: step '%s'" % [c + 1, id])
				continue
			for field: String in needs[id]:
				var v: Variant = found.get(field)
				if (v is String and v == "") or (v is PackedStringArray and (v as PackedStringArray).is_empty()):
					missing.append("chapter %d, %s: no %s" % [c + 1, id, field])
	for l in missing:
		print("    missing: ", l)
	_check(missing.is_empty(), "story text: no missing line (every step has its lines, task and retries)")
	_check(script_data.end_title != "" and script_data.end_line != "", "story text: the last card has its words")
	# Cards: titles and lines fit the screen.
	var card_font := ui.chapter_card().get_theme_font(&"font", &"ChapterTitle")
	var card_size := ui.chapter_card().get_theme_font_size(&"font_size", &"ChapterTitle")
	var line_font := ui.chapter_card().get_theme_font(&"font", &"ChapterLine")
	var line_size := ui.chapter_card().get_theme_font_size(&"font_size", &"ChapterLine")
	var widest := 0.0
	for ch in script_data.chapters:
		widest = maxf(widest, card_font.get_string_size(ch.title, HORIZONTAL_ALIGNMENT_LEFT, -1, card_size).x)
		widest = maxf(widest, line_font.get_string_size(ch.tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, line_size).x)
	widest = maxf(widest, card_font.get_string_size(script_data.end_title, HORIZONTAL_ALIGNMENT_LEFT, -1, card_size).x)
	_check(widest <= 1300.0, "story text: chapter cards fit the screen (widest %d px of 1300)" % roundi(widest))
	print("    widest task %d px, widest card text %d px" % [roundi(widest_task), roundi(widest)])
	await _end_story(m)


## The whole story from home to landing, with real input wherever a person could press keys
## (the AI flies the boy's kite from the line-out to the cut, as Uncle does in chapter 5).
func _story_full_run() -> void:
	var m: StoryMatch = await _new_story(1)
	var d := m.director
	var ui := _story_ui(m)
	var hud := m.get_node("HUD") as Hud
	var pull := Hud._keys("pull", 1)
	await _frames(2)
	_check(d.chapter == 1 and d.card.get("kind") == "title" and d.blocking and get_tree().paused,
		"story 1: the chapter's title card comes first and holds the game")
	_check(ui.chapter_card().visible and ui.chapter_card().words()[0] == "CHAPTER 1" and ui.chapter_card().words()[1] == "Home",
		"story 1: the card reads CHAPTER 1, Home")
	_check(m.phase == Match.Phase.PREP and m.prep == Match.Prep.WALK and m.walk != null and m.walk.hold_to_walk,
		"story 1: it starts with the walk from home, which moves only while pull is held")
	await _read_to_task(m)
	_check(d.step_id == "call" and not d.blocking and not get_tree().paused, "story 1: Uncle calls, then play goes on")
	_check(ui.task_plate().shown() == "Hold %s to walk up to the roof" % pull,
		"story 1: the task plate says '%s'" % ui.task_plate().shown())
	var start := m.player.global_position
	await _frames(60)
	_check(_flat(start, m.player.global_position) < 0.01, "story 1: without pull the boy stays put")
	Input.action_press("pull")
	await _frames(120)
	Input.action_release("pull")
	var moved := _flat(start, m.player.global_position)
	_check(moved > 1.0, "story 1: holding pull walks him on (%.1f m in 2 s)" % moved)
	var barks := d.bark_serial
	await _frames(int((StoryMatch.STORY.nudge_seconds + 0.5) * 60.0))
	_check(d.bark_serial > barks and String(d.bark.get("speaker", "")) == "UNCLE", "story 1: stop on the way and Uncle calls down")
	Input.action_press("pull")
	var walked := await _wait_for(func() -> bool: return m.walk.done, 90.0)
	Input.action_release("pull")
	_check(walked and _flat(m.player.global_position, m.location.player_spot.global_position) < 0.05,
		"story 1: held to the end, the walk reaches the spot")
	await _read_to_task(m, 60.0)
	_check(Profile.story_done >= 1 and d.chapter == 2 and Game.story_chapter == 2,
		"story 2: chapter 1 is saved as done; chapter 2 runs (and a restart would replay it)")
	_check(m.phase == Match.Phase.PREP and m.prep == Match.Prep.GEAR, "story 2: at the gear check")
	for id: String in StoryMatch.GEAR_LESSONS:
		var alone := true
		for other: String in GearCheck.ITEMS:
			if other != id and m.can_tick_gear(0, other):
				alone = false
		_check(d.step_id == id and m.can_tick_gear(0, id) and alone, "story 2: '%s' is the only item that can be ticked now" % id)
		Game.press_action("pull")
		await _frames(8)
		_check(m.gear_given(0, id), "story 2: pull ticks '%s'" % id)
		await _read_to_task(m, 60.0)
	_check(Profile.story_done >= 2 and d.chapter == 3 and d.step_id == "tail" and d.choices.size() == 3,
		"story 3: chapter 2 done; Uncle asks which tail")
	_check(not m.can_start_gear() and m.phase == Match.Phase.PREP, "story 3: START waits for the tail")
	var right := StoryMatch.TAILS.find(m.right_tail())
	_check(right == 2, "story 3: on the rooftop (%.1f m/s) the right tail is the long one" % m.wind.settings.base_speed)
	var box := ui.dialogue_box()
	await _wait_for(func() -> bool: return not box.is_typing(), 6.0)
	Game.press_action("pull")  # the first option: the short tail
	await _frames(8)
	_check(d.choices.is_empty() and String(d.line.get("text", "")).begins_with("Too short"),
		"story 3: a short tail in this wind is explained ('%s')" % d.line.get("text", ""))
	await _read_to_task(m)
	_check(d.choices.size() == 3 and m.tail == "", "story 3: then the question again")
	await _wait_for(func() -> bool: return not box.is_typing(), 6.0)
	Game.press_action("steer_right")
	await _frames(6)
	Game.press_action("steer_right")
	await _frames(6)
	Game.press_action("pull")
	await _frames(8)
	_check(m.tail == "long" and m.gear_given(0, "tail"), "story 3: steer to the long tail and pull: tied on and ticked")
	await _read_to_task(m)
	_check(d.step_id == "start" and m.can_start_gear(), "story 3: then START can be pressed")
	Game.press_action("pull")
	await _frames(10)
	_check(m.phase == Match.Phase.LAUNCH and not m.player.controls_enabled and m.player.has_line()
		and m.player.kite_state == Flyer.KiteState.GROUNDED,
		"story 3: START lays the kite down with the line tied on; the controls wait for the wind lesson")
	_check(hud.status.text == "" or hud.status_toast.modulate.a < 0.05, "story 3: no launch prompt while the controls wait")
	await _read_to_task(m)
	_check(d.step_id == "lull" and not d.wind_steady() and m.wind.gust_factor() < 0.6,
		"story 3: the wind drops into a lull (gust factor %.2f)" % m.wind.gust_factor())
	await _frames(3)
	_check(hud.wind_chip.text == "Lull", "story 3: the wind card says Lull ('%s')" % hud.wind_chip.text)
	var b0 := d.bark_serial
	Game.press_action("pull")
	await _frames(10)
	_check(d.bark_serial > b0 and d.step_id == "lull" and m.player.kite_state == Flyer.KiteState.GROUNDED,
		"story 3: a press in the lull: 'not yet', and the kite stays down")
	var steady := await _wait_for(func() -> bool: return d.wind_steady(), 12.0)
	await _frames(3)
	_check(steady and hud.wind_chip.text == "Steady", "story 3: the wind rises again; the card says Steady")
	Game.press_action("pull")
	await _frames(10)
	_check(d.blocking and String(d.line.get("text", "")).begins_with("Now!"), "story 3: pressed when it's steady: 'Now!'")
	await _read_to_task(m)
	_check(Profile.story_done >= 3 and d.chapter == 4 and d.step_id == "launch" and m.player.controls_enabled,
		"story 4: chapter 3 done; the launch, with the controls")
	_check(m.wind.gust_hold >= 0.99 and d.wind_steady(), "story 4: a steady wind for the first launch")
	Input.action_press("pull")
	await _frames(60)
	Input.action_release("pull")
	var up := await _wait_for(func() -> bool: return d.blocking or d.step_id != "launch", 20.0)
	_check(up and m.player.has_kite_in_air(), "story 4: hold pull, let go: the kite goes up")
	await _read_to_task(m)
	_check(d.step_id == "line_out" and d.task_progress.ends_with("/ 30 m"), "story 4: then let out 30 m ('%s')" % d.task_progress)
	# From here the AI flies the boy's kite (a test can't fly by hand): it lets line out, then fights.
	m.uncle_flies()
	var out := await _wait_for(func() -> bool: return d.step_id != "line_out" or d.blocking, 150.0)
	_check(out and m.player.line_length >= 30.0, "story 4: 30 m out (%.0f m)" % m.player.line_length)
	await _read_to_task(m)
	var ai := m.rival.get_node_or_null("AIPilot") as AIPilot
	_check(d.step_id == "rival" and ai != null and ai.settings == StoryMatch.STORY.rival_ai,
		"story 4: the rival joins in, flown by the gentle AI")
	if ai:
		_check(ai.settings.reaction_time > AI_SETTINGS.reaction_time and ai.settings.aim_error_deg > AI_SETTINGS.aim_error_deg,
			"story 4: gentler than the match rival (reacts in %.2f s, aims %.0f deg off)" % [ai.settings.reaction_time, ai.settings.aim_error_deg])
	await _wait_for(func() -> bool: return d.step_id == "fight", 60.0)
	await _read_to_task(m)
	_check(m.phase == Match.Phase.PLAYING and m.cuts.enabled and not hud.clock.visible, "story 4: the fight: cutting on, no clock")
	var cut := await _wait_for(func() -> bool: return m.player_cuts >= 1, 420.0)
	_check(cut, "story 4: the boy cuts the rival's kite (after losing %d lines)" % m.rival_cuts)
	await _frames(2)
	_check(m.rival.get_node_or_null("AIPilot") == null and m.respawn_in(m.rival) < 0.0, "story 4: the rival gets no new kite")
	await _read_to_task(m)
	# A kite left low by the fight is flown back up by Uncle first.
	if d.step_id == "fly_up":
		await _wait_for(func() -> bool: return d.blocking or d.step_id != "fly_up", 120.0)
		await _read_to_task(m)
	_check(Profile.story_done >= 4 and d.chapter == 5 and d.step_id == "land", "story 5: chapter 4 done; bring it home")
	m.hand_over()  # the test's autopilot flew the fight; now it's hands on the reel
	# The fight is never the same twice: a crash sends Uncle to put it back up, once at most.
	var crashes := [0]
	m.player.kite_crashed.connect(func(_f: Flyer) -> void: crashes[0] += 1)
	var landed := false
	for attempt in 2:
		Input.action_press("reel")
		await _wait_for(func() -> bool: return d.blocking or d.step_id != "land", 150.0)
		Input.action_release("reel")
		landed = d.blocking and d.step_id == "land"
		if landed:
			break
		await _wait_for(func() -> bool: return d.blocking, 180.0)
		await _read_to_task(m)
	var st := m.player.kite_state
	_check(landed and m.respawn_in(m.player) < 0.0
		and (st == Flyer.KiteState.GROUNDED or st == Flyer.KiteState.HELD),
		"story 5: holding reel lands the kite (the nose kept up for you; %s, %d crashes)" % [STATE_NAMES[st], crashes[0]])
	_check(not m.player.landing_aid, "story 5: the landing aid is off once it's down")
	await _read_to_task(m)
	_check(d.step_id == "pack", "story 5: then pack it away")
	Input.action_press("reel")
	var packed := await _wait_for(func() -> bool: return m.player.kite_state == Flyer.KiteState.PACKED, 90.0)
	Input.action_release("reel")
	_check(packed, "story 5: keep reeling: it's wound in and packed away")
	await _read_to_task(m, 30.0)
	_check(d.finished and Profile.story_done == 5, "story: the last card; all five chapters saved as done")
	_check(ui.chapter_card().words()[0] == "THE END" or not ui.chapter_card().visible, "story: it ends on THE END")
	await _end_story(m)


## Esc over a story line: the menu opens over it and closing it leaves the line holding the game.
func _story_pause_menu() -> void:
	var m: StoryMatch = await _new_story(2)
	var d := m.director
	await _frames(40)
	Game.press_action("pull")  # close the title card
	await _frames(8)
	_check(d.blocking and not d.line.is_empty(), "story pause: a line is up")
	var pm := m.get_node("PauseMenu") as PauseMenu
	Game.press_action("menu")
	await _frames(4)
	_check(pm.is_open() and m.menu_open and get_tree().paused, "story pause: Esc opens the pause menu over the line")
	_check(String((pm.get_node("%Info") as Label).text).begins_with("Story") and (pm.get_node("%RestartButton") as Button).text.to_upper() == "RESTART CHAPTER"
		and (pm.get_node("%KiteButton") as Button).text.to_upper() == "CHAPTERS",
		"story pause: it says the chapter and offers Restart Chapter and Chapters")
	var serial := d.line_serial
	Game.press_action("pull")
	await _frames(8)
	_check(d.line_serial == serial, "story pause: pull doesn't read on under the menu")
	pm.resume()
	await _frames(2)
	_check(not pm.is_open() and get_tree().paused and d.blocking, "story pause: closing it leaves the line holding the game")
	Game.press_action("pull")
	await _frames(8)
	Game.press_action("pull")
	await _frames(8)
	_check(d.line_serial > serial, "story pause: then pull reads on")
	await _end_story(m)


## Chapter 5 on its own: Uncle flies the kite up, a nosedive sends it back up to try again.
func _story_landing_retry() -> void:
	var m: StoryMatch = await _new_story(5)
	var d := m.director
	await _read_to_task(m)
	_check(d.step_id == "fly_up" and m.uncle_flying() and m.phase == Match.Phase.LAUNCH,
		"story 5 alone: Uncle flies the kite up first")
	var handed := await _wait_for(func() -> bool: return d.blocking or d.step_id != "fly_up", 120.0)
	_check(handed and m.player.line_length >= 29.0, "story 5 alone: up to 30 m (%.0f m)" % m.player.line_length)
	await _read_to_task(m)
	_check(d.step_id == "land" and not m.uncle_flying(), "story 5 alone: he hands it over to land")
	# Crank too fast (reel and pull together): a nosedive.
	Input.action_press("reel")
	Input.action_press("pull")
	var crashed := await _wait_for(func() -> bool: return d.step_id == "fly_up" or m.uncle_flying(), 60.0)
	Input.action_release("reel")
	Input.action_release("pull")
	_check(crashed and String(d.bark.get("text", "")).begins_with("Too fast"),
		"story 5 alone: reel and pull together nosedive it: 'Too fast!' (%s)" % d.bark.get("text", ""))
	var flown := await _wait_for(func() -> bool: return m.uncle_flying(), 30.0)
	var back := await _wait_for(func() -> bool: return not m.uncle_flying(), 150.0)
	await _read_to_task(m)
	_check(flown and back and d.step_id == "land" and m.player.has_kite_in_air() and d.task != "",
		"story 5 alone: Uncle puts it back up and you try the landing again")
	await _end_story(m)


## Chapter 4's safety valve: each line lost leaves the rival's line weaker.
func _story_safety_valve() -> void:
	var m: StoryMatch = await _new_story(4)
	var d := m.director
	await _read_to_task(m)
	var levels := StoryMatch.STORY.rival_health_after_losses
	var ok := true
	for losses in 5:
		m.rival.line.health = 1.0
		d.set("_losses", losses)
		d.rival_line_check()
		var want: float = levels[mini(losses, levels.size() - 1)]
		if not is_equal_approx(m.rival.line.health, want):
			ok = false
	_check(ok and levels[0] >= 0.99 and levels[levels.size() - 1] < levels[0],
		"story 4: the rival's line starts full, then weaker after each line you lose (%s)" % str(levels))
	await _end_story(m)


# ---------------------------------------------------------------- festivals

## The calendar at its edges, the kites that open and lock with it, the banner, the shop and
## the skies, all on test dates.
func test_festival() -> void:
	_check(Festivals.current == null and Festivals.coming() == null, "festival: tests have none unless they ask for a date")
	for c: Array in [
			["2027-04-13", ""], ["2027-04-14", "pohela_boishakh"], ["2027-04-20", "pohela_boishakh"], ["2027-04-21", ""],
			["2026-12-14", ""], ["2026-12-15", "winter"], ["2026-12-31", "winter"], ["2027-01-01", "winter"],
			["2027-01-15", "winter"], ["2027-01-16", ""], ["2028-02-29", ""]]:
		var ok := Festivals.pretend(c[0])
		var id := Festivals.current.id if Festivals.current else ""
		_check(ok and id == c[1], "festival: %s is %s" % [c[0], c[1] if c[1] != "" else "no festival"])
	_check(not Festivals.pretend("2027-02-30") and not Festivals.pretend("soon"), "festival: a date that isn't one is refused")
	_check(Festivals.countdown(4 * 86400 + 6 * 3600 + 12 * 60 + 33) == "4 DAYS 06:12:33"
		and Festivals.countdown(86400) == "1 DAY 00:00:00" and Festivals.countdown(59.9) == "00:00:59", "festival: the countdown reads right")
	Festivals.pretend("2027-01-15")
	_check(Festivals.seconds_left() > 0.0 and Festivals.seconds_left() <= 86400.0, "festival: the last day has under a day left (%s)" % Festivals.countdown(Festivals.seconds_left()))
	Festivals.pretend("2027-03-31")
	var soon := Festivals.coming()
	_check(soon != null and soon.id == "pohela_boishakh" and Festivals.days_until(soon) == 14, "festival: announced 14 days before")
	Festivals.pretend("2027-03-30")
	_check(Festivals.coming() == null, "festival: and not 15 days before")

	# The kites.
	var ids: Array[String] = []
	var bare := PackedStringArray()
	for k in Profile.KITES.kites:
		if k.festival == "":
			continue
		ids.append(k.id)
		if Festivals.CALENDAR.find(k.festival) == null or k.assembly == KiteType.new().assembly or k.tail_note == "" \
				or k.xp_required != 0 or k.kite_settings == Profile.KITES.starter().kite_settings \
				or not k.kite_settings.provisional or k.kite_settings.resource_path != "res://tuning/kite_%s.tres" % k.id:
			bare.append(k.id)
	_check(ids.size() == 5 and bare.is_empty(),
		"festival: %d kites, each with a festival, its own assembly and tail, no XP, its own provisional handling %s" % [ids.size(), bare])
	var classic := Profile.KITES.starter().kite_settings
	_check(not classic.provisional and classic.launch_wind_offset == 0.0
		and Profile.KITES.find("winter_heavyweight").kite_settings.launch_wind_offset == 1.0
		and Profile.KITES.find("winter_heavyweight").kite_settings.mass > classic.mass
		and Profile.KITES.find("boishakh_sun").kite_settings.mass < classic.mass,
		"festival: the table's numbers: the winter kite heavier and needing 1 m/s more wind, the Boishakh Sun lighter")

	# Each flies: the AI launches it on its own handling and gets it up for the fight.
	Game.autopilot = true
	for id in ids:
		Game.flags["kite"] = id
		var fm: Match = await _new_match("field", Game.Prep.NONE)
		var up := await _wait_for(func() -> bool: return fm.phase >= Match.Phase.COUNTDOWN, 60.0)
		var top := 0.0
		for i in 60 * 20:
			await get_tree().physics_frame
			if fm.player.kite:
				top = maxf(top, fm.player.kite.global_position.y - fm.player.global_position.y)
		var k := fm.player.kite
		_check(up and fm.player.kite_settings == Profile.KITES.find(id).kite_settings
			and k != null and is_equal_approx(k.mass, fm.player.kite_settings.mass + fm.player.tail.mass(fm.player.tail_settings)),
			"festival: %s launches and is up for the fight (mass %.2f kg, %.0f m up within 20 s)" % [id, k.mass if k else 0.0, top])
		fm.queue_free()
		await _frames(2)
	Game.flags.erase("kite")
	Game.autopilot = false
	var keep := Profile.kite_id
	var heavy := Profile.KITES.find("winter_heavyweight")
	Festivals.pretend("2026-12-20")
	_check(Profile.player(0).is_new("fog_runner"), "festival: its kites are NEW")
	_check(Profile.select_kite(heavy) and Profile.selected_kite() == heavy, "festival: in winter the Winter Heavyweight can be chosen, with no XP")
	_check(not Profile.select_kite(Profile.KITES.find("boishakh_sun")), "festival: a New Year kite can't, in winter")
	Festivals.pretend("2027-01-16")
	_check(Profile.kite_id == heavy.id and Profile.selected_kite() == Profile.KITES.starter(),
		"festival: when it ends you fly the Classic again, the choice kept")
	Festivals.pretend("2027-12-15")
	_check(Profile.selected_kite() == heavy, "festival: and it's back next winter")

	# The gear check describes its own frame and tail.
	Game.flags["kite"] = "winter_heavyweight"
	var g := await _new_match("rooftop", Game.Prep.GEAR)
	var gc := g.get_node("GearCheck")
	_check("double spine" in String(gc._own_detail(gc._players[0], "spine")).to_lower()
		and "2 m" in String(gc._own_detail(gc._players[0], "tail")), "festival: the gear check names the heavier frame and the long tail")
	Game.flags.erase("kite")
	g.queue_free()
	await _frames(2)

	# The menu's banner.
	for c: Array in [["2026-12-20", "Winter Kite Festival", "ENDS IN 26 DAYS"], ["2027-04-14", "Pohela Boishakh", "ENDS IN 6 DAYS"],
			["2026-12-11", "Winter Kite Festival", "STARTS IN 4 DAYS"], ["2027-04-13", "Pohela Boishakh", "STARTS TOMORROW"], ["2027-08-01", "", ""]]:
		Festivals.pretend(c[0])
		var banner := FestivalBanner.new()
		banner.theme = load("res://src/ui/theme.tres")
		add_child(banner)
		await get_tree().process_frame
		var w := banner.words()
		_check(not banner.visible if c[1] == "" else banner.visible and w[0] == c[1] and w[2].begins_with(c[2]),
			"festival: %s, the banner: %s" % [c[0], "hidden" if c[1] == "" else "%s, %s" % [w[0], w[2]]])
		if c[0] == "2026-12-20":
			var before := w[2]
			OS.delay_msec(1100)  # the festival clock is the real one, not the simulation's
			await get_tree().process_frame
			await get_tree().process_frame
			_check(banner.words()[2] != before, "festival: the countdown runs")
			Festivals.pretend("2027-01-20")
			_check(not banner.visible, "festival: the banner goes when the festival ends with the menu open")
		banner.queue_free()

	# The shop: locked cards with the date they return.
	Festivals.pretend("2026-12-20")
	Profile.kite_id = Profile.KITES.starter().id
	Game.kite_select_festival = true
	var shop := (load("res://src/ui/kite_select.tscn") as PackedScene).instantiate()
	add_child(shop)
	await get_tree().process_frame
	var cards: Array[KiteCard] = shop._cards
	var open := 0
	var dated := 0
	for card in cards:
		if card.unlocked:
			open += 1
		elif card._lock_text.text == "RETURNS APRIL 14":
			dated += 1
	_check(cards.size() == 5 and open == 3 and dated == 2, "festival: the shop in winter: 3 open, 2 locked with 'RETURNS APRIL 14'")
	cards[4].pressed.emit()
	_check((shop.get_node("%UseButton") as Button).disabled and "April 14" in (shop.get_node("%ToastText") as Label).text,
		"festival: a locked one can be looked at, not used (%s)" % (shop.get_node("%ToastText") as Label).text)
	Festivals.pretend("2027-01-16")
	await get_tree().process_frame
	open = 0
	for card: KiteCard in shop._cards:
		open += 1 if card.unlocked else 0
	_check(open == 0 and shop._cards.size() == 5, "festival: it ends with the shop open: all five locked, still there")
	Game.kite_select_festival = false
	shop.queue_free()

	# The skies.
	for c: Array in [["2026-12-20", "winter"], ["2027-04-14", "pohela_boishakh"], ["2027-08-01", ""]]:
		for place: String in ["rooftop", "field"]:
			Festivals.pretend(c[0])
			var m := await _new_match(place, Game.Prep.NONE)
			var air: Atmosphere = null
			for n in m.location.get_children():
				if n is Atmosphere:
					air = n
			var sky := m.location.get_node_or_null("FestivalSky") as FestivalSky
			var e := Festivals.CALENDAR.find(c[1])
			if e:
				_check(m.weather.base_look == e.look_for(place) and air.settings != null and sky != null and sky.kite_count == e.sky_kites_for(place),
					"festival: %s on the %s: its own sky, %d far kites" % [e.display_name, place, sky.kite_count if sky else 0])
			else:
				_check(sky == null and m.weather.base_look.resource_path == "res://tuning/look_%s.tres" % place,
					"festival: no festival: the %s looks as usual" % place)
			m.queue_free()
			await _frames(2)
	Profile.kite_id = keep
	Festivals.pretend("")


# ---------------------------------------------------------------- music and ambience

## The buses and their volumes, which music plays where, each place's ambience, and a licence
## entry for every audio file.
func test_audio() -> void:
	var sends := {"Music": "Master", "Ambience": "Master", "Crowd": "Ambience", "Effects": "Master"}
	var wired := true
	for bus: String in sends:
		var i := AudioServer.get_bus_index(bus)
		wired = wired and i > 0 and AudioServer.get_bus_send(i) == StringName(sends[bus])
	_check(wired, "audio: Music, Ambience, Crowd and Effects buses, the crowd inside the ambience")

	# Every file is credited, and the music's credit is in Settings.
	var credits := FileAccess.get_file_as_string("res://docs/credits.md")
	var shipped := FileAccess.get_file_as_string("res://assets/CREDITS.md")
	var missing := PackedStringArray()
	var files := 0
	for dir: String in ["res://assets/audio/music", "res://assets/audio/ambience"]:
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() not in ["mp3", "ogg", "wav"]:
				continue
			files += 1
			var path := dir.trim_prefix("res://").path_join(f)
			for text in [credits, shipped]:
				var line := ""
				for l: String in text.split("\n"):
					if l.contains(path):
						line = l
				if not (line.contains("CC0 1.0") or line.contains("CC BY 4.0")) or not line.contains("https://"):
					missing.append(path)
	_check(files == 10 and missing.is_empty(), "audio: all %d files have a licence and a source in docs/credits.md and assets/CREDITS.md %s" % [files, missing])
	var menu := (load("res://src/ui/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	var credit := (menu.get_node("%MusicCredit") as Label).text
	_check(credit.contains("Dhaka") and credit.contains("Vadodora Chill Mix") and credit.contains("Kevin MacLeod")
		and credit.contains("creativecommons.org/licenses/by/4.0"), "audio: the music's CC BY credit is in Settings")

	# The sliders.
	var keep := [Profile.music_volume, Profile.ambience_volume]
	menu._open_settings()
	(menu.get_node("%MusicVolume") as HSlider).value = 50.0
	(menu.get_node("%AmbienceVolume") as HSlider).value = 0.0
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	var amb_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience"))
	_check(is_equal_approx(Profile.music_volume, 0.5) and absf(music_db - linear_to_db(0.5)) < 0.01 and amb_db < -70.0
		and (menu.get_node("%MusicValue") as Label).text == "50%" and (menu.get_node("%AmbienceValue") as Label).text == "0%",
		"audio: the sliders set the buses (music at 50%%: %.1f dB, ambience off: %.0f dB)" % [music_db, amb_db])
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effects")), 0.0), "audio: and leave the effects alone")
	Profile.set_music_volume(keep[0])
	Profile.set_ambience_volume(keep[1])

	# Which music where.
	_check(Music.mood_for(menu) == Music.Mood.MENU, "audio: the menu track in the menus")
	menu.queue_free()
	var m := await _new_match("field", Game.Prep.GEAR)
	_check(Music.mood_for(m) == Music.Mood.CALM, "audio: the calm track in the gear check")
	m.queue_free()
	await _frames(2)
	m = await _new_match("rooftop", Game.Prep.NONE)
	_check(Music.mood_for(m) == Music.Mood.NONE, "audio: no music from the launch on")
	m._set_phase(Match.Phase.FINISHED)
	_check(Music.mood_for(m) == Music.Mood.MENU, "audio: the menu track again at the result")
	_check(m.get_node_or_null("Ambience") != null, "audio: a match has its ambience")
	m.queue_free()
	await _frames(2)
	var s: StoryMatch = await _new_story(1)
	await _wait_for(func() -> bool: return s.director.blocking, 5.0)
	_check(Music.mood_for(s) == Music.Mood.CALM and Music._talking, "audio: the calm track in the story, quieter while someone talks")
	await _end_story(s)

	# Each place's layers.
	var winter := Festivals.CALENDAR.find("winter")
	var spring := Festivals.CALENDAR.find("pohela_boishakh")
	for c: Array in [["rooftop", null, 3], ["rooftop", spring, 3], ["rooftop", winter, 4], ["field", null, 2], ["field", winter, 3]]:
		var layers := Ambience.layers_for(c[0], c[1])
		_check(layers.size() == c[2], "audio: %s, %s: %d layers" % [c[0], c[1].display_name if c[1] else "no festival", layers.size()])


# ---------------------------------------------------------------- wind and weather

const WEATHER := preload("res://tuning/weather.tres")

## Wind statistics for one location, weather and season over `runs` two-minute stretches:
## base speed, mean, gust peak and low (as factors), gusts a minute, the largest step of the
## gust factor in one frame, and the share of time each warning is up.
func _wind_stats(loc: String, st: WeatherState, season: bool, runs := 6) -> Dictionary:
	var settings: WindSettings = load("res://tuning/wind_%s.tres" % loc)
	var ws := WEATHER
	var r := {"base": 0.0, "mean": 0.0, "peak": 1.0, "low": 9.0, "gusts": 0.0, "step": 0.0,
		"gusty": 0.0, "light": 0.0, "hints": 0.0, "sd": 0.0}
	var n := 0
	var sum2 := 0.0
	var dt := 1.0 / 60.0
	for run in runs:
		var w := Wind.new()
		var s := settings.duplicate() as WindSettings
		s.noise_seed = 1000 + run * 17
		w.apply_settings(s)
		w.speed_scale = st.wind_scale * (ws.season_wind_scale if season else ws.off_season_wind_scale)
		w.gust_scale = st.gust_scale * (ws.season_gust_scale if season else 1.0)
		w.frequency_scale = st.gust_frequency_scale * (ws.season_frequency_scale if season else 1.0)
		r["base"] = w.base_speed()
		var weather := Weather.new()
		weather._wind = w
		weather.state = st
		var was_up := false
		var prev := -1.0
		var t := 0.0
		while t < 120.0:
			w.time = t
			weather._physics_process(dt)
			var g := w.gust_factor()
			if prev >= 0.0:
				r["step"] = maxf(r["step"], absf(g - prev))
			prev = g
			r["mean"] += w.base_speed() * g
			sum2 += g * g
			n += 1
			r["peak"] = maxf(r["peak"], g)
			r["low"] = minf(r["low"], g)
			var up := w.gust_at(t) > 0.05 * s.gust_strength * w.gust_scale
			if up and not was_up:
				r["gusts"] += 1.0
			was_up = up
			if weather.gusty:
				r["gusty"] += dt
			if weather.light:
				r["light"] += dt
			t += dt
		r["hints"] += weather.light_hints
		weather.free()
		w.free()
	var total := 120.0 * runs
	r["mean"] /= n
	var mg: float = r["mean"] / r["base"]
	r["sd"] = sqrt(maxf(sum2 / n - mg * mg, 0.0))
	r["gusts"] /= total / 60.0
	r["gusty"] *= 100.0 / total
	r["light"] *= 100.0 / total
	r["hints"] /= runs
	r["expected_gusts"] = settings.gust_frequency * st.gust_frequency_scale * (ws.season_frequency_scale if season else 1.0)
	return r


## The wind's numbers in every weather and season, gusts that swell and fade (no jumps), the
## direction's drift, the warnings' thresholds and hint rule, each state's look, a match in each
## weather and in kite season, the HUD's weather card and warnings, and a whole match (gear
## check to pack-up) in clear, cloudy and festival weather.
func test_weather() -> void:
	var ws := WEATHER
	print("-- weather: wind per location, weather and season (6 x 2 minutes each)")
	var stats := {}
	for loc in ["rooftop", "field"]:
		for st: WeatherState in [ws.clear, ws.cloudy]:
			for season in [false, true]:
				var r := _wind_stats(loc, st, season)
				var key := "%s/%s/%s" % [loc, st.id, "season" if season else "off"]
				stats[key] = r
				print("  %-24s base %5.2f m/s  mean %5.2f  gust peak x%.2f (%.1f m/s)  low x%.2f  sd %.3f  gusts/min %.2f (set %.2f)  gusty %4.1f%%  light %4.1f%%  light hints/match %.1f" % [
					key, r["base"], r["mean"], r["peak"], r["peak"] * r["base"], r["low"], r["sd"], r["gusts"], r["expected_gusts"],
					r["gusty"], r["light"], r["hints"]])
				_check(absf(r["gusts"] - r["expected_gusts"]) <= r["expected_gusts"] * 0.3,
					"weather: %s: %.2f gusts a minute (set %.2f)" % [key, r["gusts"], r["expected_gusts"]])
				# A full gust rises over half its duration; a jump would be a large step in one frame.
				_check(r["step"] < 0.02, "weather: %s: gusts swell and fade, no jumps (largest step %.4f a frame)" % [key, r["step"]])
	for loc in ["rooftop", "field"]:
		var c: Dictionary = stats["%s/clear/off" % loc]
		var k: Dictionary = stats["%s/cloudy/off" % loc]
		var f: Dictionary = stats["%s/clear/season" % loc]
		_check(is_equal_approx(k["base"], c["base"] * ws.cloudy.wind_scale) and k["sd"] > c["sd"] * 1.2,
			"weather: %s: cloudy is %.0f%% stronger with more gust variation (sd %.3f vs %.3f)" % [loc,
				100.0 * (k["base"] / c["base"] - 1.0), k["sd"], c["sd"]])
		_check(f["base"] > c["base"] and f["peak"] > c["peak"],
			"weather: %s: kite season blows harder than out of season (%.2f vs %.2f m/s)" % [loc, f["base"], c["base"]])
		_check(c["gusty"] < 20.0 and k["gusty"] > c["gusty"],
			"weather: %s: the gust warning is up %.0f%% of a clear match, more when cloudy (%.0f%%)" % [loc, c["gusty"], k["gusty"]])

	# The direction drifts slowly (the drift rate), never past its limit, and the HUD's arrow follows it.
	var dw := Wind.new()
	dw.apply_settings(load("res://tuning/wind_field.tres"))
	dw.time = 0.0
	var d0 := dw.drift_deg()
	dw.time = 60.0
	var d1 := dw.drift_deg()
	dw.time = 3600.0
	var d2 := dw.drift_deg()
	var rate := dw.settings.direction_drift_rate
	_check(is_zero_approx(d0) and is_equal_approx(absf(d1), rate) and is_equal_approx(absf(d2), dw.settings.direction_drift_max),
		"weather: the heading drifts %.1f deg a minute, up to %.0f deg" % [absf(d1), absf(d2)])
	var max_turn := 0.0
	var prev_dir := Vector3.ZERO
	for i in 7200:
		dw.time = i / 60.0
		var dir := dw.direction()
		if i > 0:
			max_turn = maxf(max_turn, rad_to_deg(prev_dir.angle_to(dir)))
		prev_dir = dir
	_check(max_turn < 0.2, "weather: the heading turns smoothly (largest step %.3f deg a frame)" % max_turn)
	dw.free()

	# Thresholds: a held gust raises the gust warning after warn_after, and it goes warn_hold after.
	var tw := Wind.new()
	tw.apply_settings(load("res://tuning/wind_field.tres"))
	var tws := tw.settings.duplicate() as WindSettings
	tws.gust_strength = 0.0
	tws.gust_variation = 0.0
	tw.apply_settings(tws)
	var weather := Weather.new()
	weather._wind = tw
	weather.state = ws.clear
	var hints: Array[int] = [0]
	weather.light_hint.connect(func() -> void: hints[0] += 1)
	var step := func(seconds: float) -> void:
		var t := 0.0
		while t < seconds:
			tw.time += 1.0 / 60.0
			weather._physics_process(1.0 / 60.0)
			t += 1.0 / 60.0
	tw.gust_hold = 1.0
	tw.gust_hold_value = 1.0
	step.call(3.0)
	_check(not weather.gusty and not weather.light, "weather: a steady %.0f m/s: no warning" % weather.wind_speed())
	tw.gust_hold_value = ws.gusty_factor + 0.02
	step.call(ws.warn_after * 0.5)
	var early := weather.gusty
	step.call(ws.warn_after)
	_check(not early and weather.gusty, "weather: a gust past x%.2f raises the gust warning after %.1f s, not at once" % [ws.gusty_factor, ws.warn_after])
	tw.gust_hold_value = 1.0
	step.call(ws.warn_hold * 0.5)
	var held := weather.gusty
	step.call(ws.warn_hold)
	_check(held and not weather.gusty, "weather: the warning stays %.1f s after the gust, then goes" % ws.warn_hold)
	tw.gust_hold_value = (ws.strong_wind_speed + 0.3) / tw.base_speed()
	step.call(1.5)
	_check(weather.gusty, "weather: steady wind of %.1f m/s (over %.1f) also warns" % [weather.wind_speed(), ws.strong_wind_speed])
	tw.gust_hold_value = 1.0
	step.call(4.0)
	# The light-wind hint: once, again only after light_repeat_after more seconds of light wind.
	tw.gust_hold_value = (ws.light_wind_speed - 0.5) / tw.base_speed()
	step.call(2.0)
	_check(weather.light and hints[0] == 1, "weather: light wind (%.1f m/s) gives the hint once" % weather.wind_speed())
	step.call(ws.light_repeat_after - 4.0)
	_check(hints[0] == 1, "weather: no second hint within %.0f s of light wind" % ws.light_repeat_after)
	step.call(4.0)
	_check(hints[0] == 2, "weather: still light after %.0f s: the hint again" % ws.light_repeat_after)
	tw.gust_hold_value = 1.0
	step.call(4.0)
	tw.gust_hold_value = (ws.light_wind_speed - 0.5) / tw.base_speed()
	step.call(5.0)
	_check(not weather.light or hints[0] == 2, "weather: a new light spell doesn't repeat the hint at once (%d hints)" % hints[0])
	weather.free()
	tw.free()

	# Each state's look: cloudy is softer (less sun, softer shadows, more fog, more ambient).
	var base: LookSettings = load("res://tuning/look_field.tres")
	var clear := ws.clear.dress(base)
	var cloudy := ws.cloudy.dress(base)
	_check(cloudy.sun_energy < clear.sun_energy * 0.7 and cloudy.shadow_blur > clear.shadow_blur * 2.0
		and cloudy.fog_end < clear.fog_end and cloudy.cloud_amount > clear.cloud_amount and cloudy.ambient_energy > clear.ambient_energy,
		"weather: cloudy is softer: sun %.2f vs %.2f, shadow blur %.1f vs %.1f, fog to %.0f vs %.0f m, clouds %.2f vs %.2f" % [
			cloudy.sun_energy, clear.sun_energy, cloudy.shadow_blur, clear.shadow_blur, cloudy.fog_end, clear.fog_end,
			cloudy.cloud_amount, clear.cloud_amount])
	_check(base.sun_energy == (load("res://tuning/look_field.tres") as LookSettings).sun_energy,
		"weather: the location's own look file is never changed")

	# A match in each weather, and in kite season.
	for c: Array in [["clear", "", 1.0], ["cloudy", "", ws.cloudy.wind_scale], ["clear", "2026-12-20", ws.season_wind_scale]]:
		Game.flags["weather"] = c[0]
		Festivals.pretend(c[1])
		var m: Match = await _new_match("field", Game.Prep.NONE)
		var sky := m.location.get_node_or_null("SkyKites")
		_check(m.weather.state.id == c[0] and is_equal_approx(m.wind.speed_scale, c[2])
			and (sky != null) == (c[1] == ""),
			"weather: a %s match%s: wind x%.2f, %s" % [c[0], " in kite season" if c[1] != "" else "", m.wind.speed_scale,
				"a few far kites" if sky else "the festival's sky"])
		m.queue_free()
		await _frames(2)
	Festivals.pretend("2026-12-20")
	var story2: StoryMatch = await _new_story(1)
	_check(story2.weather.state.id == "clear" and is_equal_approx(story2.wind.speed_scale, 1.0),
		"weather: the story flies in clear weather on the rooftop's own wind, even in season")
	_end_story(story2)
	await _frames(2)
	Festivals.pretend("")

	# The HUD: the weather card, the gust plate clear of the scoreboard and the line card, and
	# the light-wind toast.
	Game.flags["weather"] = "cloudy"
	var hm: Match = await _new_match("rooftop", Game.Prep.NONE)
	Game.flags.erase("weather")
	var hud := hm.get_node("HUD") as Hud
	await _frames(5)
	_check(hud._weather_icon.texture == Hud.ICONS["cloud"], "weather: the HUD's weather card shows a cloud on a cloudy day")
	hm.wind.gust_hold = 1.0
	hm.wind.gust_hold_value = ws.gusty_factor + 0.1
	await _frames(90)
	var gust_rect := Rect2(hud._gust_plate.position, hud._gust_plate.size)
	var score_rect := (hud.top_panel as Control).get_global_rect()
	var card_rect := (hud.get_node("Root/PlayerPanel") as Control).get_global_rect()
	_check(hud._gust_plate.visible and hud._gust_plate.modulate.a > 0.9, "weather: in a gust the warning plate slides in")
	_check(not gust_rect.intersects(score_rect) and not gust_rect.intersects(card_rect),
		"weather: the gust plate (%s) covers neither the scoreboard nor the line card" % gust_rect)
	_check((hud._gust_plate.get_child(0).get_child(1).get_child(1) as Label).text == "Add or lengthen your tail.",
		"weather: it says 'Gusty wind. Add or lengthen your tail.'")
	hm.wind.gust_hold_value = (ws.light_wind_speed - 0.8) / hm.wind.base_speed()
	await _frames(int((ws.warn_hold + 1.5) * 60))
	var light_rect := Rect2(hud._light_toast.position, hud._light_toast.size)
	_check(hud._light_toast.visible and not hud._gust_plate.visible and hm.weather.light_hints == 1,
		"weather: in light wind the gust plate goes and the light-wind toast shows")
	_check(not light_rect.intersects(score_rect) and not light_rect.intersects(card_rect),
		"weather: the light-wind toast covers neither the scoreboard nor the line card")
	await _frames(int((ws.light_hint_seconds + 2.0) * 60))
	_check(not hud._light_toast.visible, "weather: the light-wind toast fades after %.0f s" % ws.light_hint_seconds)
	hm.queue_free()
	await _frames(2)

	# A whole match in each weather: the gear check, the launch, the fight, the result, the pack-up.
	for c: Array in [["clear", ""], ["cloudy", ""], ["clear", "2026-12-20"]]:
		await _weather_cycle(c[0], c[1])
	Festivals.pretend("")


## One whole match in `weather_id` (`date` pretends kite season): the five gear check ticks
## and START, then the AI flies both kites through a short fight, the result and the pack-up.
func _weather_cycle(weather_id: String, date: String) -> void:
	var label := weather_id + (" (festival season)" if date != "" else "")
	Game.flags["weather"] = weather_id
	Game.flags["match-seconds"] = "40"
	Festivals.pretend(date)
	Game.autopilot = false
	var m: Match = await _new_match("field", Game.Prep.GEAR)
	Game.flags.erase("weather")
	Game.flags.erase("match-seconds")
	var w := m.wind
	print("-- weather cycle: %s, base %.2f m/s, gusts x%.2f, %.2f gusts/min" % [label, w.base_speed(),
		1.0 + w.settings.gust_strength * w.gust_scale, w.settings.gust_frequency * w.frequency_scale])
	_check(m.phase == Match.Phase.PREP and m.prep == Match.Prep.GEAR, "weather cycle (%s): the gear check first" % label)
	for i in 6:
		Game.press_action("pull")
		await _frames(10)
	_check(m.phase == Match.Phase.LAUNCH and m.player.has_line(), "weather cycle (%s): five ticks and START: the launch" % label)
	# From here the AI flies the player's kite too.
	var input := m.player.get_node_or_null("PlayerInput")
	if input:
		input.queue_free()
	m._add_ai(m.player, m.rival)
	var dt := 1.0 / 60.0
	var t := 0.0
	var up := 0.0
	var peak_gust := 1.0
	var limit := m.settings.duration + m.settings.countdown + m.settings.launch_time_limit + 10.0
	var launch_took := -1.0
	while m.phase != Match.Phase.FINISHED and t < limit:
		await get_tree().physics_frame
		t += dt
		peak_gust = maxf(peak_gust, w.gust_factor())
		if launch_took < 0.0 and m.phase != Match.Phase.LAUNCH:
			launch_took = t
		if m.phase == Match.Phase.PLAYING and m.player.has_kite_in_air():
			up += dt
	print("  launch %.1f s, fight over at %.1f s, %d-%d, player's kite up %.0f s of the fight, gust peak x%.2f" % [
		launch_took, t, m.player_cuts, m.rival_cuts, up, peak_gust])
	_check(launch_took > 0.0 and launch_took < m.settings.launch_time_limit,
		"weather cycle (%s): both kites up in %.1f s" % [label, launch_took])
	_check(m.phase == Match.Phase.FINISHED, "weather cycle (%s): the match finishes" % label)
	var pack_t := 0.0
	while not m.all_packed and pack_t < 120.0:
		await get_tree().physics_frame
		pack_t += dt
	_check(m.all_packed, "weather cycle (%s): both kites land and pack away (%.0f s)" % [label, pack_t])
	m.queue_free()
	await _frames(2)



# ---------------------------------------------------------------- chase

## Follows one chase to its end: the stages it went through, the runner's top speed, where
## the kite came down, whether it was still there past the debris lifetime, and the timings.
func _follow_chase(m: Match, f: Flyer, limit := 80.0) -> Dictionary:
	var chase := m.chase_of(f)
	var out := {"stages": [], "top_speed": 0.0, "street_speed": 0.0, "kite_alive_late": false,
		"time": 0.0, "landed_at": Vector3.INF, "riding": false, "recovered": -1.0, "jumps": 0,
		"kite": chase.kite if chase else null, "spot": chase.spot if chase else Vector3.ZERO,
		"kite_lived": true}
	if chase == null:
		return out
	(out["stages"] as Array).append(chase.stage)
	var on_stage := func(c: KiteChase, st: KiteChase.Stage) -> void:
		(out["stages"] as Array).append(st)
		out["recovered"] = c.recovered_in
		out["jumps"] = c.jumps
		out["caught"] = c.caught
	chase.stage_changed.connect(on_stage)
	var dt := 1.0 / 60.0
	var t := 0.0
	var last := f.global_position
	var lifetime := f.kite_settings.free_lifetime
	var kite: Kite = out["kite"]
	while is_instance_valid(chase) and chase.stage != KiteChase.Stage.DONE and t < limit:
		await get_tree().physics_frame
		t += dt
		if not is_instance_valid(chase) or chase.stage == KiteChase.Stage.DONE:
			break
		if chase.stage == KiteChase.Stage.RUN:
			var v := Vector2(f.global_position.x - last.x, f.global_position.z - last.z).length() / dt
			if v < 30.0:  # not a jump through a door
				out["top_speed"] = maxf(out["top_speed"], v)
				if chase.can_ride():
					out["street_speed"] = maxf(out["street_speed"], v)
		out["riding"] = out["riding"] or chase.riding
		if chase.landed and out["landed_at"] == Vector3.INF and is_instance_valid(kite):
			out["landed_at"] = kite.global_position
		if not is_instance_valid(kite) or kite.is_queued_for_deletion():
			out["kite_lived"] = false
		elif t > lifetime + 0.5:
			out["kite_alive_late"] = true
		last = f.global_position
	out["time"] = t
	return out


func _stage_names(stages: Array) -> String:
	var names: Array[String] = []
	for st: int in stages:
		names.append(KiteChase.Stage.keys()[st])
	return " > ".join(names)


func test_chase() -> void:
	var cs: ChaseSettings = load("res://tuning/chase.tres")
	Game.autopilot = true
	print("-- chase: single player, rooftop and field (the AI flies; --chase lets the player's flyer chase)")
	var run_times := {}
	for id in ["rooftop", "field"]:
		Game.flags["chase"] = "true"
		var m: Match = await _new_match(id, Game.Prep.NONE)
		var home := m.player.global_position
		await _wait_for(func() -> bool: return m.phase == Match.Phase.PLAYING, 60.0)
		await _frames(120)
		_check(m.player.has_kite_in_air(), "chase (%s): the player's kite is up in the fight" % id)
		m.cuts.debug_cut(m.player, m.rival)
		var chase := m.chase_of(m.player)
		_check(chase != null and not m.respawn_at.has(m.player),
			"chase (%s): a cut line starts a chase instead of the respawn" % id)
		if chase == null:
			m.queue_free()
			await _frames(2)
			continue
		var spots := m.location.landing_points()
		_check(spots.has(chase.spot), "chase (%s): the kite heads for one of the location's landing spots %s" % [id, chase.spot])
		var r := await _follow_chase(m, m.player)
		run_times[id] = r["recovered"]
		var stages: Array = r["stages"]
		print("  %s: %s in %.1f s, recovered at %.1f s, top speed %.1f m/s, landed at %s" % [id,
			_stage_names(stages), r["time"], r["recovered"], r["top_speed"], r["landed_at"]])
		var want: Array = [KiteChase.Stage.WATCH, KiteChase.Stage.RUN]
		if id == "rooftop":
			want.append_array([KiteChase.Stage.DOOR, KiteChase.Stage.RUN])
		want.append_array([KiteChase.Stage.RECOVER, KiteChase.Stage.RETURN, KiteChase.Stage.DONE])
		var seen := stages.filter(func(st: int) -> bool: return st != KiteChase.Stage.WAIT)
		_check(seen == want,
			"chase (%s): watch, run%s, recover, back (%s)" % [id, ", door, run" if id == "rooftop" else "", _stage_names(stages)])
		var landed: Vector3 = r["landed_at"]
		_check(landed.is_finite() and landed.distance_to(r["spot"] + Vector3.UP * KiteChase.LIE_HEIGHT) < 0.05,
			"chase (%s): the kite comes down on its spot" % id)
		if id == "rooftop":
			_check(landed.x > 10.0 and landed.x < 14.0 and landed.z < -15.0 and landed.z > -60.0 and absf(landed.y) < 0.2,
				"chase (rooftop): it lands in the street (x 10-14, z -15 to -60)")
		_check(r["kite_lived"] and is_instance_valid(r["kite"]), "chase (%s): the chased kite stays (it is not debris)" % id)
		_check(r["top_speed"] <= cs.run_speed + 0.05 and r["top_speed"] > cs.run_speed * 0.9 and not r["riding"],
			"chase (%s): runs at the chase speed, %.2f m/s (no bike held)" % [id, r["top_speed"]])
		_check(m.chase_of(m.player) == null and m.player.global_position.distance_to(home) < 0.05,
			"chase (%s): back at the spot afterwards" % id)
		_check(m.player.kite_state == Flyer.KiteState.GROUNDED and m.player.kite == r["kite"] and m.player.has_line(),
			"chase (%s): the recovered kite is down at the feet with the line tied, for the launch again" % id)
		_check(absf(m.best_recovery(m.player) - float(r["recovered"])) < 0.001 and m.best_recovery(m.player) > 0.0,
			"chase (%s): the recovery time is kept for the match (%.1f s)" % [id, m.best_recovery(m.player)])
		var up := await _wait_for(func() -> bool: return m.player.has_kite_in_air(), 25.0)
		_check(up, "chase (%s): the recovered kite goes up again" % id)
		# The AI keeps its respawn.
		await _wait_for(func() -> bool: return m.rival.has_kite_in_air(), 20.0)
		m.cuts.debug_cut(m.rival, m.player)
		_check(m.chase_of(m.rival) == null and m.respawn_at.has(m.rival), "chase (%s): the AI rival gets its respawn, no chase" % id)
		m.queue_free()
		await _frames(2)

	print("-- chase: a slow chase outlasts the debris lifetime")
	Game.flags["chase"] = "true"
	var ms: Match = await _new_match("rooftop", Game.Prep.NONE)
	var slow := cs.duplicate() as ChaseSettings
	slow.run_speed = 2.4
	ms.chase_settings = slow
	await _wait_for(func() -> bool: return ms.phase == Match.Phase.PLAYING, 60.0)
	await _frames(120)
	ms.cuts.debug_cut(ms.player, ms.rival)
	var rs := await _follow_chase(ms, ms.player)
	print("  slow run: %s in %.1f s" % [_stage_names(rs["stages"]), rs["time"]])
	_check(rs["time"] > ms.player.kite_settings.free_lifetime + 1.0 and rs["kite_alive_late"] and rs["kite_lived"],
		"chase: the chased kite is still there after the debris lifetime (%.0f s), and comes back" % ms.player.kite_settings.free_lifetime)
	_check(rs["jumps"] >= 2, "chase: through the street door and back to the spot (two cuts of the view)")
	ms.queue_free()
	await _frames(2)

	print("-- chase: the bike")
	Game.flags["chase"] = "bike"
	var mb: Match = await _new_match("rooftop", Game.Prep.NONE)
	await _wait_for(func() -> bool: return mb.phase == Match.Phase.PLAYING, 60.0)
	await _frames(120)
	mb.cuts.debug_cut(mb.player, mb.rival)
	var rb := await _follow_chase(mb, mb.player)
	print("  rooftop on the bike: %s in %.1f s, recovered at %.1f s, street speed %.1f m/s, caught %s" % [
		_stage_names(rb["stages"]), rb["time"], rb["recovered"], rb["street_speed"], rb.get("caught", false)])
	_check(rb["riding"] and absf(float(rb["street_speed"]) - cs.bike_speed) < 0.1,
		"chase: holding bike rides it in the street at the bike speed (%.2f m/s)" % rb["street_speed"])
	_check(float(rb["recovered"]) > 0.0 and float(rb["recovered"]) < float(run_times.get("rooftop", 0.0)) - 1.0,
		"chase: the bike gets the kite back sooner than running (%.1f s against %.1f s)" % [rb["recovered"], run_times.get("rooftop", 0.0)])
	mb.queue_free()
	await _frames(2)

	print("-- chase: the match ends while the player is away")
	Game.flags["chase"] = "true"
	var me: Match = await _new_match("rooftop", Game.Prep.NONE)
	var home_e := me.player.global_position
	await _wait_for(func() -> bool: return me.phase == Match.Phase.PLAYING, 60.0)
	await _frames(120)
	me.cuts.debug_cut(me.player, me.rival)
	var ce := me.chase_of(me.player)
	await _wait_for(func() -> bool: return is_instance_valid(ce) and ce.stage == KiteChase.Stage.RUN and ce.can_ride(), 20.0)
	me._finish()
	_check(me.chase_of(me.player) == null and me.player.global_position.distance_to(home_e) < 0.05,
		"chase: the end of the match brings the runner back to the spot")
	var packed := await _wait_for(func() -> bool: return me.all_packed, 60.0)
	_check(packed, "chase: and both flyers still pack up")
	me.queue_free()
	await _frames(2)

	print("-- chase: the keys (bike and pull) with nobody else flying the player's kite")
	Game.autopilot = false
	var mk: Match = await _new_match("field", Game.Prep.NONE)
	_check(mk.can_chase(mk.player) and not mk.can_chase(mk.rival), "chase: the player chases, the AI doesn't")
	Game.flags.erase("chase")
	_check(mk.can_chase(mk.player), "chase: a player at the keys chases without the dev flag")
	mk.player.get_node("PlayerInput").queue_free()
	mk._add_ai(mk.player, mk.rival)
	await _wait_for(func() -> bool: return mk.phase == Match.Phase.PLAYING, 60.0)
	await _frames(120)
	mk.player.get_node("AIPilot").queue_free()
	var keys := mk._add_input(mk.player, "")
	await _frames(1)
	mk.cuts.debug_cut(mk.player, mk.rival)
	var ck := mk.chase_of(mk.player)
	_check(ck != null and not ck.auto, "chase: the player at the keys gets a chase they drive")
	await _wait_for(func() -> bool: return ck.stage == KiteChase.Stage.RUN, 5.0)
	_hold("bike", 1.0)
	await _frames(40)
	_check(mk.player.want_bike and ck.riding and mk.player.travel == Flyer.Travel.RIDE and mk.player.bike != null,
		"chase: holding the bike key rides the bike on open ground")
	_hold("bike", 0.0)
	await _frames(30)
	_check(not ck.riding and mk.player.travel == Flyer.Travel.RUN and mk.player.bike == null, "chase: letting go runs again")
	await _wait_for(func() -> bool: return ck.stage == KiteChase.Stage.RECOVER, 30.0)
	await _frames(60)
	_check(ck.stage == KiteChase.Stage.RECOVER and ck.progress == 0.0, "chase: the recovery waits for pull")
	_hold("pull", 1.0)
	await _frames(int(cs.recovery_time * 60.0 * 0.5))
	var half := ck.progress
	_hold("pull", 0.0)
	await _frames(20)
	_check(half > 0.4 and half < 0.6 and absf(ck.progress - half) < 0.02,
		"chase: holding pull works through the recovery (%.2f after half the time) and letting go pauses it" % half)
	_check(ck.recovery_step() == 1 and mk.player.kite_state == Flyer.KiteState.CARRIED,
		"chase: past the reel-in the kite is in the hand, being packed")
	_hold("pull", 1.0)
	var back := await _wait_for(func() -> bool: return mk.chase_of(mk.player) == null, 10.0)
	_hold("pull", 0.0)
	_check(back and mk.player.kite_state == Flyer.KiteState.GROUNDED, "chase: finishing the recovery takes the player back for the launch")
	keys.queue_free()
	mk.queue_free()
	await _frames(2)

	print("-- chase: two players, each with their own marker")
	Game.autopilot = true
	Game.flags["chase"] = "true"
	var ml: LocalMatch = await _new_local_match("rooftop", Game.Prep.NONE)
	await _wait_for(func() -> bool: return ml.phase == Match.Phase.PLAYING, 60.0)
	await _frames(120)
	ml.cuts.debug_cut(ml.player, ml.rival)
	await _wait_for(func() -> bool: return ml.rival.has_kite_in_air() and not ml.cuts.is_engaged(ml.rival), 5.0)
	await _frames(30)
	if ml.phase == Match.Phase.PLAYING and ml.rival.has_kite_in_air():
		ml.cuts.debug_cut(ml.rival, ml.player)
	var c1 := ml.chase_of(ml.player)
	var c2 := ml.chase_of(ml.rival)
	_check(c1 != null and c2 != null and c1 != c2, "chase (two players): both players chase their own kite")
	if c1 and c2:
		_check(c1.spot.distance_to(c2.spot) > 1.0, "chase (two players): the kites come down on different spots")
		_check(not c1.wipes and not c2.wipes, "chase (two players): no screen wipes (the screen is shared)")
		var hud := ml.get_node("HUD/Root/ChaseHud") as ChaseHud
		await _wait_for(func() -> bool: return c1.stage == KiteChase.Stage.RUN and c2.stage == KiteChase.Stage.RUN, 5.0)
		await _frames(2)
		_check(hud != null and hud._marks.size() == 2 and hud._marks[0]["color"] != hud._marks[1]["color"]
			and hud._marks[0]["name"] == "P1" and hud._marks[1]["name"] == "P2",
			"chase (two players): two markers, one per player in their own colour")
		var r1 := await _follow_chase(ml, ml.player)
		_check(r1["stages"].has(KiteChase.Stage.RECOVER) and ml.chase_of(ml.player) == null,
			"chase (two players): player 1's chase ends back at the spot (%s)" % _stage_names(r1["stages"]))
		var both := await _wait_for(func() -> bool: return ml.chase_of(ml.rival) == null, 30.0)
		_check(both and ml.rival.global_position.distance_to(ml.location.rival_spot.global_position) < 0.05,
			"chase (two players): so does player 2's, from their own roof")
	ml.queue_free()
	await _frames(2)
	Game.flags.erase("chase")


# ---------------------------------------------------------------- kite workshop

func test_workshop() -> void:
	var w: WorkshopCatalog = PlayerRecord.WORKSHOP
	var kites: KiteCatalog = Profile.KITES
	var classic := kites.starter()
	var ts: TailSettings = load("res://tuning/tails.tres")

	# Every frame: inside -10..+10 percent, and one strength and one weakness of the same size
	# (the first is the standard frame: no change). Tails have physics, not percent changes.
	var frames := w.frames
	_check(not frames.is_empty() and frames[0].effect() == Vector3i.ZERO,
		"workshop: the first frame (%s) changes nothing" % frames[0].display_name)
	for i in range(1, frames.size()):
		var p: WorkshopPart = frames[i]
		var g := WorkshopCatalog.goodness(p.effect())
		var ups := 0
		var downs := 0
		var in_range := true
		for a in 3:
			ups += 1 if g[a] > 0 else 0
			downs += 1 if g[a] < 0 else 0
			in_range = in_range and absi(p.effect()[a]) <= 10
		_check(ups == 1 and downs == 1 and g.x + g.y + g.z == 0 and in_range,
			"workshop: frame %s has one strength and one weakness, within 10%% (%s)" % [p.display_name,
				WorkshopCatalog.effect_text(p.effect())])
	var no_pct := true
	for t in w.tails:
		no_pct = no_pct and t.effect() == Vector3i.ZERO
	_check(w.tails.size() == 5 and w.tails[0].tail == WorkshopPart.Tail.MATCHED and no_pct,
		"workshop: five tails, the first matched to the wind; tails carry no percent changes (their physics do it)")

	# Exhaustive over frames and papers: paper never changes handling; no frame is better than the
	# baseline on all three values, and none beats another on all three.
	var builds := w.all_builds()
	var paper_free := true
	for b in builds:
		for p in ["", "1", "2"]:
			var with_paper := b.duplicate()
			with_paper["paper"] = p
			paper_free = paper_free and w.effect(with_paper, classic) == w.effect(b, classic)
	_check(builds.size() == w.frames.size() and paper_free,
		"workshop: %d frame builds (x 3 papers): paper is looks only" % builds.size())
	var better_than_base := []
	var dominated := []
	print("  frame                weight  wind  cut")
	for a in builds:
		var ga := WorkshopCatalog.goodness(w.effect(a))
		var ea := w.effect(a)
		print("  %-20s %+5d %+5d %+5d" % [w.frame(a["frame"]).display_name, ea.x, ea.y, ea.z])
		if ga.x >= 0 and ga.y >= 0 and ga.z >= 0 and ga != Vector3i.ZERO:
			better_than_base.append(a)
		for b in builds:
			var gb := WorkshopCatalog.goodness(w.effect(b))
			if ga != gb and ga.x >= gb.x and ga.y >= gb.y and ga.z >= gb.z:
				dominated.append([a, b])
	_check(better_than_base.is_empty(), "workshop: no frame is better than the standard on all three values")
	_check(dominated.is_empty(), "workshop: no frame beats another on all three values (%d pairs checked)" % (builds.size() * builds.size()))

	# A tail's effect line: heavier and slower to turn the more tail there is.
	var e1 := WorkshopCatalog.tail_effect(classic, KiteTail.make(KiteTail.Style.RIBBONS, 1, 1.5))
	var e2 := WorkshopCatalog.tail_effect(classic, KiteTail.make(KiteTail.Style.RIBBONS, 2, 2.5))
	var e3 := WorkshopCatalog.tail_effect(classic, KiteTail.flap_only())
	_check(e1.x > 0 and e1.y < 0 and e2.x > e1.x and e2.y < e1.y and e3 == Vector3i.ZERO and e1.z == 0,
		"workshop: tails weigh and slow the turns, more with more tail (one 1.5 m ribbon %s, two 2.5 m %s, the flap none)" % [
			WorkshopCatalog.effect_text(e1), WorkshopCatalog.effect_text(e2)])

	# The kite that flies: the shop kite's own values scaled; the shop kite is untouched.
	var heavy := {"frame": "cane", "tail": "bow_chain", "tail_count": 4, "paper": "2"}
	_check(w.apply(classic, WorkshopCatalog.STANDARD) == classic, "workshop: the standard build is the shop kite itself")
	var k := w.apply(classic, heavy)
	var base := classic.kite_settings
	var fe := w.frame("cane").effect()
	_check(k != classic and k.id == classic.id and k.kite_settings != base
		and is_equal_approx(k.kite_settings.mass, base.mass * (1.0 + fe.x / 100.0))
		and is_equal_approx(k.kite_settings.inertia, base.inertia * (1.0 + fe.x / 100.0))
		and is_equal_approx(k.kite_settings.lift_slope, base.lift_slope * (1.0 + fe.y / 100.0))
		and is_equal_approx(k.kite_settings.steer_rate_slack_deg, base.steer_rate_slack_deg * (1.0 + fe.y / 100.0))
		and is_equal_approx(k.cut_scale, 1.0 + fe.z / 100.0),
		"workshop: Cane Bow: mass %.3f -> %.3f kg, lift slope %.2f -> %.2f, cut x%.2f" % [base.mass,
			k.kite_settings.mass, base.lift_slope, k.kite_settings.lift_slope, k.cut_scale])
	_check(is_equal_approx(base.mass, (load("res://tuning/kite.tres") as KiteSettings).mass) and classic.cut_scale == 1.0
		and classic.variant_index == 0 and classic.tail_choice == null,
		"workshop: the shop kite's own values are left alone")
	_check(k.variant_index == 2 and k.body_color == classic.variants[2].body_color and k.tail_choice != null
		and k.tail_choice.style == KiteTail.Style.BOW_CHAIN and k.tail_choice.count == 4
		and k.stick_width == w.frame("cane").stick_width and k.assembly == w.frame("cane").assembly,
		"workshop: the colourway, the tail (a chain of %d bows), the frame and its gear check line come with it" % (k.tail_choice.count if k.tail_choice else 0))
	var sharp := w.apply(classic, {"frame": "double", "tail": "matched"})
	_check(is_equal_approx(sharp.cut_scale, 1.08) and sharp.cut_strength > classic.cut_strength
		and sharp.wind_response < classic.wind_response and sharp.weight == classic.weight and sharp.tail_choice == null,
		"workshop: Double Spine: cut x%.2f, the card's cut bar up and wind bar down, the tail still matched" % sharp.cut_scale)
	# Each kite fits a tail to its own ranges.
	var twin := kites.find("twin_eyes")
	var hawk := kites.find("night_hawk")
	var green := kites.find("green_corners")
	var long := {"frame": "", "tail": "ribbons", "tail_count": 2, "tail_length": 3.0}
	var bows := {"frame": "", "tail": "bow_chain", "tail_count": 7}
	var t_twin := w.tail_of(long, twin)
	var t_hawk := w.tail_of(long, hawk)
	var t_green := w.tail_of(long, green)
	var t_classic_bows := w.tail_of(bows, classic)
	_check(t_twin.count == 2 and is_equal_approx(t_twin.length, 2.0) and t_hawk.count == 1 and is_equal_approx(t_hawk.length, 1.5)
		and t_green.count == 2 and is_equal_approx(t_green.length, 3.0) and t_classic_bows.count == 5
		and w.tail_of(bows, twin) == null and not w.tail_open("bow_chain", hawk) and w.tail_open("none", hawk)
		and not w.tail_open("none", classic),
		"workshop: tails are fitted to each kite (Twin Eyes 2 x 2.0 m, Night Hawk 1 x 1.5 m, Green Corners 2 x 3.0 m, the Classic's bows 5; no bow chain on the Twin Eyes or Night Hawk; only the Night Hawk may fly with no tail)")
	var festival_kite: KiteType = null
	for fk in kites.kites:
		if fk.festival != "":
			festival_kite = fk
			break
	var fb := w.apply(festival_kite, heavy)
	_check(is_equal_approx(fb.kite_settings.mass, festival_kite.kite_settings.mass * (1.0 + fe.x / 100.0)),
		"workshop: the same percentages on every kite (%s: %.3f -> %.3f kg)" % [festival_kite.display_name,
			festival_kite.kite_settings.mass, fb.kite_settings.mass])

	# The line: the kite's cut strength times the spool's sharpness, whichever is set first.
	var f := FLYER_SCENE.instantiate() as Flyer
	f.kite_cut_scale = 1.08
	f.spool_type = Profile.SPOOLS.find("glass")
	var one := f.sharpness_scale
	f.spool_type = null
	f.spool_type = Profile.SPOOLS.find("glass")
	f.kite_cut_scale = 1.08
	_check(is_equal_approx(one, 1.25 * 1.08) and is_equal_approx(f.sharpness_scale, one),
		"workshop: a glass spool on a +8%% kite: sharpness x%.2f" % one)
	f.free()

	# The save: under the "workshop" key; unknown parts go back to standard; an old save's
	# "flap" (the old standard) and kite-named papers become the standard.
	var rec := PlayerRecord.new()
	rec.set_workshop({"frame": "thin", "tail": "flap", "paper": "night_hawk"})
	_check(rec.workshop == WorkshopCatalog.STANDARD.merged({"frame": "thin", "tail": "matched"}, true),
		"workshop: an old save's flap and kite-named paper are the standard tail and own colours (%s)" % str(rec.workshop))
	rec.set_workshop({"frame": "double", "tail": "ribbons", "tail_count": 2, "tail_length": 2.0, "paper": "1"})
	var cfg := ConfigFile.new()
	rec.save_to(cfg, "player1")
	var back := PlayerRecord.new()
	back.load_from(cfg, "player1")
	var bt := back.built_kite().tail_choice
	_check(cfg.has_section_key("player1", "workshop") and back.workshop == rec.workshop
		and bt != null and bt.style == KiteTail.Style.RIBBONS and bt.count == 2 and is_equal_approx(bt.length, 2.0)
		and back.built_kite().variant_index == 1,
		"workshop: saved and loaded under the 'workshop' key: %s" % str(back.workshop))
	var old := ConfigFile.new()
	old.set_value("player1", "xp", 10)
	back.load_from(old, "player1")
	_check(back.workshop == WorkshopCatalog.STANDARD and back.built_kite() == back.selected_kite(),
		"workshop: an older save has the standard build")
	cfg.set_value("player1", "workshop", {"frame": "gold_plated", "tail": "ribbons", "tail_count": "two", "paper": ""})
	back.load_from(cfg, "player1")
	var bt2 := back.built_kite().tail_choice
	_check(w.clean(back.workshop)["frame"] == "standard" and bt2 != null and bt2.style == KiteTail.Style.RIBBONS and bt2.count == 1,
		"workshop: an unknown frame flies as the standard one, a broken count as the tail's own")
	rec.reset()
	_check(rec.workshop == WorkshopCatalog.STANDARD, "workshop: a reset clears the build")

	# A match: the player's kite flies with the build, the AI's doesn't.
	Game.flags["workshop"] = "double,bow_chain"
	var m := await _new_match("field", Game.Prep.NONE)
	await _frames(30)
	var pk := m.player.kite_settings
	_check(is_equal_approx(pk.lift_slope, base.lift_slope * 0.92) and is_equal_approx(m.player.sharpness_scale, 1.08)
		and m.player.tail and m.player.tail.style == KiteTail.Style.BOW_CHAIN and is_equal_approx(m.rival.sharpness_scale, 1.0),
		"workshop: in a match the player's kite has the build (lift x0.92, line sharpness x%.2f, %s), the AI's not" % [
			m.player.sharpness_scale, m.player.tail.describe() if m.player.tail else "no tail"])
	var pkite := m.player.kite
	_check(pkite != null and is_equal_approx(pkite.mass, pk.mass + m.player.tail.mass(ts)) and pkite.tail_strength() > 0.8,
		"workshop: the kite in the match carries its bow chain (mass %.3f kg, strength %.2f)" % [
			pkite.mass if pkite else 0.0, pkite.tail_strength() if pkite else 0.0])
	m.queue_free()
	await _frames(2)
	Game.flags.erase("workshop")

	# The profile's build is what a match flies; online flies the shop kite.
	var me := Profile.player(0)
	me.xp = 0
	me.kite_id = classic.id
	Profile.set_workshop({"frame": "thin", "tail": "bow_chain"})
	var flown := Game.player_kite(0)
	_check(flown.built["frame"] == "thin" and flown.built["tail"] == "bow_chain" and flown.tail_choice != null
		and Game.player_kite(0, false) == classic,
		"workshop: Game.player_kite gives the built kite; online (with_build false) the shop kite")
	Profile.set_workshop(WorkshopCatalog.STANDARD)

	# The shop: the Workshop tab, the effect line with its arrows, the tail's size, saving.
	var shop := (load("res://src/ui/kite_select.tscn") as PackedScene).instantiate()
	add_child(shop)
	await get_tree().process_frame
	(shop.get_node("%WorkshopTab") as Button).pressed.emit()
	await get_tree().process_frame
	var panel: WorkshopPanel = shop._workshop
	var use := shop.get_node("%UseButton") as Button
	_check(panel.visible and not (shop.get_node("%Scroll") as Control).visible and use.disabled and use.text == "BUILD SAVED",
		"workshop: the tab shows the rows in place of the cards; nothing to save yet")
	panel.choose("frame", "thin")
	await get_tree().process_frame
	var fx_thin := UiFx.fx_of(panel.button("frame", "thin"))
	var fx_std := UiFx.fx_of(panel.button("frame", "standard"))
	_check(fx_thin != null and fx_thin.is_selected() and fx_thin.sweeping() and not fx_std.is_selected()
		and panel.button("frame", "thin").scale.x > 1.0,
		"workshop (UI): the chosen frame pops and a light sweeps across it; the old one lets go")
	var line: String = shop.effect_text()
	var kinds := []
	var arrows := []
	for item in shop._effect.get_children():
		for c in item.get_children():
			if c is Label:
				kinds.append(String(c.theme_type_variation))
			elif c is EffectArrow:
				arrows.append([c.direction, c.better])
	_check(line == "Weight -8%, Cut strength -8%",
		"workshop: the effect line before saving: '%s'" % line)
	_check(kinds == ["BetterLabel", "WorseLabel"] and arrows == [[-1, true], [-1, false]],
		"workshop: a green arrow for lighter, a red one for less cut (%s)" % str(arrows))
	panel.choose("tail", "ribbons")
	await get_tree().process_frame
	var size_row := panel.get_node("TailSizeRow") as Control
	_check(size_row.visible and panel.button("size", "count_2") != null and panel.button("size", "length_2.5") != null
		and panel.button("size", "length_3.0") == null and panel.build["tail_count"] == 1,
		"workshop: ribbons show their size row inside the Classic's range (1-2 ribbons, 1.0-2.5 m)")
	panel.button("size", "count_2").pressed.emit()
	panel.button("size", "length_2.0").pressed.emit()
	await get_tree().process_frame
	var big := shop.get_node("%BigPreview") as KitePreview
	_check(big.kite.tail_choice != null and big.kite.tail_choice.count == 2 and is_equal_approx(big.kite.tail_choice.length, 2.0)
		and not use.disabled and use.text == "SAVE BUILD" and "two 2.0 m ribbons" in String(panel._about["tail"].text)
		and panel.button("frame", "thin").theme_type_variation == &"ChoiceButtonSelected",
		"workshop: the preview wears two 2.0 m ribbons; Save is on ('%s')" % panel._about["tail"].text)
	_check("Wind response -" in String(shop.effect_text()), "workshop: the ribbons slow the turns on the effect line: '%s'" % shop.effect_text())
	var paper_buttons := (panel.get_node("PaperRow") as Control).get_child_count()
	panel.choose("paper", "1")
	await get_tree().process_frame
	_check(paper_buttons == 3 and big.kite.variant_index == 1 and big.kite.variant().display_name == classic.variants[1].display_name,
		"workshop: the paper row is the kite's three colourways ('%s' picked)" % big.kite.variant().display_name)
	use.pressed.emit()
	await get_tree().process_frame
	var saved := Profile.player(0).workshop
	_check(saved["frame"] == "thin" and saved["tail"] == "ribbons" and saved["tail_count"] == 2
		and is_equal_approx(float(saved["tail_length"]), 2.0) and saved["paper"] == "1" and use.disabled and use.text == "BUILD SAVED",
		"workshop: Save keeps it in the profile: %s" % str(saved))
	panel.reset()
	await get_tree().process_frame
	_check(shop.effect_text() == "" and panel.build == w.clean(WorkshopCatalog.STANDARD),
		"workshop: Standard build puts everything back (no change)")
	(shop.get_node("%KitesTab") as Button).pressed.emit()
	await get_tree().process_frame
	_check(not panel.visible and (shop.get_node("%Scroll") as Control).visible and not shop._effect.visible,
		"workshop: the Kites tab hides it again")
	var grid_col := shop.get_node("%Scroll").get_parent() as Control
	_check(grid_col.modulate.a < 1.0, "workshop (UI): the new tab settles in (alpha %.2f)" % grid_col.modulate.a)
	Profile.player(0).xp = 100000  # every kite open, so another card can be picked
	shop._show_tab(shop.Tab.KITES)
	await get_tree().process_frame
	await get_tree().process_frame
	var cards: Array[KiteCard] = shop._cards
	var other: KiteCard = null
	for c in cards:
		if c.unlocked and c != shop._selected:
			other = c
	if other:
		await get_tree().process_frame
		shop._select(other, true)
		await get_tree().process_frame
		_check(UiFx.fx_of(other).sweeping() and UiFx.fx_of(other).is_selected(),
			"workshop (UI): picking a kite card sweeps a light across it (%s)" % other.kite.display_name)
	else:
		_fail("workshop (UI): no second kite card to pick")
	Profile.player(0).xp = 0
	shop.queue_free()
	Profile.set_workshop(WorkshopCatalog.STANDARD)
	await get_tree().process_frame


# ---------------------------------------------------------------- the six kites

## The six regular kites (docs/handling-table.md, docs/tail-table.md): their own handling, card
## bars that follow it, three colourways each, their models, the tails and what they do in
## flight, the message after the launch, and each one flying in both places.
func test_kites() -> void:
	var kites: KiteCatalog = Profile.KITES
	var ts: TailSettings = load("res://tuning/tails.tres")
	var six := kites.regular()
	var ids := []
	for k in six:
		ids.append(k.id)
	_check(ids == ["classic", "twin_eyes", "four_colours", "green_corners", "festival_star", "night_hawk"],
		"kites: the six regular kites in shop order %s" % str(ids))

	# Handling: each has its own file, and no two fly alike.
	var keys := ["width", "height", "sail_area", "mass", "inertia", "launch_wind_offset", "overspeed_start",
		"trim_angle_deg", "steer_rate_taut_deg", "steer_rate_slack_deg", "roll_response", "self_right",
		"idle_spin_deg", "cut_scale"]
	var files := {}
	print("  kite             " + "  ".join(keys.map(func(n: String) -> String: return n.left(6))))
	for k in six:
		var s := k.kite_settings
		files[s.resource_path] = true
		var row := ""
		for n: String in keys:
			row += "%7.3f " % float(s.get(n))
		print("  %-16s %s" % [k.id, row])
	_check(files.size() == 6 and files.has("res://tuning/kite.tres")
		and files.has("res://tuning/kite_night_hawk.tres"), "kites: each has its own handling file (the Classic's is tuning/kite.tres)")
	var alike := []
	for i in six.size():
		for j in range(i + 1, six.size()):
			var differ := 0
			for n: String in keys:
				if not is_equal_approx(float(six[i].kite_settings.get(n)), float(six[j].kite_settings.get(n))):
					differ += 1
			if differ < 4:
				alike.append([six[i].id, six[j].id, differ])
	_check(alike.is_empty(), "kites: every pair differs in at least four handling values %s" % str(alike))
	var c := kites.find("classic").kite_settings
	var hawk := kites.find("night_hawk").kite_settings
	var green := kites.find("green_corners").kite_settings
	var twin := kites.find("twin_eyes").kite_settings
	_check(is_equal_approx(c.width, 1.5) and is_equal_approx(c.height, 1.55) and is_equal_approx(c.cut_scale, 1.0)
		and is_equal_approx(hawk.width, 1.3) and is_equal_approx(hawk.cut_scale, 1.3) and hawk.steer_rate_slack_deg == 400.0
		and is_equal_approx(green.width, 1.7) and green.mass > c.mass and green.launch_wind_offset > 0.0
		and twin.mass < c.mass and twin.launch_wind_offset < 0.0 and twin.cut_scale < 1.0,
		"kites: the table's numbers: real sizes (Classic 1.50 x 1.55 m), the Night Hawk quickest and sharpest, Green Corners heaviest, Twin Eyes lightest")
	var scaled := true
	for k in six:
		scaled = scaled and is_equal_approx(k.kite_settings.visual_scale, c.visual_scale)
	_check(scaled and c.visual_scale > 1.0, "kites: all drawn %.1fx in flight, the physics at real size" % c.visual_scale)

	# The card bars follow the physics (the formulas in docs/handling-table.md).
	var bars_ok := true
	for k in six:
		var s := k.kite_settings
		var weight := 0.45 + 0.55 * (s.mass / 0.25 - 1.0)
		var wind := 0.60 + (s.steer_rate_slack_deg / 320.0 - 1.0)
		var cut := 0.50 + 1.2 * (s.cut_scale - 1.0)
		var ok := absf(k.weight - weight) < 0.011 and absf(k.wind_response - wind) < 0.011 and absf(k.cut_strength - cut) < 0.011
		if not ok:
			print("  %s bars %.2f %.2f %.2f, formulas %.2f %.2f %.2f" % [k.id, k.weight, k.wind_response, k.cut_strength, weight, wind, cut])
		bars_ok = bars_ok and ok
	var by := func(stat: String) -> Array:
		var sorted := six.duplicate()
		sorted.sort_custom(func(a: KiteType, b: KiteType) -> bool: return float(a.get(stat)) < float(b.get(stat)))
		return sorted.map(func(k: KiteType) -> String: return k.id)
	var w_order: Array = by.call("weight")
	var c_order: Array = by.call("cut_strength")
	var r_order: Array = by.call("wind_response")
	_check(bars_ok and w_order[0] == "twin_eyes" and w_order[5] == "green_corners" and c_order[0] == "twin_eyes"
		and c_order[5] == "night_hawk" and r_order[0] == "green_corners" and r_order[5] == "night_hawk",
		"kites: the card bars follow the physics (weight %s, cut %s)" % [str(w_order), str(c_order)])

	# Colourways: three each, all different; the rival's violet Classic is never one of them.
	var rival_scene := (load("res://src/match/match.tscn") as PackedScene).instantiate()
	var rival_body: Color = (rival_scene.get_node("Rival") as Flyer).kite_body_color
	rival_scene.free()
	var colour_ok := true
	var rival_in_shop := false
	for k in kites.kites:
		var want := 3 if k.festival == "" else 2
		var seen := {}
		for v in k.variants:
			seen[[v.body_color, v.top_color, v.tail_color, v.mark_color, v.patch_color, v.quarters]] = true
			rival_in_shop = rival_in_shop or v.body_color.is_equal_approx(rival_body)
		colour_ok = colour_ok and k.variants.size() == want and seen.size() == want
	_check(colour_ok and not rival_in_shop,
		"kites: three colourways for each regular kite (two for the festival kites), all different; the rival's violet is in none")

	# The models: six of them, built from separate parts at real size.
	var models := {}
	var parts_ok := true
	var notes := []
	for k in six:
		models[k.model] = true
		var look := KiteModel.look_of(k)
		var mesh := KiteModel.build(look)
		var arrays := mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		# The width is the kite's own: tails and tassels carry a distance or a flutter phase in UV.
		var box := AABB(verts[0], Vector3.ZERO)
		for i in verts.size():
			if uvs[i] == Vector2.ZERO:
				box = box.expand(verts[i])
		var has := func(want: Color) -> bool:
			# Mesh colours come back at 8 bits a channel.
			for col in cols:
				if absf(col.r - want.r) < 0.01 and absf(col.g - want.g) < 0.01 and absf(col.b - want.b) < 0.01:
					return true
			return false
		var v := k.variant()
		var needs: Array[Color] = [KiteModel.BAMBOO, KiteModel.THREAD, v.body_color, v.tail_color]
		match k.model:
			KiteModel.Model.TWIN_EYES:
				needs.append(v.mark_color)
			KiteModel.Model.FOUR_COLOURS:
				needs.append_array(Array(v.quarters))
			KiteModel.Model.GREEN_CORNERS, KiteModel.Model.NIGHT_HAWK:
				needs.append(v.mark_color)
				needs.append(v.mark2_color)
			KiteModel.Model.FESTIVAL_STAR:
				needs.append(v.mark_color)
		var missing := needs.filter(func(col: Color) -> bool: return not has.call(col))
		var width_ok := absf(box.size.x - k.kite_settings.width) < 0.05
		if not missing.is_empty() or not width_ok:
			parts_ok = false
			notes.append("%s: missing %s, width %.2f" % [k.id, str(missing), box.size.x])
		# The sail billows back between its sticks; the bridle's knot stands in front.
		parts_ok = parts_ok and box.position.z < -0.02 and box.end.z > 0.1
	_check(models.size() == 6 and parts_ok,
		"kites: six models, each with its bamboo spine and bow, thread bridle, paper, marks and flap, at real size %s" % str(notes))
	var hawk_mesh := KiteModel.build(KiteModel.look_of(kites.find("night_hawk")))
	var classic_mesh := KiteModel.build(KiteModel.look_of(kites.find("classic")))
	_check(hawk_mesh.get_aabb().end.y / 1.5 > classic_mesh.get_aabb().end.y / 1.55 + 0.04,
		"kites: the Night Hawk has the sharper top (nose %.2f of its height, the Classic %.2f)" % [
			hawk_mesh.get_aabb().end.y / 1.5, classic_mesh.get_aabb().end.y / 1.55])

	# Tails: the table's strengths and weights, the 3C sizes, and the drawn length.
	var strengths := [[KiteTail.flap_only(), 0.22], [KiteTail.make(KiteTail.Style.RIBBONS, 1, 1.5), 0.50],
		[KiteTail.make(KiteTail.Style.RIBBONS, 2, 1.5), 0.68], [KiteTail.make(KiteTail.Style.RIBBONS, 2, 3.0), 0.87],
		[KiteTail.make(KiteTail.Style.BOW_CHAIN, 3), 0.73], [KiteTail.make(KiteTail.Style.BOW_CHAIN, 7), 0.94],
		[KiteTail.none(), 0.0]]
	var table_ok := true
	for e: Array in strengths:
		var t: KiteTail = e[0]
		if absf(t.strength(ts) - float(e[1])) > 0.011:
			table_ok = false
			print("  %s strength %.3f, table %.2f" % [t.describe(), t.strength(ts), e[1]])
	var chain5 := KiteTail.make(KiteTail.Style.BOW_CHAIN, 5)
	_check(table_ok and is_equal_approx(chain5.chain_length(ts), 1.6) and is_equal_approx(KiteTail.make(KiteTail.Style.BOW_CHAIN, 3).chain_length(ts), 1.0)
		and is_equal_approx(KiteTail.make(KiteTail.Style.RIBBONS, 2, 2.5).mass(ts), 0.04) and is_equal_approx(chain5.mass(ts), 0.025 + 1.6 * 0.002),
		"kites: tail strengths as the table (flap 0.22 ... seven bows 0.94); a chain of 5 bows is 1.6 m; two 2.5 m ribbons weigh 40 g")
	var drop_of := func(tail: KiteTail) -> float:
		var look := KiteModel.look_of(kites.starter())
		look.tail_shape = tail
		var verts: PackedVector3Array = KiteModel.build(look).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var low := 0.0
		for p in verts:
			low = minf(low, p.y)
		return -low - 0.48 * 1.55
	var d_rib := float(drop_of.call(KiteTail.make(KiteTail.Style.RIBBONS, 1, 2.5)))
	var d_bows := float(drop_of.call(chain5))
	var d_flap := float(drop_of.call(KiteTail.flap_only()))
	_check(absf(d_rib - (2.5 + 0.06 * 1.55)) < 0.06 and absf(d_bows - (1.6 + 0.06 * 1.55)) < 0.08 and absf(d_flap - 0.17 * 1.55) < 0.03,
		"kites: drawn at real size below the corner: the flap %.2f m, a 2.5 m ribbon %.2f m, five bows %.2f m" % [d_flap, d_rib, d_bows])

	# The matched tail for the day's wind (the examples in docs/tail-table.md).
	var cl := kites.starter()
	var m_roof := cl.matched_tail(ts.need_for(6.5), ts)
	var m_field := cl.matched_tail(ts.need_for(7.0), ts)
	var m_cloudy := cl.matched_tail(ts.need_for(7.8), ts)
	var m_light := cl.matched_tail(ts.need_for(4.0), ts)
	_check(m_roof.describe() == "one 1.5 m ribbon" and m_field.describe() == "one 2.0 m ribbon"
		and m_cloudy.describe() == "two 1.5 m ribbons" and m_light.describe() == "the paper flap",
		"kites: the Classic's matched tails: rooftop %s, field %s, cloudy %s, light air %s" % [m_roof.describe(),
			m_field.describe(), m_cloudy.describe(), m_light.describe()])
	var own := kites.find("winter_heavyweight")
	var own_t := own.flight_tail(ts.need_for(4.0), ts)
	_check(own_t.style == KiteTail.Style.RIBBONS and own_t.count == 2 and is_equal_approx(own_t.length, 2.0) and own_t.color.a > 0.0,
		"kites: the Winter Heavyweight flies its own long white tail in any wind (%s)" % own_t.describe())
	var verdicts := [ts.verdict(m_roof.strength(ts), ts.need_for(6.5)), ts.verdict(0.22, ts.need_for(7.8)),
		ts.verdict(KiteTail.make(KiteTail.Style.RIBBONS, 2, 2.5).strength(ts), ts.need_for(4.0))]
	_check(verdicts == [TailSettings.Verdict.GOOD, TailSettings.Verdict.SHORT, TailSettings.Verdict.HEAVY],
		"kites: the verdicts: matched suits, the flap alone is short in a cloudy wind, two long ribbons are heavy in light air")

	# In flight: too little tail in gusty wind wobbles; too much in light wind holds it down.
	var gusty := WIND_ROOFTOP.duplicate() as WindSettings
	gusty.base_speed = 7.8
	gusty.gust_strength *= 1.35
	var roll := {}
	for name: String in ["flap", "matched"]:
		await _new_world(gusty)
		var f := _new_flyer(Vector3.ZERO, LINE_PLAYER)
		if name == "flap":
			f.tail_override = KiteTail.flap_only()
		f.launch_kite()
		_crashes = 0
		await _run(6.0)
		var sum := 0.0
		var n := 0
		var crashed := 0
		for i in 60 * 24:
			await get_tree().physics_frame
			if not _valid(f) or f.kite == null:
				break
			var w_roll := f.kite.angular_velocity.dot(f.kite.face_direction())
			sum += w_roll * w_roll
			n += 1
		roll[name] = [sqrt(sum / maxf(n, 1)), _crashes, f.tail_verdict(), f.kite.tail_shortfall() if f.kite else 0.0]
	print("  gusty 7.8 m/s: flap alone roll %.2f rad/s (crashes %d), matched %.2f rad/s (crashes %d)" % [
		roll["flap"][0], roll["flap"][1], roll["matched"][0], roll["matched"][1]])
	_check(roll["flap"][0] > roll["matched"][0] * 1.25 and roll["flap"][2] == TailSettings.Verdict.SHORT
		and roll["matched"][2] == TailSettings.Verdict.GOOD and roll["flap"][3] > 0.5,
		"kites: in gusty wind the flap alone wobbles (roll %.2f rad/s against %.2f with the matched tail)" % [roll["flap"][0], roll["matched"][0]])
	var light := WIND_FIELD.duplicate() as WindSettings
	light.base_speed = 4.6
	var elev := {}
	for name: String in ["flap", "heavy"]:
		await _new_world(light)
		var f := _new_flyer(Vector3.ZERO, LINE_PLAYER)
		f.tail_override = KiteTail.flap_only() if name == "flap" else KiteTail.make(KiteTail.Style.RIBBONS, 2, 2.5)
		f.launch_kite()
		await _run(5.0)
		var sum := 0.0
		var n := 0
		for i in 60 * 20:
			await get_tree().physics_frame
			if not _valid(f) or f.kite == null:
				break
			sum += _elevation_deg(f)
			n += 1
		elev[name] = [sum / maxf(n, 1), f.tail_verdict(), f.kite.tail_overload() if f.kite else 0.0]
	print("  light 4.6 m/s: flap alone %.1f deg, two 2.5 m ribbons %.1f deg (overload %.2f)" % [elev["flap"][0], elev["heavy"][0], elev["heavy"][2]])
	_check(elev["heavy"][0] < elev["flap"][0] - 2.0 and elev["heavy"][1] == TailSettings.Verdict.HEAVY and elev["heavy"][2] > 0.5,
		"kites: in light wind too much tail holds the kite down (%.1f deg against %.1f with the flap)" % [elev["heavy"][0], elev["flap"][0]])
	if _world:
		_world.queue_free()
		_world = null
		await _frames(2)

	# The message after the launch: what the HUD says about the tail.
	Game.autopilot = true
	for case: Array in [["", "", ts.good_text], ["standard,flap_only", "cloudy", ts.short_text]]:
		if case[0] != "":
			Game.flags["workshop"] = case[0]
		if case[1] != "":
			Game.flags["weather"] = case[1]
		var m := await _new_match("rooftop", Game.Prep.NONE)
		var hud := m.get_node("HUD")
		var said := ""
		for i in 60 * 40:
			await get_tree().physics_frame
			said = hud.tail_note_text()
			if said != "":
				break
		_check(said == case[2], "kites: after the launch the HUD says '%s' (%s)" % [said, "matched tail" if case[0] == "" else "flap alone, cloudy"])
		m.queue_free()
		await _frames(2)
		Game.flags.erase("workshop")
		Game.flags.erase("weather")

	# Each flies: the AI launches it on its own handling and keeps it up, in both places.
	for k in six:
		Game.flags["kite"] = k.id
		for place in ["rooftop", "field"]:
			var fm: Match = await _new_match(place, Game.Prep.NONE)
			var up := await _wait_for(func() -> bool: return fm.phase >= Match.Phase.COUNTDOWN, 60.0)
			var top := 0.0
			var low := 1e9
			for i in 60 * 15:
				await get_tree().physics_frame
				if fm.player.kite:
					var hgt := fm.player.kite.global_position.y - fm.player.global_position.y
					top = maxf(top, hgt)
					low = minf(low, hgt)
			var fk := fm.player.kite
			_check(up and fk != null and fm.player.kite_settings == k.kite_settings and top > 10.0
				and fm.player.kite_state == Flyer.KiteState.FLYING,
				"kites: %s goes up and flies on the %s (%.0f to %.0f m up over 15 s, %s)" % [k.id, place, low, top,
					fm.player.tail.describe() if fm.player.tail else "?"])
			fm.queue_free()
			await _frames(2)
	Game.flags.erase("kite")
	Game.autopilot = false


## Debug: one kite (--kite=ID, --location=PLACE, --tail=flap|matched) launched by the AI, its
## state printed every second for 40 s.
# ---------------------------------------------------------------- spools and hands

func test_spools() -> void:
	var cat := PlayerRecord.SPOOLS
	var plain := cat.find("plain")
	var glass := cat.find("glass")
	var lock := cat.find("brass_ratchet")
	var lum := func(c: Color) -> float: return c.get_luminance()
	var probe := Latai.new()
	_check(cat.spools.size() == 3 and plain == cat.starter() and is_equal_approx(Latai.DRUM_LENGTH, 0.22)
		and is_equal_approx(Latai.DISC_RADIUS * 2.0, 0.16) and probe.tip_color.r > 0.6 and probe.tip_color.g < 0.3
		and not plain.glitter and not plain.brass_bands and not plain.ratchet and plain.sharpness_scale == 1.0,
		"spools: three; the plain one is a wooden drum 22 cm long between 16 cm discs, red-tipped handle, matt thread")
	probe.free()
	_check(lum.call(glass.wood_color) < lum.call(plain.wood_color) * 0.75 and glass.brass_bands and glass.glitter
		and glass.sharpness_scale > plain.sharpness_scale and not glass.ratchet,
		"spools: glass-coated is darker wood (%.2f against %.2f) with two brass bands and glitter, and cuts harder (x%.2f)" % [
			lum.call(glass.wood_color), lum.call(plain.wood_color), glass.sharpness_scale])
	_check(lock.ratchet and lock.wood_color.r > lock.wood_color.g * 2.5 and lum.call(lock.wood_color) < lum.call(plain.wood_color),
		"spools: the locked spool is dark red wood with the brass ratchet")
	# Each one built: count the brass parts.
	var brass_parts := {}
	for sp in [plain, glass, lock]:
		var l := Latai.new()
		l.set_type(sp)
		add_child(l)
		var n := 0
		var stack: Array[Node] = [l]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children(true))
			if node is MeshInstance3D:
				var mat := (node as MeshInstance3D).material_override as ShaderMaterial
				if mat and Color(mat.get_shader_parameter("albedo_color")).is_equal_approx(Latai.BRASS):
					n += 1
		brass_parts[sp.id] = n
		l.queue_free()
	await get_tree().process_frame
	_check(brass_parts["plain"] == 0 and brass_parts["glass"] == 2 and brass_parts["brass_ratchet"] > 10,
		"spools: brass on each (plain none, glass two bands, the ratchet its wheel, teeth and pawl): %s" % str(brass_parts))
	# The locked spool unlocks last, and the shop says so plainly.
	var others := 0
	for sp in cat.spools:
		if sp != lock:
			others = maxi(others, sp.xp_required)
	var note := cat.unlock_note(lock, PlayerRecord.PROGRESSION)
	_check(lock.xp_required > others and cat.unlocks_last(lock) and not cat.unlocks_last(glass)
		and not cat.unlocks_last(plain) and note.contains("unlocks last") and cat.unlock_note(glass, PlayerRecord.PROGRESSION) == "",
		"spools: the ratchet spool unlocks last (%d XP, the others %d): '%s'" % [lock.xp_required, others, note])
	var keep_xp := Profile.players[0].xp
	var keep_spool := Profile.players[0].spool_id
	Profile.players[0].xp = 0
	var shop := (load("res://src/ui/kite_select.tscn") as PackedScene).instantiate()
	add_child(shop)
	await get_tree().process_frame
	(shop.get_node("%SpoolsTab") as Button).pressed.emit()
	await get_tree().process_frame
	var locked_card: KiteCard = null
	for c: KiteCard in shop._cards:
		if c.spool == lock:
			locked_card = c
	shop._on_picked(locked_card)
	await get_tree().process_frame
	var about := (shop.get_node("%About") as Label).text
	var use := shop.get_node("%UseButton") as Button
	_check(not locked_card.unlocked and shop._selected == locked_card and about.contains("unlocks last, after every other spool")
		and use.disabled and use.text == "UNLOCKS AT LEVEL %d" % PlayerRecord.PROGRESSION.level_for_xp(lock.xp_required),
		"spools (shop): picking the locked spool shows it, says it unlocks last and when ('%s')" % use.text)
	shop.queue_free()
	Profile.players[0].xp = keep_xp
	Profile.players[0].spool_id = keep_spool
	await get_tree().process_frame

	# The ratchet in flight: locked, no line slips or pays out; reeling in still works.
	Game.autopilot = true
	Game.flags["spool"] = "brass_ratchet"
	var m: Match = await _new_match("rooftop", Game.Prep.NONE)
	Game.flags.erase("spool")
	var p := m.player
	var waited := 0
	while waited < 60 * 40 and not (p.kite_state == Flyer.KiteState.FLYING and p.line_length > 45.0 and m.phase == Match.Phase.PLAYING):
		await get_tree().physics_frame
		waited += 1
	var ai := p.get_node("AIPilot")
	p.remove_child(ai)
	ai.queue_free()
	p.pull = false
	p.reel = false
	p.steer = 0.0
	# Free: with no hand on it the kite draws line out.
	var free_from := p.line_length
	await _frames(90)
	var free_out := p.line_length - free_from
	p.ratchet_engaged = true
	var locked_from := p.line_length
	var max_t := 0.0
	for i in 180:
		await get_tree().physics_frame
		max_t = maxf(max_t, p.tension)
	var locked_out := p.line_length - locked_from
	# Pulling hard on a locked ratchet: nothing slips.
	p.pull = true
	var pull_from := p.line_length
	await _frames(90)
	var pull_out := p.line_length - pull_from
	p.pull = false
	p.reel = true
	var reel_from := p.line_length
	await _frames(60)
	var reeled := reel_from - p.line_length
	p.reel = false
	_check(p.spool_type == lock and free_out > 0.3 and absf(locked_out) < 0.01 and pull_out < 0.01 and reeled > 0.3,
		"spools: free, the kite takes %.1f m in 1.5 s; locked, %.3f m in 3 s (tension up to %.0f N), and pulling hard slips none (%.1f m wound in); reeling in still winds %.1f m" % [
			free_out, locked_out, max_t, -pull_out, reeled])
	m.queue_free()
	await get_tree().physics_frame

	# The hands, measured after the IK: the left fist round the spool's handle, the right fist on
	# the line just above it, the line leaving from the spool.
	Game.autopilot = false
	var poses := {}
	var h: Match = await _new_match("rooftop", Game.Prep.NONE)
	var who := _model_of(h.player)
	await _frames(40)
	poses["idle (kite on the ground)"] = await _hands(who, h.player)
	Input.action_press("pull")
	await _frames(70)
	poses["launch: lifting the kite"] = await _hands(who, h.player)
	Input.action_release("pull")
	await _frames(12)
	poses["launch: the release"] = await _hands(who, h.player)
	await _frames(240)
	poses["idle (flying)"] = await _hands(who, h.player)
	Input.action_press("pull")
	await _frames(50)
	poses["pull"] = await _hands(who, h.player)
	Input.action_release("pull")
	Input.action_press("reel")
	await _frames(50)
	poses["reel in"] = await _hands(who, h.player)
	Input.action_release("reel")
	h.queue_free()
	await get_tree().physics_frame
	var keep_skip := Profile.skip_walk
	Profile.skip_walk = false
	var w: Match = await _new_match("rooftop", Game.Prep.FULL)
	await _frames(150)
	poses["walk"] = await _hands(_model_of(w.player), w.player)
	Profile.skip_walk = keep_skip
	w.queue_free()
	await get_tree().physics_frame
	for pose: String in poses:
		var r: Dictionary = poses[pose]
		var on_kite: bool = pose == "walk" or pose == "launch: lifting the kite"
		var right_ok: bool = r["right_gap"] < 0.03 and (r["kite_gap"] < 0.05 if on_kite
			else r["above"] > 0.05 and r["near"] < 0.45 and r["line_start"] < 0.012)
		_check(r["left_gap"] < 0.03 and right_ok,
			"hands (%s, %s): left fist on the spool %.3f m off its grip; %s" % [pose, r["anim"], r["left_gap"],
				"right fist on the kite's spine %.3f m off (no line in that hand yet)" % r["kite_gap"] if on_kite
				else "right fist %.3f m off its pinch, %.2f m above the drum and %.2f m from it; the line leaves %.3f m off the wound thread" % [
					r["right_gap"], r["above"], r["near"], r["line_start"]]])


func _model_of(f: Flyer) -> CharacterModel:
	for c in f.get_children():
		if c is CharacterModel:
			return c
	return null


func _hands(cm: CharacterModel, f: Flyer) -> Dictionary:
	var sk := cm._skeleton
	var spool := cm._spool
	# The IK's result is only in the bone poses while the skeleton reports its update.
	var got := {}
	var grab := func() -> void:
		got["right"] = sk.global_transform * sk.get_bone_global_pose(cm._hand_bones[CharacterModel.RIGHT])
	sk.skeleton_updated.connect(grab)
	while not got.has("right"):
		await get_tree().process_frame
	sk.skeleton_updated.disconnect(grab)
	var right: Transform3D = got["right"]
	right.basis = right.basis.orthonormalized()
	var hole := right * CharacterModel.LINE_HOLE
	var drum := spool.drum_center()
	var start := INF
	for line in f.hand_lines():
		if line.lead_points.size() > 0:
			# The first point is on the wound thread: its distance from the drum's axis is the thread's radius.
			var local := spool.global_transform.affine_inverse() * line.lead_points[0]
			start = absf(Vector2(local.y, local.z).length() - spool._radius)
	var kite_gap := INF
	if is_instance_valid(f.kite) and cm._on_kite > 0.5:
		kite_gap = hole.distance_to(cm._spine_grip(f.kite).origin)
	return {"left_gap": spool.global_position.distance_to(cm._targets[CharacterModel.LEFT].global_position),
		"right_gap": hole.distance_to(cm._targets[CharacterModel.RIGHT].global_position),
		"above": hole.y - drum.y, "near": hole.distance_to(drum), "line_start": start, "kite_gap": kite_gap,
		"anim": cm._current}


func test_kite_trace() -> void:
	Game.autopilot = true
	var m := await _new_match(String(Game.flags.get("location", "field")), Game.Prep.NONE)
	if String(Game.flags.get("tail", "")) == "flap":
		m.player.set_tail_override(KiteTail.flap_only())
	for sec in 40:
		await _run(1.0)
		var p := m.player
		var k := p.kite
		var rel := (k.global_position - p.hand_position()) if k else Vector3.ZERO
		print("  t=%2d phase=%d state=%d h=%5.1f elev=%5.1f line=%5.1f T=%5.1f lift=%.2f ctrl=%.2f aoa=%5.1f v=%4.1f tail=%s ai=%s" % [sec + 1,
			m.phase, p.kite_state, rel.y, rad_to_deg(asin(clampf(rel.normalized().y, -1, 1))) if k else 0.0, p.line_length,
			p.tension, k.lift_scale if k else 0.0, k.bridle_control if k else 0.0, rad_to_deg(k.angle_of_attack) if k else 0.0,
			k.linear_velocity.length() if k else 0.0, p.tail.describe() if p.tail else "-",
			str(p.get_node("AIPilot").get("state")) if p.has_node("AIPilot") else "-"])
	_check(true, "kite trace done")


# ---------------------------------------------------------------- neighbourhood rivalry

func test_rivalry() -> void:
	var at := func(when: String) -> float:
		return float(Time.get_unix_time_from_datetime_string(when))

	# The week's Monday, across a month, a year and a leap year.
	var mondays := [["2026-12-21T00:00:00", "2026-12-21"], ["2026-12-27T23:59:59", "2026-12-21"],
		["2026-12-28T00:00:00", "2026-12-28"], ["2027-01-01T12:00:00", "2026-12-28"],
		["2024-02-29T08:00:00", "2024-02-26"], ["2025-01-05T18:00:00", "2024-12-30"]]
	var all_right := true
	for m: Array in mondays:
		var got := RivalryBoard.monday_of(at.call(m[0]))
		if got != m[1]:
			all_right = false
			print("  monday_of(%s) = %s, wanted %s" % [m[0], got, m[1]])
	_check(all_right, "rivalry: the week starts on Monday (6 dates, over a month, a year and 29 February)")
	_check(is_zero_approx(RivalryBoard.week_progress(at.call("2026-12-21T00:00:00")))
		and RivalryBoard.week_progress(at.call("2026-12-27T23:59:00")) > 0.999,
		"rivalry: the week runs from Monday 00:00 (0) to Sunday night (1)")

	# The Monday reset.
	var b := RivalryBoard.new()
	_check(b.roll(at.call("2026-12-27T12:00:00")) and b.week_start == "2026-12-21", "rivalry: the first board is this week's (Monday 21 December)")
	b.add_match(0, 3, true, 80.0, 9.5)
	b.add_match(0, 1, false, 101.0, -1.0)
	b.add_match(0, 0, false, 20.0, 12.0)
	var m0 := b.mine[0]
	_check(m0["matches"] == 3 and m0["cuts"] == 4 and m0["wins"] == 1 and is_equal_approx(m0["longest_flight"], 101.0)
		and is_equal_approx(m0["best_recovery"], 9.5),
		"rivalry: a week adds up: 3 matches, 4 cuts, 1 win, longest flight 101 s, best recovery 9.5 s")
	_check(not b.roll(at.call("2026-12-27T23:59:59")) and b.mine[0]["cuts"] == 4, "rivalry: Sunday night is still the same week")
	_check(b.roll(at.call("2026-12-28T00:00:01")) and b.week_start == "2026-12-28" and b.mine[0]["matches"] == 0
		and b.mine[0]["cuts"] == 0 and b.mine[0]["best_recovery"] < 0.0,
		"rivalry: on Monday the board resets (week of 28 December, the numbers back to zero)")
	var lw := b.last_week[0]
	_check(lw.get("week_start", "") == "2026-12-21" and int(lw.get("rank", 0)) >= 1 and String(lw.get("title", "")) != ""
		and b.last_week[1].is_empty(),
		"rivalry: last week's place is kept: %s of %s, %s" % [lw.get("rank", "?"), lw.get("of", "?"), lw.get("title", "?")])
	_check(not b.roll(at.call("2026-12-30T09:00:00")), "rivalry: and it doesn't reset again that week")
	b.roll(at.call("2027-01-13T09:00:00"))  # two weeks on, nothing played in between
	_check(b.week_start == "2027-01-11" and b.last_week[0].is_empty(), "rivalry: a week with no matches leaves no place for last week")

	# The AI neighbourhoods: seeded per week, labelled, growing through the week.
	var s: RivalrySettings = RivalryBoard.SETTINGS
	var a1 := RivalryBoard.ai_entry("Mill Colony", "2026-12-21", 1.0)
	var a2 := RivalryBoard.ai_entry("Mill Colony", "2026-12-21", 1.0)
	var changed := false
	for a in s.areas:
		changed = changed or RivalryBoard.ai_entry(a, "2026-12-21", 1.0) != RivalryBoard.ai_entry(a, "2026-12-28", 1.0)
	var early := RivalryBoard.ai_entry("Mill Colony", "2026-12-21", 0.0)
	_check(a1 == a2 and a1["ai"] and changed, "rivalry: an AI area's numbers are the same all week, and new the next week")
	_check(early["cuts"] <= a1["cuts"] and early["wins"] <= a1["wins"] and a1["cuts"] >= s.ai_cuts.x and a1["cuts"] <= s.ai_cuts.y
		and a1["longest_flight"] >= s.ai_longest_flight.x and a1["longest_flight"] <= s.ai_longest_flight.y,
		"rivalry: their cuts and wins grow through the week (Monday %d cuts, Sunday %d), inside the ranges" % [early["cuts"], a1["cuts"]])

	# The board's rows and places.
	var c := RivalryBoard.new()
	c.roll(at.call("2026-12-23T10:00:00"))
	var rows := c.rows(0.5)
	var names := {}
	var ai_rows := 0
	for r in rows:
		names[r["area"]] = true
		ai_rows += 1 if r["ai"] else 0
	_check(rows.size() == s.areas.size() and names.size() == s.areas.size() and ai_rows == s.areas.size() - 1
		and not rows[0]["ai"] and rows[0]["area"] == s.areas[s.default_areas.x],
		"rivalry: every area once: Player 1's (%s, the default) and %d AI areas" % [rows[0]["area"], ai_rows])
	c.set_area(1, "Canal Side")
	c.set_area(0, "Mango Grove")
	c.add_match(0, 40, true, 118.0, 8.0)
	rows = c.rows(0.5)
	var players := rows.filter(func(r: Dictionary) -> bool: return not r["ai"])
	_check(players.size() == 2 and c.area_of(0) == "Mango Grove" and c.area_of(1) == "Canal Side",
		"rivalry: Player 2 shows once they pick an area; each player under their own")
	var st := c.standing(0, 0.5)
	_check(st["rank"] == 1 and st["title"] == s.titles[0] and st["ranks"]["cuts"] == 1 and st["ranks"]["best_recovery"] == 1,
		"rivalry: 40 cuts, a 1:58 flight and an 8 s recovery top the board: %s, '%s'" % [st["rank"], st["title"]])
	var rec_order := RivalryBoard.ranked(rows, "best_recovery")
	var last: Dictionary = rec_order[rec_order.size() - 1]
	_check(not RivalryBoard.ranked(rows, "best_recovery")[0]["ai"] and (last["best_recovery"] < 0.0 or rec_order.all(
		func(r: Dictionary) -> bool: return r["best_recovery"] > 0.0)),
		"rivalry: the best recovery is the shortest; areas with none come last")
	c.set_area(1, "Mango Grove")
	c.add_match(1, 2, false, 30.0, 6.0)
	rows = c.rows(0.5)
	var shared := rows.filter(func(r: Dictionary) -> bool: return not r["ai"])
	_check(shared.size() == 1 and shared[0]["slots"] == [0, 1] and shared[0]["cuts"] == 42 and is_equal_approx(shared[0]["best_recovery"], 6.0)
		and rows.size() == s.areas.size(),
		"rivalry: two players in one area count together (42 cuts, best recovery 6.0 s)")
	_check(RivalryBoard.value_text("longest_flight", 118.0) == "1:58" and RivalryBoard.value_text("best_recovery", 9.44) == "9.4 s"
		and RivalryBoard.value_text("best_recovery", -1.0) == "-" and RivalryBoard.value_text("cuts", 7.0) == "7",
		"rivalry: values read 1:58, 9.4 s, - and 7")

	# Saved with its week start.
	var cfg := ConfigFile.new()
	c.save_to(cfg, "rivalry")
	var d := RivalryBoard.new()
	d.load_from(cfg, "rivalry")
	_check(d.week_start == "2026-12-21" and d.areas == c.areas and d.mine[0]["cuts"] == 40 and d.mine[1]["matches"] == 1,
		"rivalry: saved and loaded with its week start (%s)" % d.week_start)

	# Through the Profile and the PC's date (--date / Festivals.pretend).
	Profile.record_in_memory = true
	Profile.rivalry = RivalryBoard.new()
	Festivals.pretend("2026-12-27")
	var pb := Profile.rivalry_board()
	_check(pb.week_start == "2026-12-21", "rivalry: on Sunday 27 December the board is the week of the 21st")
	Profile.record_rivalry(0, 2, true, 64.0, 10.5)
	Festivals.pretend("2026-12-28")
	pb = Profile.rivalry_board()
	_check(pb.week_start == "2026-12-28" and pb.mine[0]["matches"] == 0 and not pb.last_week[0].is_empty(),
		"rivalry: the PC's date reaching Monday resets it (Profile.rivalry_board)")

	# A finished match goes on the board from the result screen (the AI flying the player's kite).
	Game.autopilot = true
	var m := await _new_match("field", Game.Prep.NONE)
	await _wait_for(func() -> bool: return m.phase == Match.Phase.PLAYING, 60.0)
	await _frames(300)
	m._finish()
	await _frames(2)
	Game.autopilot = false
	var mine := Profile.rivalry.mine[0]
	_check(mine["matches"] == 1 and float(mine["longest_flight"]) > 3.0 and float(mine["longest_flight"]) <= m.player_air_time + 0.01,
		"rivalry: the result screen records the match: longest flight %.1f s (air time %.1f s)" % [
			float(mine["longest_flight"]), m.player_air_time])
	m.queue_free()
	await _frames(2)

	# The screen.
	var screen := (load("res://src/ui/rivalry_screen.tscn") as PackedScene).instantiate() as RivalryScreen
	add_child(screen)
	await get_tree().process_frame
	var cuts_list: VBoxContainer = screen._lists["cuts"]
	var ai_tags := 0
	var you := 0
	for i in range(1, cuts_list.get_child_count()):
		var row := cuts_list.get_child(i)
		ai_tags += 1 if row.get_meta("ai") else 0
		you += 0 if row.get_meta("ai") else 1
	_check(cuts_list.get_child_count() - 1 == s.areas.size() and ai_tags == s.areas.size() - 1 and you == 1,
		"rivalry: the board lists %d areas, %d of them labelled AI" % [cuts_list.get_child_count() - 1, ai_tags])
	var before := Profile.rivalry.area_of(0)
	screen.step_area(0, 1)
	await get_tree().process_frame
	var area_label := screen._area_box.get_node("AreaName") as Label
	_check(Profile.rivalry.area_of(0) != before and area_label.text == Profile.rivalry.area_of(0).to_upper(),
		"rivalry: the picker moves Player 1 from %s to %s" % [before, Profile.rivalry.area_of(0)])
	_check(String(screen.get_node("%Week").text).begins_with("Week of Monday 28 December"),
		"rivalry: '%s'" % screen.get_node("%Week").text)
	var rank_text := ""
	var title_text := ""
	for n in screen._area_box.find_children("*", "Label", true, false):
		if n.name == "Rank":
			rank_text = (n as Label).text
		elif n.name == "Title":
			title_text = (n as Label).text
	var st0 := Profile.rivalry.standing(0, Profile.rivalry_progress())
	_check(rank_text == "#%d" % st0["rank"] and title_text == String(st0["title"]).to_upper() and title_text != "",
		"rivalry: the Your area card: %s, %s" % [rank_text, title_text])
	screen.queue_free()
	Profile.record_in_memory = false
	Festivals.pretend("")
	await get_tree().process_frame


# ---------------------------------------------------------------- faces

## The face's extent (m): x across, y up, from the surface painted with the face texture.
func _face_extent(mi: MeshInstance3D) -> Vector3:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(i)
		if mat == null or not mat.resource_name.ends_with("_face"):
			continue
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in verts:
			lo = lo.min(v)
			hi = hi.max(v)
	return hi - lo


func test_faces() -> void:
	var names := ["main_boy", "helper_boy", "rival_kid", "uncle"]
	var models: Array[CharacterModel] = []
	for n: String in names:
		var m := CharacterModel.new()
		m.role = CharacterModel.Role.SPECTATOR
		add_child(m)
		m.model = load("res://assets/characters/%s.gltf" % n)
		models.append(m)
	await _frames(2)
	var shapes_ok := true
	var own_ok := true
	var outline_ok := true
	var ratios: Array[String] = []
	var ratio_ok := true
	for k in models.size():
		var m := models[k]
		var face := m._face
		if face == null or m._face_material == null:
			shapes_ok = false
			continue
		for e in CharacterModel.EXPRESSIONS:
			shapes_ok = shapes_ok and face.find_blend_shape_by_name(e) >= 0
		var mat := m._face_material
		own_ok = own_ok and mat.get_shader_parameter("use_lines") == true and mat.get_shader_parameter("lines_texture") != null
		var outline := mat.next_pass as ShaderMaterial
		outline_ok = outline_ok and outline != null \
			and is_equal_approx(float(outline.get_shader_parameter("width")), m.outline_width * m.face_outline_scale) \
			and (outline.get_shader_parameter("outline_color") as Color).is_equal_approx(m.skin_outline_color)
		# The skull's front half: width across against the height from the chin to the crown.
		var ext := _face_extent(face)
		var ratio := ext.x / ext.y
		ratios.append("%s %.2f" % [names[k], ratio])
		# The uncle's face is broader (an older face); the kids' are narrow ovals.
		ratio_ok = ratio_ok and ratio < (0.95 if names[k] == "uncle" else 0.8)
	print("  face width / height: " + ", ".join(ratios))
	_check(shapes_ok, "faces: every head has the happy, focused and sad shape keys")
	_check(own_ok, "faces: every face has its own material with its expression lines")
	_check(outline_ok, "faces: the face outline is thinner (x%.2f) and warm brown" % models[0].face_outline_scale)
	_check(ratio_ok, "faces: the kids' heads are narrow ovals (under 0.8 as wide as tall), the uncle's broader")
	var lines_tex := load("res://assets/characters/textures/face_lines_main_boy.png") as Texture2D
	var img := lines_tex.get_image()
	if img.is_compressed():
		img.decompress()
	# The grin sits in the alpha at the mouth (u 0.5, v = 0.5 - MOUTH_EL / 180).
	var grin := img.get_pixel(img.get_width() / 2, int(img.get_height() * (0.5 + 23.8 / 180.0))).a
	var cheek := img.get_pixel(int(img.get_width() * (0.5 + 30.0 / 360.0)), int(img.get_height() * 0.45)).a
	_check(lines_tex.get_width() == 2048 and lines_tex.get_height() == 1024 and grin > 0.9 and cheek < 0.05,
		"faces: the lines texture (2048 x 1024) holds the grin at the mouth and nowhere else (%.2f, %.2f)" % [grin, cheek])

	# Each model's lines follow its own face: two helpers, one cheering, one not.
	var a := models[1]
	var b := CharacterModel.new()
	b.role = CharacterModel.Role.SPECTATOR
	add_child(b)
	b.model = load("res://assets/characters/helper_boy.gltf")
	await _frames(2)
	a._mood = "cheer"
	a._mood_time = 10.0
	b._mood = ""
	await _frames(40)
	var la: Vector3 = a._face_material.get_shader_parameter("expression_lines")
	var lb: Vector3 = b._face_material.get_shader_parameter("expression_lines")
	var key := a._face.find_blend_shape_by_name(&"happy")
	_check(a._face_material != b._face_material and la.x > 0.99 and is_zero_approx(lb.x)
		and a._face.get_blend_shape_value(key) > 0.99,
		"faces: a cheering helper grins with smile lines (%.2f) while the other stays calm (%.2f)" % [la.x, lb.x])
	a._mood = "sad"
	a._mood_time = 10.0
	await _frames(40)
	la = a._face_material.get_shader_parameter("expression_lines")
	_check(is_zero_approx(la.x) and la.z > 0.99, "faces: when he sulks the grin goes and the sad lines come (%s)" % la)
	a._mood = ""
	a._mood_time = 0.0
	await _frames(40)
	la = a._face_material.get_shader_parameter("expression_lines")
	_check(la.is_zero_approx(), "faces: back to calm, no lines")
	Game.flags["face"] = "focused"
	await _frames(40)
	la = models[0]._face_material.get_shader_parameter("expression_lines")
	_check(la.y > 0.99 and is_zero_approx(la.x), "faces: --face=focused frowns every face (%s)" % la)
	Game.flags.erase("face")
	for m in models:
		m.queue_free()
	b.queue_free()


# ---------------------------------------------------------------- safety missions

func test_safety() -> void:
	var safety := load("res://tuning/safety.tres") as SafetySettings
	var me := Profile.player(0)
	Profile.record_in_memory = true
	Profile.account_id = ""
	Profile.queue.clear()
	me.reset()
	# The missions: English titles, one-line goals and result messages, the brief's words.
	var texts_ok := safety.missions.size() == 4
	var ascii_ok := true
	for m in safety.missions:
		texts_ok = texts_ok and m.title != "" and m.goal != "" and m.success_text != "" and m.fail_text != ""
		texts_ok = texts_ok and m.goal.length() <= 100 and not "\n" in m.goal
		for t: String in [m.title, m.goal, m.success_text, m.fail_text, m.crash_text, m.miss_text]:
			for i in t.length():
				ascii_ok = ascii_ok and t.unicode_at(i) < 128
	_check(texts_ok and ascii_ok, "safety: four missions, each with an English title, a one-line goal and result messages")
	_check(safety.find("power_line").fail_text == "Power line hit. Keep your kite away from the wires."
		and safety.find("low_near_homes").fail_text == "Too high over the homes. Bring it lower."
		and safety.find("clear_roof").fail_text == "Too crowded up here. Find a quieter roof."
		and safety.find("safe_landing").success_text == "Safe landing. Nice control.",
		"safety: the brief's result messages, word for word")
	_check(safety.xp_reward == 25, "safety: a mission gives 25 XP (tuning/safety.tres)")
	await _safety_power_line(safety)
	await _safety_homes(safety)
	await _safety_crowd(safety)
	await _safety_landing(safety)
	await _safety_menu(safety)
	_safety_save(safety)
	# A normal match: no mission, no wires, its own rules.
	var normal := await _new_match("rooftop", Game.Prep.NONE)
	await _frames(3)
	_check(not normal.is_mission() and normal.find_child("PowerLines", true, false) == null
		and normal.rival.get_node_or_null("AIPilot") != null,
		"safety: a normal match is untouched (no mission, no wires, the rival flies)")
	normal.queue_free()
	await _frames(2)
	Profile.record_in_memory = false
	me.reset()


func _new_mission(id: String, autopilot := false) -> SafetyMatch:
	Game.safety_mission = id
	Game.autopilot = autopilot
	var m := (load("res://src/match/safety_match.tscn") as PackedScene).instantiate() as SafetyMatch
	add_child(m)
	await _frames(2)
	return m


func _end_mission(m: SafetyMatch) -> void:
	get_tree().paused = false
	Game.autopilot = false
	m.queue_free()
	await _frames(2)


## Puts the player's kite in the air on a full line and starts the attempt.
func _mission_fly(m: SafetyMatch) -> void:
	m.player.remove_kite()
	m.player.launch_kite()
	await _wait_for(func() -> bool: return m.phase == Match.Phase.PLAYING, 3.0)


func _safety_power_line(safety: SafetySettings) -> void:
	print("-- safety: Power Line Warning")
	var m := await _new_mission("power_line", true)
	var hud := m.get_node("HUD") as Hud
	_check(Game.selected_location == "rooftop" and not m.rival.visible and not m.rival.has_kite()
		and not hud.top_panel.visible and m.uses_weather() == false,
		"safety: a mission flies alone on its location in clear weather (no rival, no scoreboard)")
	var turned := absf(angle_difference(deg_to_rad(m.wind.settings.blow_toward_deg),
		deg_to_rad(m.location.wind_settings.blow_toward_deg + m.mission.wind_turn_deg))) < 0.01
	_check(turned and m.location.wind_settings.blow_toward_deg != m.wind.settings.blow_toward_deg,
		"safety: the mission's wind leans toward the street (%.0f deg), the location's own is kept" % m.wind.settings.blow_toward_deg)
	var pl := m.power_lines
	_check(pl != null and pl.wires.size() == 6, "safety: six wires hang between the four poles (%d)" % (pl.wires.size() if pl else 0))
	var mid := PowerLines.wire_point(pl.wires[2], 0.5)
	_check(pl.distance_to(mid) < 0.05 and absf(pl.distance_to(mid + Vector3.UP * 3.0) - 3.0) < 0.1
		and pl.distance_to(mid + Vector3.UP * 40.0) == INF and mid.y < (pl.wires[2]["a"] as Vector3).y - 0.5,
		"safety: the wires sag in the middle and the distance to them is right")
	await _mission_fly(m)
	await _frames(30)
	_check(m.outcome == 0 and m.counted > 0.3 and m.hazard > safety.wire_zone_radius,
		"safety: flying high over the street counts toward the goal (%.1f s, wires %.0f m)" % [m.counted, m.hazard])
	m.player.kite.global_position = mid + Vector3.UP * (safety.wire_zone_radius * 0.5)
	await _frames(2)
	_check(m.outcome == -1 and m.outcome_text == m.mission.fail_text and m.phase == Match.Phase.FINISHED
		and m.report.is_empty() and Profile.player(0).xp == 0,
		"safety: the kite in the power line zone ends the attempt: \"%s\"" % m.outcome_text)
	var ui := m.get_node("SafetyUi") as SafetyUi
	await _frames(int((safety.result_delay + 0.3) * 60.0))
	var words := ui.result_words()
	_check(ui.result_shown() and words[0] == "TRY AGAIN" and words[1] == m.mission.fail_text,
		"safety: the result card says what happened (%s)" % " / ".join(words))
	await _end_mission(m)
	# Done: flown long enough clear of the wires.
	m = await _new_mission("power_line", true)
	var quick := safety.duplicate() as SafetySettings
	quick.power_fly_seconds = 2.0
	m.safety = quick
	await _mission_fly(m)
	var done := await _wait_for(func() -> bool: return m.outcome != 0, 6.0)
	_check(done and m.outcome == 1 and m.outcome_text == m.mission.success_text and int(m.report.get("total", 0)) == 25
		and Profile.player(0).xp == 25 and Profile.mission_done("power_line"),
		"safety: done gives 25 XP through the profile (%d XP, %s)" % [Profile.player(0).xp, m.outcome_text])
	await _end_mission(m)
	m = await _new_mission("power_line", true)
	m.safety = quick
	await _mission_fly(m)
	await _wait_for(func() -> bool: return m.outcome != 0, 6.0)
	_check(m.outcome == 1 and bool(m.report.get("repeat", false)) and Profile.player(0).xp == 25,
		"safety: doing it again gives no more XP (%s)" % SafetyUi.xp_line(true, m.report))
	await _end_mission(m)


func _safety_homes(safety: SafetySettings) -> void:
	print("-- safety: Keep Low Near Homes")
	var m := await _new_mission("low_near_homes", true)
	_check(Game.selected_location == "field" and m._homes.size() == 4, "safety: the field's four homes are found (%d)" % m._homes.size())
	await _mission_fly(m)
	var hut := m._homes[1]
	var near := Vector3(hut.get_center().x + 12.0, 15.0, hut.get_center().z)
	for i in 40:
		m.player.kite.global_position = near
		await get_tree().physics_frame
	_check(m.outcome == 0 and m.near_homes and m.counted > 0.4, "safety: flying low near the homes counts (%.1f s)" % m.counted)
	m.player.kite.global_position = near + Vector3.UP * 13.0
	await _frames(2)
	_check(m.outcome == -1 and m.outcome_text == "Too high over the homes. Bring it lower.",
		"safety: above 25 m within 30 m of a house ends the attempt: \"%s\"" % m.outcome_text)
	await _end_mission(m)
	m = await _new_mission("low_near_homes", true)
	await _mission_fly(m)
	var far := Vector3(hut.get_center().x + safety.homes_radius + 25.0, 40.0, hut.get_center().z)
	for i in 20:
		m.player.kite.global_position = far
		await get_tree().physics_frame
	_check(m.outcome == 0 and not m.near_homes and is_zero_approx(m.counted),
		"safety: high but far from the homes is fine, and doesn't count toward the goal")
	await _end_mission(m)


func _safety_crowd(safety: SafetySettings) -> void:
	print("-- safety: Clear Rooftop")
	var m := await _new_mission("clear_roof", true)
	var fast := safety.duplicate() as SafetySettings
	fast.crowd_first_arrival = 0.5
	fast.crowd_arrival_gap = 0.5
	fast.visitor_walk_speed = 3.0
	m.safety = fast
	var door_before := m.location.walk_door.global_transform
	_check(m.people_near() == 1, "safety: the neighbour already on the roof counts (%d)" % m.people_near())
	await _mission_fly(m)
	await _wait_for(func() -> bool: return m.visitors.size() >= 2, 3.0)
	_check(m.visitors.size() >= 2,
		"safety: people come up the stairs one after another (%d)" % m.visitors.size())
	_check(not m.location.walk_door.global_transform.is_equal_approx(door_before), "safety: the stair door swings open for them")
	var ended := await _wait_for(func() -> bool: return m.outcome != 0, 6.0)
	_check(ended and m.outcome == -1 and m.outcome_text == "Too crowded up here. Find a quieter roof."
		and m.visitors.size() == fast.crowd_visitors,
		"safety: more than three people near the flyer ends the attempt: \"%s\"" % m.outcome_text)
	var first: Vector3 = m.location.walk_points()[0]
	_check(m.visitors[0].body.outfit_tint != m.visitors[2].body.outfit_tint, "safety: the same model comes up in other colours")
	await _end_mission(m)
	m = await _new_mission("clear_roof", true)
	await _mission_fly(m)
	await _frames(2)
	_check(m.armed, "safety: once the line is out, people start coming")
	m.player.kite_landed.emit(m.player)
	await _frames(2)
	_check(m.outcome == 1 and m.outcome_text == m.mission.success_text, "safety: landing in time is done: \"%s\"" % m.outcome_text)
	await _end_mission(m)
	_check(first.distance_to(Vector3(-3.4, 11.6, 4.2)) < 0.5, "safety: they start on the stairs")


func _safety_landing(safety: SafetySettings) -> void:
	print("-- safety: Safe Landing")
	var m := await _new_mission("safe_landing", true)
	var area := m.open_area
	_check(area.size.x > 10.0 and area.size.z > 4.0 and area.end.z < 0.5 and m.find_child("OpenArea", true, false) != null,
		"safety: the roof's open area (%.1f x %.1f m, in front of the clothes line) is marked" % [area.size.x, area.size.z])
	var floor_p := Vector3(area.get_center().x, area.position.y + 0.3, area.get_center().z)
	_check(m.in_open_area(floor_p) and not m.in_open_area(floor_p + Vector3(0, 0, 9)) and not m.in_open_area(floor_p + Vector3.UP * 4.0)
		and not m.in_open_area(Vector3(area.position.x - 0.5, floor_p.y, floor_p.z)),
		"safety: in the open area only over its floor, away from the walls")
	await _mission_fly(m)
	await _frames(2)
	_check(m.armed, "safety: 25 m of line out arms the landing (%.0f m)" % m.player.line_length)
	m.player.kite.touched.emit(m.player.kite, 1.0, Vector3.RIGHT)
	await _frames(2)
	_check(m.outcome == -1 and m.outcome_text == m.mission.fail_text, "safety: touching a wall ends it: \"%s\"" % m.outcome_text)
	await _end_mission(m)
	m = await _new_mission("safe_landing", true)
	await _mission_fly(m)
	await _frames(2)
	m.player.kite.global_position = Vector3(11.0, 0.3, -20.0)
	m.player.kite.touched.emit(m.player.kite, 0.5, Vector3.UP)  # a soft touch on the street
	if m.outcome == 0:
		m.player.kite_landed.emit(m.player)
	await _frames(2)
	_check(m.outcome == -1 and m.outcome_text == m.mission.miss_text,
		"safety: a soft touch in the street isn't a wall; landing there is a miss: \"%s\"" % m.outcome_text)
	await _end_mission(m)
	m = await _new_mission("safe_landing", true)
	await _mission_fly(m)
	await _frames(2)
	m.player.kite.global_position = floor_p
	m.player.kite_landed.emit(m.player)
	await _frames(2)
	_check(m.outcome == 1 and m.outcome_text == "Safe landing. Nice control.", "safety: landing in the open area: \"%s\"" % m.outcome_text)
	await _end_mission(m)
	# Short of line, a landing doesn't count yet.
	m = await _new_mission("safe_landing", true)
	_check(not m.armed and m.phase == Match.Phase.LAUNCH, "safety: before the line is out, nothing counts")
	m.player.kite_landed.emit(m.player)
	await _frames(2)
	_check(m.outcome == 0, "safety: a landing before 25 m of line isn't the mission")
	await _end_mission(m)
	# A crash in the attempt ends it; the pause menu offers a retry and the missions.
	m = await _new_mission("safe_landing", true)
	await _mission_fly(m)
	m.player.kite_crashed.emit(m.player)
	await _frames(2)
	var pause := m.get_node("PauseMenu")
	_check(m.outcome == -1 and m.outcome_text == m.mission.crash_text
		and (pause.get_node("%RestartButton") as Button).text.to_upper() == "RETRY MISSION"
		and (pause.get_node("%KiteButton") as Button).text.to_upper() == "MISSIONS",
		"safety: a crash ends it (\"%s\"); the pause menu has Retry Mission and Missions" % m.outcome_text)
	await _end_mission(m)


func _safety_menu(safety: SafetySettings) -> void:
	print("-- safety: the Safety tab")
	var panel := StoryPanel.new()
	var holder := Control.new()
	holder.theme = load("res://src/ui/theme.tres")
	add_child(holder)
	holder.add_child(panel)
	await _frames(2)
	panel.show_tab("safety")
	panel.refresh()
	await _frames(2)
	var titles: Array[String] = []
	for row in panel.mission_rows:
		titles.append((row.find_children("*", "Label", true, false)[0] as Label).text)
	_check(panel.mission_rows.size() == 4 and panel.mission_rows[0].is_visible_in_tree() and not panel.rows[0].is_visible_in_tree()
		and titles[0] == "Power Line Warning",
		"safety: the Safety tab lists the missions (%s)" % ", ".join(titles))
	var done_shown := (panel._mission_status[0].get_node("done") as Control).visible
	var xp_shown := (panel._mission_status[1].get_node("xp") as Control).visible
	_check(done_shown and xp_shown and panel.focus_target() == panel.mission_rows[1],
		"safety: a done mission has its tick, the others their XP, and the keyboard starts on the first not done")
	panel.show_tab("story")
	await _frames(1)
	_check(panel.rows[0].is_visible_in_tree() and not panel.mission_rows[0].is_visible_in_tree(), "safety: the Story tab is still the chapters")
	holder.queue_free()
	await _frames(1)


func _safety_save(safety: SafetySettings) -> void:
	print("-- safety: saving and the account")
	var rec := PlayerRecord.new()
	rec.complete_mission("clear_roof", safety.xp_reward)
	var cfg := ConfigFile.new()
	rec.save_to(cfg, "player1")
	var back := PlayerRecord.new()
	back.load_from(cfg, "player1")
	_check(back.missions.has("clear_roof") and back.xp == 25, "safety: mission progress is saved in the profile and read back")
	# Queued for the online account, and merged there once.
	var server: RefCounted = LOOPBACK_PROFILES.new()
	Profile.account_id = "acc-s"
	Profile.queue.clear()
	Profile.player(0).reset()
	var r := Profile.complete_mission("safe_landing")
	var entry: Dictionary = Profile.queue[0] if not Profile.queue.is_empty() else {}
	_check(String(r["where"]) == "queued" and String(entry.get("kind", "")) == "mission" and String(entry.get("mission", "")) == "safe_landing",
		"safety: on an account, the mission waits in the queue for the server")
	var res: Dictionary = server.call_rpc("acc-s", "profile_merge", {"entries": [entry, entry,
		{"id": "s-x", "kind": "mission", "mission": "fly_into_wires"}]})
	var statuses: Array[String] = []
	for x: Dictionary in res.get("results", []):
		statuses.append(String(x["status"]))
	var progress: Dictionary = res.get("profile", {})
	_check(statuses == ["added", "repeat", "refused"] and int(progress.get("xp", 0)) == 25,
		"safety: the server adds a mission's XP once and refuses unknown ones (%s)" % ", ".join(statuses))
	# The account's progress taken here keeps the queued mission on top, once.
	Profile.take_account({"xp": 0, "missions": {}})
	_check(Profile.player(0).xp == 25 and Profile.mission_done("safe_landing"), "safety: a queued mission is played on top of the account's progress")
	Profile.queue.clear()
	Profile.account_id = ""


# ---------------------------------------------------------------- rooftop social

func test_social() -> void:
	var social := load("res://tuning/social.tres") as SocialSettings
	# The pools: 12 or more short English lines each, none twice, the brief's examples in.
	var pools_ok := true
	var sizes: Array[String] = []
	for pool: PackedStringArray in [social.cheer_lines, social.tease_lines, social.loss_lines]:
		var seen := {}
		pools_ok = pools_ok and pool.size() >= 12
		for line in pool:
			pools_ok = pools_ok and line.length() <= 40 and not seen.has(line)
			seen[line] = true
			for i in line.length():
				pools_ok = pools_ok and line.unicode_at(i) < 128
		sizes.append(str(pool.size()))
	_check(pools_ok, "social: cheer, tease and loss pools of 12+ short English lines each (%s)" % ", ".join(sizes))
	var all := social.cheer_lines + social.tease_lines + social.loss_lines
	_check("Clean cut!" in all and "Gone with the wind!" in all and "Oho, that was close!" in all
		and "Your kite is in trouble now." in all, "social: the brief's example lines are in the pools")
	# No line again until the whole pool has been said, and never twice in a row.
	var bag := LineBag.new(social.cheer_lines, 7)
	var said: Array[String] = []
	for i in social.cheer_lines.size() * 3:
		said.append(bag.next())
	var rounds_ok := true
	var n := social.cheer_lines.size()
	for r in 3:
		var one := {}
		for i in n:
			one[said[r * n + i]] = true
		rounds_ok = rounds_ok and one.size() == n
	for i in said.size() - 1:
		rounds_ok = rounds_ok and said[i] != said[i + 1]
	_check(rounds_ok, "social: no line repeats until its pool is used up (three rounds of %d)" % n)
	await _social_rooftop(social)
	await _social_field(social)
	# Not in the story or a safety mission (they bring their own people).
	Game.story_chapter = 4
	var story := (load("res://src/match/story_match.tscn") as PackedScene).instantiate() as StoryMatch
	add_child(story)
	await _frames(2)
	var story_none := story.neighbourhood == null
	get_tree().paused = false
	story.queue_free()
	await _frames(2)
	var mission := await _new_mission("clear_roof", true)
	_check(story_none and mission.neighbourhood == null, "social: no neighbours in the story or the safety missions")
	await _end_mission(mission)


## A social match, seen from the match's own camera (the neighbours stand where it looks).
func _social_match(location: String) -> Match:
	var m := await _new_match(location, Game.Prep.NONE)
	await _frames(30)
	return m


func _social_rooftop(social: SocialSettings) -> void:
	print("-- social: the rooftop neighbours")
	var m := await _social_match("rooftop")
	var hood := m.neighbourhood
	if hood == null:
		_fail("social: the rooftop match has neighbours")
		return
	var people: Array[Npc] = hood.people
	var off_roof := true
	var standing := true
	var space := m.get_world_3d().direct_space_state
	for p: Npc in people:
		var pos := p.global_position
		off_roof = off_roof and not (absf(pos.x) < 7.5 and absf(pos.z) < 7.5)
		var ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 0.5)
		var hit := space.intersect_ray(ray)
		standing = standing and not hit.is_empty() and absf((hit["position"] as Vector3).y - pos.y) < 0.1
	_check(people.size() == social.max_people and off_roof and standing,
		"social: %d neighbours stand on the roofs round the player's" % people.size())
	_check(hood.teasers.size() > 0 and hood.teasers.size() < people.size(), "social: some neighbours tease (%d of %d)" % [hood.teasers.size(), people.size()])
	var shown := 0
	for p: Npc in people:
		shown += 1 if hood.bubbles.on_screen(p) else 0
		if Game.flags.has("verbose"):
			print("    %s at %s: %s" % [p.name, p.global_position, "in sight" if hood.bubbles.on_screen(p) else "hidden"])
	_check(shown >= 4, "social: neighbours are in sight of the match camera, not behind walls (%d of %d)" % [shown, people.size()])
	await _frames(60)
	var still := 0
	for p: Npc in people:
		still += 1 if p.body.is_still() else 0
	var headless := DisplayServer.get_name() == "headless"
	_check(still == people.size() or (headless and still == 0),
		"social: idle neighbours stand as baked poses (cheap to draw): %d of %d%s" % [still, people.size(),
		" (headless: no renderer to bake with, they stay skinned)" if headless else ""])
	# The player cuts: everyone cheers, one says a cheer line.
	m.scored.emit(m.player, m.rival)
	await _frames(int((social.reaction_stagger + 0.1) * 60.0))
	var cheering := 0
	for p: Npc in people:
		cheering += 1 if p.body.mood() == "cheer" else 0
	var texts := hood.bubbles.texts()
	var showing := 0
	for p: Npc in people:
		var pose := p.body.still_pose()
		showing += 1 if p.body.current_animation() == "cheer" and (pose == "" or pose.begins_with("cheer")) else 0
	_check(showing == people.size(), "social: they show the cheer (baked poses, or skinned when headless): %d" % showing)
	_check(cheering == people.size() and texts.size() == 1 and texts[0] in social.cheer_lines,
		"social: the player's cut: everyone cheers and one says \"%s\"" % (texts[0] if texts.size() > 0 else ""))
	# Another moment straight away: they react, but no second bubble within the gap.
	m.scored.emit(m.rival, m.player)
	await _frames(int((social.reaction_stagger + 0.1) * 60.0))
	var teasing := 0
	var sulking := 0
	for p: Npc in people:
		teasing += 1 if p.body.mood() == "tease" else 0
		sulking += 1 if p.body.mood() == "sad" else 0
	_check(teasing == hood.teasers.size() and sulking == people.size() - teasing and hood.since_bubble < social.bubble_gap
		and hood.bubbles.texts().size() <= 1 and (hood.bubbles.texts().is_empty() or hood.bubbles.texts()[0] in social.cheer_lines),
		"social: the player loses a kite: %d tease, %d sulk; no new bubble inside %.0f s" % [teasing, sulking, social.bubble_gap])
	# After the gap, a loss brings a tease or a kind line.
	await _frames(int(social.bubble_gap * 60.0) + 5)
	m.scored.emit(m.rival, m.player)
	await _frames(3)
	texts = hood.bubbles.texts()
	_check(texts.size() == 1 and (texts[0] in social.tease_lines or texts[0] in social.loss_lines),
		"social: %.0f s later a loss gets its line: \"%s\"" % [social.bubble_gap, texts[0] if texts.size() > 0 else ""])
	m.queue_free()
	await _frames(2)


func _social_field(social: SocialSettings) -> void:
	print("-- social: the field's spectators")
	var m := await _social_match("field")
	var hood := m.neighbourhood
	_check(hood != null and hood.people.size() == 2 and hood.teasers.is_empty(), "social: two spectators in the field, and they never tease")
	var lines_ok := true
	var moods_ok := true
	var said := 0
	for i in 3:
		hood.since_bubble = INF
		m.scored.emit(m.rival, m.player)
		await _frames(int((social.reaction_stagger + 0.1) * 60.0))
		for t in hood.bubbles.texts():
			lines_ok = lines_ok and t in social.loss_lines
			said += 1
		for p in hood.people:
			moods_ok = moods_ok and p.body.mood() == "sad"
	m.scored.emit(m.player, m.rival)
	await _frames(int((social.reaction_stagger + 0.1) * 60.0))
	for p in hood.people:
		moods_ok = moods_ok and p.body.mood() == "cheer"
	_check(lines_ok and moods_ok and said > 0, "social: field spectators sulk with kind lines at a loss and cheer a win")
	m.queue_free()
	await _frames(2)


# ---------------------------------------------------------------- save

## A Profile of its own (not the autoload), so nothing touches the real save.
func _fresh_profile() -> Node:
	var p: Node = (load("res://src/core/profile.gd") as GDScript).new()
	return p


func _write_text(path: String, body: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(body)
	f.close()


func test_save() -> void:
	var dir := "user://test_save"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := dir + "/profile.cfg"
	var clean := func() -> void:
		for suffix in ["", ".bak", ".broken", ".new"]:
			for f in [path, dir + "/queue.cfg"]:
				if FileAccess.file_exists(f + suffix):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(f + suffix))
	clean.call()

	# A round trip.
	var a := _fresh_profile()
	a.players[0].xp = 1234
	a.players[0].wins = 7
	a.players[0].badges["first_win"] = true
	a.players[1].xp = 50
	a.music_volume = 0.35
	a.skip_walk = true
	a.story_done = 2
	_check(a.write_profile(path) == OK and FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".new"),
		"save: the profile is written (and no half-written file is left)")
	var b := _fresh_profile()
	b.load_profile(path)
	_check(b.profile_read == "file" and b.players[0].xp == 1234 and b.players[0].wins == 7
		and b.players[0].badges.has("first_win") and b.players[1].xp == 50 and is_equal_approx(b.music_volume, 0.35)
		and b.skip_walk and b.story_done == 2,
		"save: it reads back the same (XP, wins, badges, both players, settings, story)")

	# The second save keeps the first as the backup.
	a.players[0].xp = 2000
	a.write_profile(path)
	var bak := ConfigFile.new()
	_check(bak.load(path + ".bak") == OK and int(bak.get_value("player1", "xp", 0)) == 1234,
		"save: each save keeps the one before as profile.cfg.bak")

	# A broken file falls back to the backup and is kept aside.
	_write_text(path, "[player1]\nxp = 99\nthis is [[ not a config file\n\"")
	var c := _fresh_profile()
	c.load_profile(path)
	_check(c.profile_read == "backup" and c.players[0].xp == 1234 and FileAccess.file_exists(path + ".broken"),
		"save: a broken profile loads the backup (XP 1234) and is kept as profile.cfg.broken")
	# The next save over a broken file doesn't make it the backup.
	c.players[0].xp = 1300
	c.write_profile(path)
	bak = ConfigFile.new()
	_check(bak.load(path + ".bak") == OK and int(bak.get_value("player1", "xp", 0)) == 1234,
		"save: saving over a broken file keeps the good backup")

	# Broken with no backup: a fresh profile, no crash.
	clean.call()
	var junk := PackedByteArray([0, 1])
	junk.append_array("garbage{{{".to_utf8_buffer())
	var jf := FileAccess.open(path, FileAccess.WRITE)
	jf.store_buffer(junk)
	jf.close()
	var d := _fresh_profile()
	d.load_profile(path)
	_check(d.profile_read == "none" and d.players[0].xp == 0 and d.players[0].kite_id == PlayerRecord.KITES.starter().id
		and is_equal_approx(d.master_volume, 1.0),
		"save: a broken profile with no backup starts a fresh one")
	_write_text(path, "")
	var d2 := _fresh_profile()
	d2.load_profile(path)
	_check(d2.players[0].xp == 0, "save: an empty profile file starts a fresh one")

	# Wrong types: every value keeps its default, nothing stops.
	clean.call()
	var w := ConfigFile.new()
	w.set_value("meta", "version", "two")
	w.set_value("player1", "xp", "lots")
	w.set_value("player1", "wins", -5)
	w.set_value("player1", "best_survival", [1, 2])
	w.set_value("player1", "kite", 42)
	w.set_value("player1", "history", 7)
	w.set_value("player1", "badges", "first_win")
	w.set_value("player1", "seen", {"a": 1})
	w.set_value("player1", "nosedive_penalty", 9.0)
	w.set_value("player1", "workshop", {"frame": 3, "tail": null})
	w.set_value("player1", "missions", 12)
	w.set_value("player2", "xp", 300.7)
	w.set_value("account", "id", 77)
	w.set_value("settings", "music_volume", "loud")
	w.set_value("settings", "master_volume", 4.0)
	w.set_value("settings", "fullscreen", "yes")
	w.set_value("story", "done", [3])
	w.set_value("rivalry", "week_start", 2026)
	w.set_value("rivalry", "areas", [5, "Old Town"])
	w.set_value("rivalry", "mine", [{"cuts": "many", "wins": 2.0}, "x"])
	w.set_value("rivalry", "last_week", 3)
	w.save(path)
	var e := _fresh_profile()
	e.load_profile(path)
	var p1: PlayerRecord = e.players[0]
	_check(p1.xp == 0 and p1.wins == 0 and is_zero_approx(p1.best_survival) and p1.kite_id == PlayerRecord.KITES.starter().id
		and p1.history.is_empty() and p1.badges.is_empty() and is_equal_approx(p1.nosedive_penalty, 1.0)
		and p1.workshop.get("frame", "x") == "" and p1.missions.is_empty(),
		"save: wrong-typed player values fall back to their defaults (or are clamped)")
	_check(e.players[1].xp == 300 and e.account_id == "" and is_equal_approx(e.music_volume, 0.8)
		and is_equal_approx(e.master_volume, 1.0) and not e.fullscreen and e.story_done == 0,
		"save: wrong-typed settings fall back (volumes clamped to 0-1)")
	var rb: RivalryBoard = e.rivalry
	_check(rb.week_start == "" and rb.areas[0] == "" and rb.areas[1] == "Old Town" and rb.mine[0]["cuts"] == 0
		and rb.mine[0]["wins"] == 2 and rb.mine[0]["wins"] is int,
		"save: the rivalry board keeps only values of the right type")
	_check(p1.level() >= 1 and p1.selected_kite() != null and p1.built_kite() != null,
		"save: a profile read from a broken file still works (level, kite, build)")

	# A version-1 file moves into Player 1.
	clean.call()
	var v1 := ConfigFile.new()
	v1.set_value("progress", "xp", 640)
	v1.set_value("progress", "wins", 3)
	v1.set_value("kites", "selected", PlayerRecord.KITES.starter().id)
	v1.save(path)
	var f := _fresh_profile()
	f.load_profile(path)
	_check(f.players[0].xp == 640 and f.players[0].wins == 3 and f.players[1].xp == 0,
		"save: a version-1 profile moves into Player 1 (XP 640, 3 wins)")
	f.write_profile(path)
	var v2 := ConfigFile.new()
	v2.load(path)
	_check(int(v2.get_value("meta", "version", 0)) == Profile.SAVE_VERSION, "save: it is written back as version %d" % Profile.SAVE_VERSION)

	# The offline queue: written safely, entries without an id dropped, a broken file falls back.
	var qpath := dir + "/queue.cfg"
	var q := _fresh_profile()
	q.queue.append({"id": "m1", "mode": "single"})
	q.write_queue(qpath)
	q.queue.append({"id": "m2", "mode": "single"})
	q.write_queue(qpath)
	_write_text(qpath, "[queue]\nentries = [ {broken")
	var r := _fresh_profile()
	r.read_queue(qpath)
	_check(r.queue.size() == 1 and r.queue[0]["id"] == "m1", "save: a broken offline queue reads its backup (one match waiting)")
	var qc := ConfigFile.new()
	qc.set_value("queue", "entries", [{"mode": "single"}, "x", 5, {"id": "m3"}])
	qc.save(qpath)
	r.read_queue(qpath)
	_check(r.queue.size() == 1 and r.queue[0]["id"] == "m3", "save: queue entries that aren't matches are dropped")

	for n in [a, b, c, d, d2, e, f, q, r]:
		n.free()
	clean.call()


# ---------------------------------------------------------------- input

func test_input() -> void:
	# A gamepad unplugged mid-match lets go of what it held and pauses the match.
	Game.selected_location = "field"
	Game.autopilot = false
	var m := (load("res://src/match/match.tscn") as PackedScene).instantiate() as Match
	add_child(m)
	await _frames(30)
	var pm := m.get_node("PauseMenu") as PauseMenu
	Input.action_press("pull")
	Input.action_press("steer_left", 0.8)
	await get_tree().process_frame
	var held := Input.is_action_pressed("pull") and Input.is_action_pressed("steer_left")
	Input.joy_connection_changed.emit(0, false)
	await get_tree().process_frame
	var info := (pm.get_node("%Info") as Label).text
	_check(held and not Input.is_action_pressed("pull") and not Input.is_action_pressed("steer_left"),
		"input: an unplugged gamepad lets go of pull and steer")
	_check(pm.is_open() and get_tree().paused and info.contains("Gamepad 1 disconnected"),
		"input: an unplugged gamepad pauses the match and says so (\"%s\")" % info.get_slice("\n", 0))
	Input.joy_connection_changed.emit(0, true)
	await get_tree().process_frame
	info = (pm.get_node("%Info") as Label).text
	_check(pm.is_open() and not info.contains("disconnected"), "input: plugged back in, the note goes and the menu waits for Resume")
	pm.resume()
	await get_tree().process_frame
	_check(not get_tree().paused, "input: Resume carries on")
	Input.joy_connection_changed.emit(1, false)
	await get_tree().process_frame
	_check(pm.is_open(), "input: the second pad unplugged pauses too")
	pm.resume()
	Input.joy_connection_changed.emit(1, true)
	m.queue_free()
	await _frames(2)

	# Pausing while the lines are hooked: the duel stands still, then goes on.
	Game.autopilot = true
	Game.flags["weather"] = "clear"
	m = (load("res://src/match/match.tscn") as PackedScene).instantiate() as Match
	add_child(m)
	pm = m.get_node("PauseMenu") as PauseMenu
	var cut_at: Array[float] = [-1.0]
	var paused_at_cut: Array[bool] = [false]
	var frames := 0
	m.cuts.line_cut.connect(func(_v: Flyer, _a: Flyer, _p: Vector3) -> void:
		if cut_at[0] < 0.0:
			cut_at[0] = frames
			pm.open()
			paused_at_cut[0] = get_tree().paused)
	var hooked_paused := false
	var still := true
	var went_on := false
	while cut_at[0] < 0.0 and frames < 60 * 200:
		await get_tree().physics_frame
		frames += 1
		if not hooked_paused and m.phase == Match.Phase.PLAYING and m.cuts.is_engaged(m.player) and m.player.line and m.rival.line:
			hooked_paused = true
			pm.open()
			var h0 := [m.player.line.health, m.rival.line.health]
			var k0 := m.player.kite.global_position
			var t0 := m.time_left
			for i in 90:
				await get_tree().process_frame
			still = is_equal_approx(m.player.line.health, h0[0]) and is_equal_approx(m.rival.line.health, h0[1]) \
				and k0.distance_to(m.player.kite.global_position) < 0.001 and is_equal_approx(m.time_left, t0) \
				and m.cuts.is_engaged(m.player)
			pm.resume()
			for i in 30:
				await get_tree().physics_frame
				frames += 1
			went_on = m.player.line == null or m.rival.line == null or m.time_left < t0
	_check(hooked_paused and still, "input: paused while hooked, the lines' health, the kites and the clock stand still and the hook holds")
	_check(went_on, "input: after Resume the duel goes on")
	_check(cut_at[0] >= 0.0 and paused_at_cut[0], "input: the menu opens on the frame of a cut and pauses the game")
	var slow := Engine.time_scale < 1.0
	for i in roundi((m.cuts.settings.cut_slowmo_seconds + 0.3) * 60.0):
		await get_tree().process_frame
	_check(get_tree().paused and is_equal_approx(Engine.time_scale, 1.0),
		"input: the cut's slow motion ends while paused (was slow: %s), so the menu runs at full speed" % slow)
	pm.resume()
	await _frames(60)
	_check(not get_tree().paused and is_equal_approx(Engine.time_scale, 1.0), "input: after Resume the match runs at full speed")
	m.queue_free()
	Game.flags.erase("weather")
	Game.autopilot = false
	await _frames(2)


# ---------------------------------------------------------------- strong wind

## The shortest distance between the two strings, leaving out `skip` metres from each hand
## (where the cut manager doesn't look either). INF when either has no string.
func _string_gap(a: Flyer, b: Flyer, skip: float) -> float:
	if a.line == null or b.line == null or not a.has_kite_in_air() or not b.has_kite_in_air():
		return INF
	var pa := a.line.points
	var pb := b.line.points
	var best := INF
	for i in pa.size() - 1:
		if pa[i].distance_to(a.hand_position()) < skip:
			continue
		for j in pb.size() - 1:
			if pb[j].distance_to(b.hand_position()) < skip:
				continue
			var c := Geometry3D.get_closest_points_between_segments(pa[i], pa[i + 1], pb[j], pb[j + 1])
			best = minf(best, c[0].distance_to(c[1]))
	return best


func test_storm() -> void:
	# Stronger than any weather in the game (cloudy in kite season gives the field about
	# 9.7 m/s and gusts x1.55).
	var storm := WIND_FIELD.duplicate() as WindSettings
	storm.base_speed = 11.0
	storm.gust_strength = 0.45
	storm.gust_frequency = 5.0
	print("-- storm: AI vs AI in an 11 m/s wind with strong gusts (field spots), %d Hz physics" % Engine.physics_ticks_per_second)
	var loc := await _new_location("field")
	(_world.get_children().filter(func(n: Node) -> bool: return n is Wind)[0] as Wind).settings = storm
	var p := _new_flyer(Vector3.ZERO, LINE_PLAYER)
	var r := _new_flyer(Vector3.ZERO, LINE_RIVAL)
	p.name = "Player"
	r.name = "Rival"
	_place(p, loc.player_spot)
	_place(r, loc.rival_spot)
	var cm := _new_cut_manager(p, r)
	var ais := [_new_ai(p, r, cm), _new_ai(r, p, cm)]
	p.launch_kite()
	r.launch_kite()
	var radius := cm.settings.contact_radius
	var close_frames: Array[int] = [0]
	var missed: Array[int] = [0]
	var finite: Array[bool] = [true]
	var watch := func() -> void:
		var gap := _string_gap(p, r, 3.0)
		if gap < radius * 0.5:
			close_frames[0] += 1
			if not cm.contact_active:
				missed[0] += 1
		for f: Flyer in [p, r]:
			if f.has_kite_in_air() and not f.kite.global_position.is_finite():
				finite[0] = false
	get_tree().physics_frame.connect(watch)
	var res := await _fight(p, r, cm, 120.0, "storm", ais)
	get_tree().physics_frame.disconnect(watch)
	var who: String = (res["victim"] as Flyer).name if res["victim"] else "nobody"
	print("  -> %s cut after %.1f s (crashes %d); strings closer than %.2f m on %d frames, %d of them without contact" % [
		who, res["time"], res["crashes"], radius * 0.5, close_frames[0], missed[0]])
	_check(finite[0], "storm: the kites stay finite in an 11 m/s gusty wind")
	_check(res["victim"] != null, "storm: someone is cut within 120 s (%.1f s)" % res["time"])
	_check(close_frames[0] > 0 and missed[0] == 0,
		"storm: every frame the strings come within half the contact radius is a contact (%d frames, %d missed)" % [close_frames[0], missed[0]])
