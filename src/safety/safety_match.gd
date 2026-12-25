class_name SafetyMatch
extends Match
## A kite-safety mission (the Safety tab next to the story): one flyer, no rival, no clock or
## score. The player launches, the attempt begins once the kite is up, and the mission's rule
## ends it:
##   POWER_LINE      fly power_fly_seconds; the kite or its line near the wires ends it
##   LOW_NEAR_HOMES  fly homes_fly_seconds near the homes; above homes_height_limit there ends it
##   CLEAR_ROOF      people come up the stairs; land before more than crowd_limit stand near you
##   SAFE_LANDING    let out landing_min_line, then land in the roof's open area without
##                   touching a roof or wall
## The mission's wind leans toward its hazard (SafetyMission.wind_turn_deg). Done for the first
## time, it gives SafetySettings.xp_reward XP (Profile.complete_mission). A crash ends the
## attempt (a crash during the launch only costs a new kite). It never leaves a nosedive
## penalty and records no match: no result screen, no rivalry board.

## The attempt is over: `success`, and what to say.
signal attempt_ended(success: bool, text: String)

const SAFETY: SafetySettings = preload("res://tuning/safety.tres")

## The mission flown (Game.safety_mission, else the first).
var mission: SafetyMission
var safety: SafetySettings
## 0 while the attempt runs, 1 done, -1 failed.
var outcome := 0
## What the end said.
var outcome_text := ""
## The XP report of a first success (Profile.complete_mission); empty otherwise.
var report: Dictionary = {}
## Seconds counted toward the goal (in the air, or near the homes).
var counted := 0.0
## How close the hazard is: m to the wires, height near the homes, people near you (-1: none
## yet).
var hazard := -1.0
## True while the hazard is close (the plate warns).
var warning := false
## Near the homes now (Keep Low Near Homes).
var near_homes := false
## Line let out far enough for the landing to count (Safe Landing), or for the crowd to come
## (Clear Rooftop).
var armed := false
## The wires (Power Line Warning), or null.
var power_lines: PowerLines
## People who came up onto the roof (Clear Rooftop).
var visitors: Array[Npc] = []
## The pause menu is open.
var menu_open := false
## Safe Landing's open area (world space, inset from the walls).
var open_area := AABB()
var _homes: Array[AABB] = []
var _crowd_clock := -1.0
var _watched: Kite
var _last_state := Flyer.KiteState.NONE
var _bystanders: Array[Node3D] = []


func _ready() -> void:
	safety = SAFETY
	mission = safety.find(Game.safety_mission)
	if mission == null:
		mission = safety.missions[0]
	Game.selected_location = mission.location
	super._ready()
	var result := get_node_or_null("ResultScreen")
	if result:
		result.queue_free()  # the mission ends with its own card (SafetyUi)
	# No rival: his flyer stays out of sight and out of the world.
	rival.visible = false
	rival.process_mode = Node.PROCESS_MODE_DISABLED
	player.kite_landed.connect(_on_kite_landed)
	_setup_mission()


## Straight to the launch: no walk, no gear check.
func _take_prep() -> Game.Prep:
	return Game.Prep.NONE


## The location's wind, turned so the mission's hazard lies downwind.
func _wind_for(base: WindSettings) -> WindSettings:
	if mission == null or is_zero_approx(mission.wind_turn_deg):
		return base
	var w := base.duplicate() as WindSettings
	w.blow_toward_deg = wrapf(base.blow_toward_deg + mission.wind_turn_deg, -180.0, 180.0)
	return w


## The player's chosen kite and spool, as in a match (the workshop build too).
func _setup_gear() -> void:
	_apply_kite(player, Game.player_kite())
	player.spool_type = Game.player_spool()


## The player's keys (the AI with --autopilot). Nobody flies the rival's kite.
func _setup_pilots() -> void:
	if Game.autopilot:
		_add_ai(player, rival)
	else:
		_add_input(player, "")


## Only the player flies.
func flyers() -> Array[Flyer]:
	return [player]


func human_players() -> Array[Dictionary]:
	return [] if Game.autopilot else [{"flyer": player, "slot": 0, "prefix": "", "kite": player_kite,
		"spool": player.spool_type, "second_colours": false}]


