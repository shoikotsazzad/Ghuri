class_name KiteChase
extends Node
## A cut kite chased by its flyer (someone playing: the AI keeps its respawn). Added by the
## Match when a line is cut and the fight goes on.
##   WATCH    the kite tumbles free on the wind for a moment while its flyer watches it go;
##            then it glides down to a landing spot (on the street, a roof or open ground)
##            on a smooth curve, swinging and rocking like a falling leaf, never through a
##            wall. The cut string trails from it.
##   RUN      the flyer runs after it along the location's chase route (on the rooftop back
##            to the stair door), or straight there in the field. Holding bike rides the bike
##            on the road (in the street, or anywhere on open ground).
##   DOOR     at the stair door a wipe takes them out of the street door downstairs (two
##            players share the screen, so the runner just goes out of sight for a moment).
##   WAIT     at the landing spot, until the kite is down; once it is low enough the runner
##            catches it out of the air (the loose line comes in with it).
##   RECOVER  holding pull reels in the loose line, packs the kite into the hand and gets
##            ready to launch again (recovery_time in all).
##   RETURN   a wipe back to the spot; `finished` tells the Match, which puts the kite down
##            for the launch.
##   DONE     over (or cancelled when the match ended).
## Gameplay code: it moves the flyer and the kite, and the HUD and the camera only read it.

signal finished(chase: KiteChase)
## The chase moved on to `new_stage` (for sounds, the HUD and tests).
signal stage_changed(chase: KiteChase, new_stage: Stage)

enum Stage { WATCH, RUN, DOOR, WAIT, RECOVER, RETURN, DONE }

## Height of a lying kite's centre above the floor, m (geometry; as Flyer.LIE_HEIGHT).
const LIE_HEIGHT := 0.06

var flyer: Flyer
var settings: ChaseSettings
var location: Location
## True for the flyer at the rival's spot (player 2 in a local match): their own route.
var from_rival_spot := false
## Where the flyer stands to fly (they are taken back here).
var home := Transform3D.IDENTITY
var kite: Kite
## The string still tied to the falling kite (faded once the kite is down), or null.
var piece: KiteLine
## Where the kite comes down, on the floor.
var spot := Vector3.ZERO
var stage := Stage.WATCH
## Seconds in the current stage.
var stage_time := 0.0
## Seconds since the cut.
var elapsed := 0.0
## Seconds from the cut until the kite was back in hand and ready (the recovery time), or -1.
var recovered_in := -1.0
## The recovery so far, 0..1 (while pull is held at the kite).
var progress := 0.0
## The kite has come down on its spot (or was caught).
var landed := false
## The runner was there first and caught the kite out of the air.
var caught := false
## Riding the bike right now.
var riding := false
## The runner's speed, m/s.
var speed := 0.0
## Wipe the screen at the door and on the way back (single player; two players share it).
var wipes := true
## Nobody at the keys (autopilot runs with --chase): the recovery runs by itself, and
## `auto_bike` rides wherever the bike is allowed.
var auto := false
var auto_bike := false
## How many times the flyer was moved in one go (the door, the way back): the camera cuts
## instead of swooping.
var jumps := 0

var _route := PackedVector3Array()
var _index := 1
var _street := PackedVector3Array()
var _has_door := false
var _door := Transform3D.IDENTITY
## Past the street door, or anywhere in a place with no route: the bike may be ridden.
var _on_road := false
var _waiting := false
var _hide_left := 0.0
var _bike: ChaseBike
# The glide: a cubic Bezier from where the kite was to the spot.
var _gliding := false
var _g0 := Vector3.ZERO
var _g1 := Vector3.ZERO
var _g2 := Vector3.ZERO
var _g3 := Vector3.ZERO
var _glide_time := 1.0
var _glide_t := 0.0
var _glide_from := Basis.IDENTITY
var _boost_from := 1.0
var _side := Vector3.RIGHT
var _yaw := 0.0
var _string_left := 0.0


func _ready() -> void:
	# Move the flyer before it places a carried kite and before the camera looks.
	process_physics_priority = -20


## Start the chase of `cut` (from Flyer.take_cut_kite()). `taken` lists landing spots
## already used by another chase, so two kites don't come down on top of each other.
func begin(cut: Dictionary, taken := PackedVector3Array()) -> void:
	kite = cut.get("kite") as Kite
	piece = cut.get("line") as KiteLine
	home = flyer.global_transform
	if kite:
		_yaw = atan2(kite.global_basis.y.x, kite.global_basis.y.z)
		_pick_spot(taken)
	var route := location.chase_route(from_rival_spot) if location else {}
	_has_door = route.get("has_door", false)
	_door = route.get("door", Transform3D.IDENTITY)
	_street = route.get("street", PackedVector3Array())
	_route = PackedVector3Array([flyer.global_position])
	if _has_door:
		_route.append_array(route.get("way_out", PackedVector3Array()))
	else:
		_route.append_array(_street)
		_route.append(_approach_point(_route[_route.size() - 1]))
		_on_road = true
	_set_stage(Stage.WATCH)