func is_mission() -> bool:
	return true


func uses_weather() -> bool:
	return false  # clear, on the mission's own wind


func can_chase(_flyer: Flyer) -> bool:
	return false


func set_menu_open(open: bool) -> void:
	menu_open = open


func menu_info() -> String:
	return "Safety mission  ·  %s" % mission.title


## A nosedive in a mission isn't carried into a real match.
func penalty_key(flyer: Flyer) -> String:
	return "Safety" + String(flyer.name)


func _on_nosedive_crashed(_flyer: Flyer) -> void:
	pass


## The launch ends once the kite is up; then the mission's rule runs until the end.
func _advance_phase(delta: float) -> void:
	match phase:
		Phase.LAUNCH:
			if player.is_kite_up(settings.launch_ready_line, settings.launch_ready_height):
				_set_phase(Phase.PLAYING)
		Phase.PLAYING:
			_watch_kite()
			match mission.kind:
				SafetyMission.Kind.POWER_LINE:
					_power_step(delta)
				SafetyMission.Kind.LOW_NEAR_HOMES:
					_homes_step(delta)
				SafetyMission.Kind.CLEAR_ROOF:
					_crowd_step(delta)
				SafetyMission.Kind.SAFE_LANDING:
					_landing_step()


## How far along the goal is, 0 to 1.
func progress() -> float:
	match mission.kind:
		SafetyMission.Kind.POWER_LINE:
			return clampf(counted / safety.power_fly_seconds, 0.0, 1.0)
		SafetyMission.Kind.LOW_NEAR_HOMES:
			return clampf(counted / safety.homes_fly_seconds, 0.0, 1.0)
	return 1.0 if outcome > 0 else 0.0


## People standing within crowd_radius of the player (the neighbour already up there too).
func people_near() -> int:
	var n := 0
	var people: Array[Node3D] = _bystanders.duplicate()
	people.append_array(visitors)
	for p in people:
		if is_instance_valid(p) and _flat(p.global_position - player.global_position) <= safety.crowd_radius:
			n += 1
	return n


## End the attempt (once): success gives the mission's XP the first time.
func end_attempt(success: bool, text: String) -> void:
	if outcome != 0:
		return
	outcome = 1 if success else -1
	outcome_text = text
	if success:
		report = Profile.complete_mission(mission.id)
	end_reason = text
	_end(Result.NONE)
	var model := _model_of(player)
	if model:
		model.react("cheer" if success else "sad", 4.0)
	attempt_ended.emit(success, text)


# --- Setting up -----------------------------------------------------------------------

func _setup_mission() -> void:
	match mission.kind:
		SafetyMission.Kind.POWER_LINE:
			power_lines = PowerLines.new()
			power_lines.name = "PowerLines"
			add_child(power_lines)
			if not power_lines.build(location, safety, safety.wire_warn_distance + 2.0):
				push_warning("Safety: no pole arms in %s for the wires" % Game.selected_location)
		SafetyMission.Kind.LOW_NEAR_HOMES:
			for n in location.find_children("Hut*", "", true, false):
				var size: Variant = n.get("size")
				if n is Node3D and size is Vector3 and String(n.name).trim_prefix("Hut").is_valid_int():
					var c := (n as Node3D).global_position
					var s := size as Vector3
					_homes.append(AABB(c - Vector3(s.x, 0.0, s.z) * 0.5, s))
		SafetyMission.Kind.CLEAR_ROOF:
			for n in location.find_children("*", "Node3D", true, false):
				if n is CharacterModel:
					_bystanders.append(n as Node3D)  # the neighbour already on the roof
		SafetyMission.Kind.SAFE_LANDING:
			var a := location.get_node_or_null("Safety/OpenAreaA") as Node3D
			var b := location.get_node_or_null("Safety/OpenAreaB") as Node3D
			if a and b:
				var lo := Vector3(minf(a.global_position.x, b.global_position.x), a.global_position.y,
					minf(a.global_position.z, b.global_position.z))
				var hi := Vector3(maxf(a.global_position.x, b.global_position.x), a.global_position.y,
					maxf(a.global_position.z, b.global_position.z))
				var inset := Vector3(safety.landing_zone_inset, 0.0, safety.landing_zone_inset)
				open_area = AABB(lo + inset, hi - lo - inset * 2.0)
				_draw_open_area()


# --- The rules ----------------------------------------------------------------------

func _power_step(delta: float) -> void:
	if power_lines == null or not player.has_kite_in_air():
		return
	var points := PackedVector3Array([player.kite_position()])
	if player.has_line():
		points.append_array(player.line.points)
	hazard = minf(power_lines.nearest(points), 999.0)
	warning = hazard < safety.wire_warn_distance
	if hazard <= safety.wire_zone_radius:
		end_attempt(false, mission.fail_text)
		return
	counted += delta
	if counted >= safety.power_fly_seconds:
		end_attempt(true, mission.success_text)


func _homes_step(delta: float) -> void:
	if not player.has_kite_in_air():
		near_homes = false
		return
	var k := player.kite_position()
	var ground := location.player_spot.global_position.y
	near_homes = false
	for h in _homes:
		near_homes = near_homes or _flat_to_box(k, h) <= safety.homes_radius
	hazard = k.y - ground
	warning = near_homes and hazard > safety.homes_height_limit - safety.homes_warn_margin
	if near_homes and hazard > safety.homes_height_limit:
		end_attempt(false, mission.fail_text)
		return
	if near_homes:
		counted += delta
		if counted >= safety.homes_fly_seconds:
			end_attempt(true, mission.success_text)


func _crowd_step(delta: float) -> void:
	if not armed and player.has_kite_in_air() and player.line_length >= safety.crowd_min_line:
		armed = true
		_crowd_clock = 0.0
	if _crowd_clock < 0.0:
		return
	_crowd_clock += delta
	var due := safety.crowd_first_arrival + visitors.size() * safety.crowd_arrival_gap
	if visitors.size() < safety.crowd_visitors and _crowd_clock >= due:
		_send_visitor(visitors.size())
	hazard = people_near()
	warning = hazard >= safety.crowd_limit
	if hazard > safety.crowd_limit:
		end_attempt(false, mission.fail_text)


func _landing_step() -> void:
	if player.has_kite_in_air() and player.line_length >= safety.landing_min_line:
		armed = true
	hazard = player.line_length


## Clear Rooftop and Safe Landing: a kite caught in the hand after it flew is a landing in the
## open (the flyer stands there).
func _watch_kite() -> void:
	var state := player.kite_state
	if (_last_state == Flyer.KiteState.FLYING and state == Flyer.KiteState.HELD and armed
			and mission.kind in [SafetyMission.Kind.CLEAR_ROOF, SafetyMission.Kind.SAFE_LANDING]):
		end_attempt(true, mission.success_text)
	_last_state = state
	if player.kite != _watched and is_instance_valid(player.kite):
		_watched = player.kite
		_watched.touched.connect(_on_touched)


## Safe Landing: a touch anywhere but the open floor of the roof (a wall, the stair room, a
## parapet, another roof) ends the attempt. The street counts as a miss when it lands there.
func _on_touched(k: Kite, _speed: float, normal: Vector3) -> void:
	if (k != player.kite or mission.kind != SafetyMission.Kind.SAFE_LANDING or not armed
			or outcome != 0 or player.kite_state != Flyer.KiteState.FLYING):
		return
	var p := k.global_position
	var floor_like := normal.y > 0.6
	if floor_like and (in_open_area(p) or p.y < open_area.position.y - 3.0):
		return  # a landing (or a bounce) on the open floor, or down in the street
	end_attempt(false, mission.fail_text)


func _on_kite_landed(_flyer: Flyer) -> void:
	if outcome != 0 or phase != Phase.PLAYING or not armed:
		return
	match mission.kind:
		SafetyMission.Kind.SAFE_LANDING:
			if in_open_area(player.kite_position()):
				end_attempt(true, mission.success_text)
			else:
				end_attempt(false, mission.miss_text)
		SafetyMission.Kind.CLEAR_ROOF:
			end_attempt(true, mission.success_text)


## True when `p` is over the open area and close to its floor.
func in_open_area(p: Vector3) -> bool:
	if open_area.size == Vector3.ZERO:
		return false
	var lo := open_area.position
	var hi := open_area.end
	return (p.x >= lo.x and p.x <= hi.x and p.z >= lo.z and p.z <= hi.z
		and absf(p.y - lo.y) <= safety.landing_floor_tolerance)