## The match ended during the chase: the flyer is put back at their spot at once (behind a
## wipe in single player) and the kite goes away. No `finished`.
func cancel() -> void:
	if stage == Stage.DONE:
		return
	_set_stage(Stage.DONE)
	if is_instance_valid(kite) and kite != flyer.kite:
		kite.queue_free()
	elif flyer.kite_state == Flyer.KiteState.CARRIED:
		flyer.remove_kite()
	_free_string()
	var away := home.origin.distance_to(flyer.global_position) > 0.5
	if wipes and away:
		UiFx.wipe(_put_home)
	else:
		_put_home()


## Flat distance from the flyer to the kite (or its landing spot), m.
func distance() -> float:
	var target := kite_point()
	return Vector2(target.x - flyer.global_position.x, target.z - flyer.global_position.z).length()


## Where the kite is now (its spot once it is down or picked up).
func kite_point() -> Vector3:
	if is_instance_valid(kite) and kite != flyer.kite:
		return kite.global_position
	return spot


## True while the bike may be ridden (in the street, or anywhere in the field).
func can_ride() -> bool:
	return stage == Stage.RUN and _on_road


## True while the flyer is off their spot (running, at a door, at the kite).
func is_away() -> bool:
	return stage in [Stage.RUN, Stage.DOOR, Stage.WAIT, Stage.RECOVER]


## Which step of the recovery is under way: 0 reel in the loose line, 1 pack the kite,
## 2 ready to launch again.
func recovery_step() -> int:
	if progress < settings.reel_share:
		return 0
	return 1 if progress < settings.pack_share else 2


func _set_stage(s: Stage) -> void:
	stage = s
	stage_time = 0.0
	stage_changed.emit(self, s)


func _physics_process(delta: float) -> void:
	if stage == Stage.DONE:
		return
	elapsed += delta
	stage_time += delta
	_update_kite(delta)
	if _hide_left > 0.0:
		_hide_left -= delta
		if _hide_left <= 0.0:
			_show_flyer(true)
	if elapsed > settings.give_up_time and stage in [Stage.WATCH, Stage.RUN, Stage.WAIT]:
		# Something kept the runner from the kite: carry on as if it were picked up.
		if is_instance_valid(kite) and kite != flyer.kite:
			kite.queue_free()
		_free_string()
		_go_back()
		return
	match stage:
		Stage.WATCH:
			flyer.travel = Flyer.Travel.NONE
			if stage_time >= settings.start_delay:
				flyer.drop_hand_piece()
				_set_stage(Stage.RUN)
		Stage.RUN:
			_run(delta)
		Stage.DOOR:
			flyer.travel = Flyer.Travel.NONE
			_ride(false)
		Stage.WAIT:
			_face(spot, delta)
			if not landed and _gliding and kite.global_position.y - spot.y <= settings.catch_height:
				_catch()
			if landed:
				_set_stage(Stage.RECOVER)
		Stage.RECOVER:
			_recover(delta)
		Stage.RETURN:
			pass


# --- The runner ---------------------------------------------------------------

func _run(delta: float) -> void:
	var want := auto_bike if auto else flyer.want_bike
	var ride := want and _on_road
	var target := settings.bike_speed if ride else settings.run_speed
	speed = move_toward(speed, target, settings.speed_change * delta)
	_ride(ride)
	flyer.travel = Flyer.Travel.RIDE if ride else Flyer.Travel.RUN
	var p := flyer.global_position
	var step := speed * delta
	while step > 0.0 and _index < _route.size():
		var b := _route[_index]
		var to := _flat(b - p)
		if to.length() <= step:
			step -= to.length()
			p = b
			_index += 1
		else:
			var a := _route[_index - 1]
			p += to.normalized() * step
			var seg := _flat(b - a).length()
			var t := 1.0 - _flat(b - p).length() / seg if seg > 1e-4 else 1.0
			p.y = lerpf(a.y, b.y, t)
			step = 0.0
	var moved := _flat(p - flyer.global_position).length()
	var heading := _flat(p - flyer.global_position)
	flyer.global_position = p
	if _bike:
		_bike.roll(moved)
	if heading.length_squared() > 1e-8:
		var face := Basis.looking_at(heading.normalized(), Vector3.UP)
		flyer.global_basis = flyer.global_basis.orthonormalized().slerp(face, 1.0 - exp(-settings.turn_rate * delta))
	if _index < _route.size():
		return
	speed = 0.0
	_ride(false)
	if _has_door and not _on_road:
		_set_stage(Stage.DOOR)
		_through_door_soon()
	else:
		flyer.travel = Flyer.Travel.NONE
		_set_stage(Stage.RECOVER if landed else Stage.WAIT)


## Out through the stair door: a wipe (or a moment out of sight) to the street door.
func _through_door_soon() -> void:
	if wipes:
		UiFx.wipe(_through_door)
	else:
		_show_flyer(false)
		_hide_left = settings.door_time
		_through_door()


func _through_door() -> void:
	if stage != Stage.DOOR:
		return
	_on_road = true
	_route = PackedVector3Array([_door.origin])
	_route.append_array(_street)
	_route.append(_approach_point(_route[_route.size() - 1]))
	_index = 1
	# Out of the street door, facing the way on.
	var out := _flat(_route[1] - _door.origin)
	var face := Basis.looking_at(out.normalized(), Vector3.UP) if out.length() > 1e-3 else _door.basis
	flyer.global_transform = Transform3D(face, _door.origin)
	jumps += 1
	_set_stage(Stage.RUN)


## Where the runner stops: short of the spot, on the side they come from.
func _approach_point(from: Vector3) -> Vector3:
	var back := _flat(from - spot)
	if back.length() < 1e-3:
		return spot
	return spot + back.normalized() * minf(settings.stop_distance, back.length())


func _face(target: Vector3, delta: float) -> void:
	var to := _flat(target - flyer.global_position)
	if to.length_squared() < 1e-4:
		return
	var face := Basis.looking_at(to.normalized(), Vector3.UP)
	flyer.global_basis = flyer.global_basis.orthonormalized().slerp(face, 1.0 - exp(-settings.turn_rate * delta))


func _ride(on: bool) -> void:
	riding = on
	if on and _bike == null:
		_bike = ChaseBike.new()
		_bike.name = "ChaseBike"
		flyer.add_child(_bike)
	if _bike:
		_bike.visible = on
	flyer.bike = _bike if on else null


func _show_flyer(on: bool) -> void:
	var body := flyer.get_node_or_null("Character") as Node3D
	if body:
		body.visible = on
	if _bike:
		_bike.visible = on and riding


# --- The recovery -------------------------------------------------------------

func _recover(delta: float) -> void:
	_face(spot, delta)
	var holding := auto or flyer.pull
	if holding:
		progress = minf(progress + delta / settings.recovery_time, 1.0)
	var step := recovery_step()
	flyer.travel = Flyer.Travel.GATHER if step == 0 and holding else Flyer.Travel.NONE
	if step >= 1 and is_instance_valid(kite) and kite != flyer.kite:
		# Picked up: the kite goes into the hand, carried at the side as on the walk.
		_free_string()
		flyer.receive_kite(kite)
	if flyer.kite == kite and is_instance_valid(kite):
		var pack := clampf((progress - settings.reel_share) / maxf(settings.pack_share - settings.reel_share, 0.01), 0.0, 1.0)
		kite.pack_shrink = lerpf(1.0, flyer.launch_settings.carry_scale, smoothstep(0.0, 1.0, pack))
	if progress >= 1.0:
		recovered_in = elapsed
		_go_back()


## Caught out of the air: into the hand at once, the loose line with it.
func _catch() -> void:
	_gliding = false
	landed = true
	caught = true
	_free_string()
	progress = settings.reel_share
	flyer.receive_kite(kite)


func _go_back() -> void:
	_set_stage(Stage.RETURN)
	flyer.travel = Flyer.Travel.NONE
	_ride(false)
	if wipes:
		UiFx.wipe(_arrive_home)
	else:
		_arrive_home()


func _arrive_home() -> void:
	if stage != Stage.RETURN:
		return
	_put_home()
	_set_stage(Stage.DONE)
	finished.emit(self)


func _put_home() -> void:
	flyer.global_transform = home
	flyer.face_downwind()
	flyer.travel = Flyer.Travel.NONE
	jumps += 1
	_ride(false)
	if _bike:
		_bike.queue_free()
		_bike = null
	flyer.bike = null
	_hide_left = 0.0
	_show_flyer(true)


# --- The falling kite -----------------------------------------------------------