## A crash in the attempt ends it; during the launch it just costs a new kite.
func _on_kite_crashed(flyer: Flyer) -> void:
	kite_crashed.emit(flyer)
	camera.shake(camera.settings.crash_shake)
	if flyer != player:
		return
	if phase == Phase.PLAYING and outcome == 0:
		end_attempt(false, mission.crash_text)
	elif phase != Phase.FINISHED and not respawn_at.has(flyer):
		respawn_at[flyer] = _clock + settings.crash_respawn_delay


# --- People coming up (Clear Rooftop) --------------------------------------------------

const VISITOR_LOOKS := [["helper_boy", Color(0.72, 0.86, 1.0)], ["rival_kid", Color.WHITE],
	["helper_boy", Color(1.0, 0.9, 0.62)], ["rival_kid", Color(0.7, 1.0, 0.8)],
	["helper_boy", Color(1.0, 0.75, 0.75)], ["rival_kid", Color(0.85, 0.8, 1.0)]]


func _send_visitor(i: int) -> void:
	var spots := location.get_node_or_null("Safety/CrowdSpots")
	var path := location.walk_points()
	if path.size() < 2:
		return
	if i == 0:
		_open_door()
	path.remove_at(path.size() - 1)  # the walk ends at the player's spot: theirs is elsewhere
	if spots and i < spots.get_child_count():
		path.append((spots.get_child(i) as Node3D).global_position)
	var look: Array = VISITOR_LOOKS[i % VISITOR_LOOKS.size()]
	var npc := Npc.make(String(look[0]))
	npc.body.outfit_tint = look[1]
	npc.walk_speed = safety.visitor_walk_speed
	npc.name = "Visitor%d" % (i + 1)
	add_child(npc)
	npc.global_position = path[0]
	npc.walk(path)
	npc.arrived.connect(func(n: Npc) -> void: n.face(player.global_position))
	visitors.append(npc)


## The stair door swings open (and stays open) for the people coming up.
func _open_door() -> void:
	var door := location.walk_door
	if door == null:
		return
	var size: Variant = door.get("size")
	var half := (size as Vector3).x * 0.5 if size is Vector3 else 0.5
	var xf := door.global_transform
	var room := location.walk_points()[0]
	var best := xf
	var far := -1.0
	for side: float in [1.0, -1.0]:
		var hinge := xf.origin + xf.basis.x.normalized() * half
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var t := Transform3D(turn * xf.basis, hinge + turn * (xf.origin - hinge))
		var d := _flat(t.origin - room)
		if d > far:
			far = d
			best = t
	door.global_transform = best


# --- Drawing --------------------------------------------------------------------------

## The open area's outline on the roof floor (Safe Landing).
func _draw_open_area() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = safety.zone_color
	var w := safety.zone_line_width
	var lo := open_area.position + Vector3.UP * 0.025
	var s := open_area.size
	var bars := [[Vector3(s.x * 0.5, 0, 0), Vector3(s.x + w, 0.01, w)], [Vector3(s.x * 0.5, 0, s.z), Vector3(s.x + w, 0.01, w)],
		[Vector3(0, 0, s.z * 0.5), Vector3(w, 0.01, s.z + w)], [Vector3(s.x, 0, s.z * 0.5), Vector3(w, 0.01, s.z + w)]]
	var outline := Node3D.new()
	outline.name = "OpenArea"
	add_child(outline)
	for bar: Array in bars:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = bar[1]
		mi.mesh = box
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outline.add_child(mi)
		mi.global_position = lo + (bar[0] as Vector3)


func _model_of(f: Flyer) -> CharacterModel:
	for c in f.get_children():
		if c is CharacterModel:
			return c as CharacterModel
	return null


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


## Flat distance from `p` to the walls of box `b` (0 inside it).
static func _flat_to_box(p: Vector3, b: AABB) -> float:
	var dx := maxf(maxf(b.position.x - p.x, p.x - b.end.x), 0.0)
	var dz := maxf(maxf(b.position.z - p.z, p.z - b.end.z), 0.0)
	return Vector2(dx, dz).length()