## The landing spot nearest the kite's ground point moved spot_lead downwind (not one another
## chase took); with no spots, the floor below that point.
func _pick_spot(taken: PackedVector3Array) -> void:
	var down := Wind.current.mean_direction() if Wind.current else Vector3.FORWARD
	var aim := kite.global_position + _flat(down).normalized() * settings.spot_lead
	var best := INF
	var found := false
	for p in (location.landing_points() if location else PackedVector3Array()):
		var used := false
		for q in taken:
			if q.distance_to(p) < 1.0:
				used = true
		var d := _flat(p - aim).length() + (1000.0 if used else 0.0)
		if d < best:
			best = d
			spot = p
			found = true
	if not found:
		spot = Vector3(aim.x, _floor_y(aim), aim.z)


func _update_kite(delta: float) -> void:
	if not is_instance_valid(kite) or kite == flyer.kite:
		return
	if not _gliding and not landed and elapsed >= settings.drift_free_time:
		_start_glide()
	if _gliding:
		_glide_step(delta)
	_update_string(delta)


func _start_glide() -> void:
	_gliding = true
	var v := kite.linear_velocity.limit_length(8.0)
	_glide_from = kite.global_basis.orthonormalized()
	_boost_from = kite.visual_boost
	kite.set_held(true)
	_g0 = kite.global_position
	_g3 = spot + Vector3.UP * LIE_HEIGHT
	var span := _g0.distance_to(_g3)
	_glide_time = clampf(span * 1.15 / settings.drift_speed, settings.glide_time_range.x, settings.glide_time_range.y)
	var flat := _flat(_g3 - _g0)
	_side = flat.normalized().cross(Vector3.UP) if flat.length() > 0.1 else Vector3.RIGHT
	_g1 = _g0 + (v * _glide_time / 3.0).limit_length(span * 0.4)
	var fall := maxf(_g0.y - _g3.y, 0.0)
	# The last part comes down from above the spot; lift the middle until nothing is in the way.
	for lift in 6:
		_g2 = _g3 + Vector3.UP * (maxf(4.0, fall * 0.35) + lift * settings.glide_lift_step)
		var g1 := _g1 + Vector3.UP * (lift * settings.glide_lift_step * 0.5)
		if _clear_glide(g1):
			_g1 = g1
			break


## True when the glide through these control points hits nothing on the way down.
func _clear_glide(g1: Vector3) -> bool:
	var space := kite.get_world_3d().direct_space_state
	var prev := _g0
	for i in range(1, 17):
		var s := i / 16.0
		var p := _bezier(_g0, g1, _g2, _g3, s)
		if i == 16:
			p += Vector3.UP * 0.5  # the floor at the spot is meant to be hit
		var q := PhysicsRayQueryParameters3D.create(prev, p, 1)
		if not space.intersect_ray(q).is_empty():
			return false
		prev = p
	return true


func _glide_step(delta: float) -> void:
	_glide_t = minf(_glide_t + delta / _glide_time, 1.0)
	var s := _glide_t
	var env := sin(PI * s)
	var swing := sin(TAU * elapsed / settings.sway_period)
	var pos := _bezier(_g0, _g1, _g2, _g3, s) + _side * swing * settings.sway_amplitude * env
	# Falling leaf: flat to the sky, rocking with the swing, turning slowly; flat at the end.
	_yaw += deg_to_rad(settings.turn_deg) * delta * (1.0 - s)
	var nose := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var face := Vector3.UP.rotated(nose, deg_to_rad(settings.rock_deg) * swing * env)
	var leaf := Basis(nose.cross(face), nose, face).orthonormalized()
	var settle := smoothstep(0.0, 0.25, s)
	kite.move_to(Transform3D(_glide_from.slerp(leaf, settle), pos))
	kite.visual_boost = lerpf(_boost_from, 0.0, smoothstep(0.3, 1.0, s))
	if s >= 1.0:
		_gliding = false
		landed = true
		_string_left = settings.string_fade_time


func _update_string(delta: float) -> void:
	if not is_instance_valid(piece):
		return
	if piece.pin_end:
		piece.end_anchor = kite.bridle_position()
	if landed:
		piece.pin_end = false
		_string_left -= delta
		# loose_time 3..6 fades the string out (KiteLine).
		piece.loose_time = 3.0 + 3.0 * clampf(1.0 - _string_left / settings.string_fade_time, 0.0, 1.0)
		if _string_left <= 0.0:
			_free_string()
			return
	piece.simulate(delta)


func _free_string() -> void:
	if is_instance_valid(piece):
		piece.queue_free()
	piece = null


func _floor_y(p: Vector3) -> float:
	var world := flyer.get_world_3d() if flyer else null
	if world == null:
		return 0.0
	var hit := world.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 200.0, 1))
	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0


static func _bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, s: float) -> Vector3:
	var u := 1.0 - s
	return a * (u * u * u) + b * (3.0 * u * u * s) + c * (3.0 * u * s * s) + d * (s * s * s)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
