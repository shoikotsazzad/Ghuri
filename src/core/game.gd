extends Node
## Global game flow (autoload "Game"): selected location, scene changes and
## command-line flags. Saved progress and settings live in the Profile autoload.
##
## Command-line flags go after `--`, for example
##   Godot --path . res://src/match/match.tscn -- --location=field --autopilot
##   --location=rooftop|field   location used by the match
##   --autopilot                the AI also flies the player's kite (demos, soak tests)
##   --screenshot=4,10,25       save viewport screenshots at these times (seconds since start)
##   --screenshot-dir=PATH      folder for screenshots (default user://screenshots)
##   --quit-at=SECONDS          quit after this many seconds (for captures and soak tests)
##   --helper-launch            start every kite with a helper holding it downwind
##   --match-seconds=N          dev: a shorter match clock (to watch the pack-up)
##   --camera=px,py,pz,tx,ty,tz[,fov]  dev: fixed camera in the player's frame
##                              (x right, y up, -z downwind), for close-up screenshots
##   --kite=ID                  fly this kite (an id from tuning/kites.tres), even if locked
##                              (--kite2=ID: player 2's kite in a local two-player match)
##   --spool=ID                 fly with this spool (an id from tuning/spools.tres), even if locked
##                              (--spool2=ID: player 2's spool)
##   --hide-hud                 dev: no HUD (clean screenshots)
##   --face=happy|focused|sad|none  dev: every character wears this expression (close-ups)
##   --menu-panel=start|mode|two|profile|settings|licences|story|safety  dev: open this main-menu panel at once
##                              (mode: single or two players; two: where two players fly)
##   --pause-at=SECONDS         dev: open the pause menu at this time (screenshots)
##   --dev-xp=N                 dev: pretend the profile has N XP (nothing is saved)
##   --date=YYYY-MM-DD          dev: pretend it's this date, for the festivals (nothing is saved)
##   --festival-tab             dev: the kite shop opens on the festival kites
##   --prep[=gear]              dev: start a match run straight from the scene with the walk to
##                              the spot and the gear check (=gear: the gear check only)
##   --dev-press=pull@12,p2_pull@12.5  dev: press (and let go of) input actions at these times
##   --frame-stats=T0-T1        dev: vsync off, and print the frame times between T0 and T1 s
##   --frame-log=MS             dev: with --frame-stats, also print each frame slower than MS
##   --perf-off=a,b             dev: turn parts off for frame-time comparisons (see _perf_off)
##                              (mean, 95th and 99th percentile, worst)
##   --no-neighbours            dev: nobody on the other roofs (frame time without them)
##   --weather=clear|cloudy     dev: this weather (otherwise drawn per match, tuning/weather.tres)
##                              (seconds since start), as real input events: drives menus and
##                              the gear check for screenshots and tests
##   --online-login=NAME        dev: log in at start as test account NAME (a device login; makes
##                              it on the local server the first time). Nothing is saved
##   --online-demo              dev: the online screen with sample friends and an invite, no server
##   --online-view=login|waiting  dev: open the online screen on this view (screenshots)
##   --safety-mission=ID        the safety mission flown by src/match/safety_match.tscn run from
##                              the editor or a test (an id from tuning/safety.tres)
##   --story-chapter=N          the story match (src/match/story_match.tscn run from the editor
##                              or a test) starts at chapter N

const MENU_SCENE := "res://src/ui/main_menu.tscn"
const KITE_SELECT_SCENE := "res://src/ui/kite_select.tscn"
const MATCH_SCENE := "res://src/match/match.tscn"
## Local two-player: the setup screen (both players pick kites) and the match.
const LOCAL_SETUP_SCENE := "res://src/ui/local_setup.tscn"
const RIVALRY_SCENE := "res://src/ui/rivalry_screen.tscn"
const LOCAL_MATCH_SCENE := "res://src/match/local_match.tscn"
const ONLINE_MENU_SCENE := "res://src/ui/online/online_menu.tscn"
const ONLINE_MATCH_SCENE := "res://src/match/online_match.tscn"
## The story: five chapters on the rooftop, one real step each.
const STORY_MATCH_SCENE := "res://src/match/story_match.tscn"
## A kite-safety mission (the Safety tab next to the story).
const SAFETY_MATCH_SCENE := "res://src/match/safety_match.tscn"
const KITES: KiteCatalog = preload("res://tuning/kites.tres")
const LOCATIONS := {
	"rooftop": {"name": "Rooftop", "title": "Town Rooftop", "scene": "res://src/world/locations/rooftop_town.tscn"},
	"field": {"name": "Field", "title": "Village Field", "scene": "res://src/world/locations/field_village.tscn"},
}

## What comes before a match: nothing (a restart or Play Again), the gear check (a new kite
## chosen from a match), or the walk to the spot and then the gear check (from the menu).
enum Prep { NONE, GEAR, FULL }

var selected_location := "rooftop"
## What comes before the next match (taken by the match as it starts).
var next_prep := Prep.NONE
var autopilot := false
## --perf-off has been applied.
var _perf_off_done := false
## --prep has given its walk and gear check (to the first match).
var _prep_flag_used := false
## True when the kite shop was opened from a match (pause menu or result screen): choosing a
## kite then starts a new match.
var kite_select_from_match := false
## The kite shop opens on the festival kites (from the main menu's festival banner).
var kite_select_festival := false
## The story chapter to play (1 = the first). The story match starts here and moves it on as
## chapters finish, so a restart replays the chapter you're on.
var story_chapter := 1
## The safety mission to fly (an id from tuning/safety.tres).
var safety_mission := ""
## The panel the main menu opens with when it loads ("story": the chapter list, "safety": the
## safety missions); taken by the menu.
var menu_panel := ""
var flags: Dictionary = {}
## Handling lost in the next match after a nosedive crash, by flyer node name (fraction).
var _penalties: Dictionary = {}

var _clock := 0.0
var _screenshot_times: Array[float] = []
var _screenshot_dir := "user://screenshots"
var _quit_at := -1.0
var _stats_from := 0.0
var _stats_to := -1.0
var _last_frame_usec := 0
var _frame_ms: PackedFloat32Array = []
## --frame-log: the probes round each frame's process and physics steps (FrameProbe).
var _probe_first: FrameProbe
var _probe_last: FrameProbe
var _stats_sums: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
## The loudest the Master bus got over the frame-stats window, dBFS, and how many frames it
## went over -1 dBFS.
var _audio_peak := -200.0
var _audio_hot := 0
## --dev-press: [{"t": seconds, "action": name}], soonest first.
var _presses: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()


## A nosedive crash: this flyer handles worse next match (the bigger penalty wins). A
## player's penalty is kept in their saved profile record; the AI's only until the game closes.
func add_penalty(who: String, amount: float) -> void:
	var index := player_index(who)
	if index >= 0:
		Profile.add_penalty(index, amount)
		return
	_penalties[who] = maxf(float(_penalties.get(who, 0.0)), amount)


## The penalty this flyer carries into the match starting now (cleared once taken).
func take_penalty(who: String) -> float:
	var index := player_index(who)
	if index >= 0:
		return Profile.take_penalty(index)
	var p := float(_penalties.get(who, 0.0))
	_penalties.erase(who)
	return p


## Which profile record a flyer node belongs to: 0 for "Player" (player 1), 1 for "Player2",
## -1 for the AI rival.
static func player_index(who: String) -> int:
	match who:
		"Player", "Player1":
			return 0
		"Player2":
			return 1
	return -1


func _exit_tree() -> void:
	# Static caches outlive the scene tree; empty them so nothing is reported as leaked.
	Sfx.clear()


func _parse_args() -> void:
	# The flags are for development (tests, screenshots, pretend XP, forced cuts): a release
	# build takes none of them.
	if not OS.is_debug_build():
		return
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		flags[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if flags.has("location") and LOCATIONS.has(flags["location"]):
		selected_location = flags["location"]
	autopilot = flags.has("autopilot")
	if flags.has("safety-mission"):
		safety_mission = String(flags["safety-mission"])
	if flags.has("story-chapter"):
		story_chapter = maxi(String(flags["story-chapter"]).to_int(), 1)
	if flags.has("screenshot"):
		for t in String(flags["screenshot"]).split(","):
			_screenshot_times.append(t.to_float())
		_screenshot_times.sort()
	if flags.has("screenshot-dir"):
		_screenshot_dir = flags["screenshot-dir"]
	if flags.has("quit-at"):
		_quit_at = String(flags["quit-at"]).to_float()
	if flags.has("frame-stats"):
		var span := String(flags["frame-stats"]).split("-")
		if span.size() == 2:
			_stats_from = span[0].to_float()
			_stats_to = span[1].to_float()
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if flags.has("dev-press"):
		for item in String(flags["dev-press"]).split(",", false):
			var parts := item.split("@")
			if parts.size() == 2:
				_presses.append({"t": parts[1].to_float(), "action": parts[0]})
		_presses.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["t"] < b["t"])


func _process(delta: float) -> void:
	_clock += delta
	if _stats_to > 0.0:
		_frame_stats()
	if flags.has("perf-off") and not _perf_off_done and _clock > 3.0:
		_perf_off_done = true
		_perf_off(String(flags["perf-off"]).split(",", false))
	if not _screenshot_times.is_empty() and _clock >= _screenshot_times[0]:
		var t: float = _screenshot_times.pop_front()
		_save_screenshot("shot_%05.1fs.png" % t)
	while not _presses.is_empty() and _clock >= float(_presses[0]["t"]):
		press_action(String(_presses.pop_front()["action"]))
	if _quit_at > 0.0 and _clock >= _quit_at:
		_quit_at = -1.0
		get_tree().quit()


## --perf-off=a,b,...: dev, for frame-time comparisons. Turns parts of the scene off 3 s in:
## shadows, trees, scatter, people, glow, fog, contact (contact shadows), flags, lines, sky
## (the festival sky's far kites).
func _perf_off(parts: PackedStringArray) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	for n in root.find_children("*", "", true, false):
		if n is DirectionalLight3D and parts.has("shadows"):
			(n as DirectionalLight3D).shadow_enabled = false
		elif n is TreeProp and parts.has("trees"):
			(n as Node3D).visible = false
		elif n is ScatterProp and parts.has("scatter"):
			(n as Node3D).visible = false
		elif n is CharacterModel and (parts.has("people") or parts.has(CharacterModel.Role.keys()[(n as CharacterModel).role].to_lower())):
			(n as Node3D).visible = false  # people, or one role: flyer, helper, spectator
		elif n is CharacterModel and parts.has("outline"):
			_drop_outlines(n)
		elif n is ContactShadow and parts.has("contact"):
			(n as Node3D).visible = false
		elif n is FlagProp and parts.has("flags"):
			(n as Node3D).visible = false
		elif n is KiteLine and parts.has("lines"):
			(n as Node3D).visible = false
		elif n is FestivalSky and parts.has("sky"):
			(n as Node3D).visible = false
		elif n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if parts.has("glow"):
				env.glow_enabled = false
			if parts.has("fog"):
				env.fog_enabled = false
	print("[Game] perf-off: %s" % ", ".join(parts))


## --perf-off=outline: the characters' outline pass off (their baked poses too).
func _drop_outlines(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var mat := mi.get_active_material(i)
			if mat:
				mat.next_pass = null
	for c in n.get_children(true):
		_drop_outlines(c)


## --frame-stats: real time between frames, collected between _stats_from and _stats_to.
func _frame_stats() -> void:
	var now := Time.get_ticks_usec()
	if _clock >= _stats_from and _last_frame_usec > 0:
		_frame_ms.append((now - _last_frame_usec) / 1000.0)
		if flags.has("frame-log") and _frame_ms[-1] > String(flags["frame-log"]).to_float():
			var scene := get_tree().current_scene
			var phase: Variant = scene.get("phase") if scene else null
			var rid := get_viewport().get_viewport_rid()
			print("[Game] slow frame %.1f ms at %.2f s (%s): process %.1f ms, physics %.1f ms, render CPU %.1f ms" % [
				_frame_ms[-1], _clock, Match.Phase.keys()[phase] if phase is int else "-",
				_probe_last.process_ms if _probe_last else -1.0, _probe_last.physics_ms if _probe_last else -1.0,
				RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()])
		_stats_sums[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_stats_sums[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_stats_sums[2] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_stats_sums[3] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		var vp := get_viewport().get_viewport_rid()
		_stats_sums[4] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		_stats_sums[5] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_stats_sums[6] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var peak := maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0))
		_audio_peak = maxf(_audio_peak, peak)
		if peak > -1.0:
			_audio_hot += 1
	elif _last_frame_usec == 0:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		if flags.has("frame-log"):
			_probe_first = FrameProbe.new(true)
			_probe_last = FrameProbe.new(false)
			_probe_last.partner = _probe_first
			add_child(_probe_first)
			add_child(_probe_last)
	if _probe_last:
		_probe_last.take_physics()
	_last_frame_usec = now
	if _clock >= _stats_to:
		_stats_to = -1.0
		_frame_ms.sort()
		var n := _frame_ms.size()
		if n == 0:
			return
		var total := 0.0
		for ms in _frame_ms:
			total += ms
		print("[Game] frame stats %s (%s, %s): %d frames, mean %.2f ms (%.0f fps), p95 %.2f ms, p99 %.2f ms, worst %.2f ms" % [
			flags.get("frame-stats", ""), selected_location, flags.get("weather", "drawn"), n, total / n, 1000.0 * n / total,
			_frame_ms[int(n * 0.95)], _frame_ms[int(n * 0.99)], _frame_ms[n - 1]])
		print("[Game]   per frame: process %.2f ms, physics %.2f ms (per step), %.0f draw calls, %.0f objects, window %s px (screen scale %.1f), 3D scale %.2f" % [
			_stats_sums[0] / n, _stats_sums[1] / n, _stats_sums[2] / n, _stats_sums[3] / n, str(get_window().size),
			DisplayServer.screen_get_scale(), get_viewport().scaling_3d_scale])
		print("[Game]   render: CPU %.2f ms, GPU %.2f ms, %.0fk primitives; memory: textures %.0f MB, buffers %.0f MB, video %.0f MB, static %.0f MB" % [
			_stats_sums[4] / n, _stats_sums[5] / n, _stats_sums[6] / n / 1000.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		print("[Game]   audio: Master peak %.1f dBFS, %d frames over -1 dBFS" % [_audio_peak, _audio_hot])


## The kite a player flies (index 0 = player 1, 1 = player 2): --kite (--kite2) overrides;
## autopilot runs (demos, tests) use the starter kite so they stay repeatable; otherwise the
## kite chosen in that player's profile record, with their workshop build on it.
## --workshop=frame,tail[,paper] (--workshop2) puts a build on it instead (dev shots, tests).
## `with_build` false: the shop kite alone (online matches, see OnlineMatch._setup_gear).
func player_kite(index := 0, with_build := true) -> KiteType:
	var flag := "kite" if index == 0 else "kite2"
	var build_flag := "workshop" if index == 0 else "workshop2"
	var k: KiteType
	if flags.has(flag):
		k = KITES.find(flags[flag])
	elif autopilot or flags.has(build_flag) or not with_build:
		k = KITES.starter() if autopilot else Profile.player(index).selected_kite()
	else:
		return Profile.player(index).built_kite()
	if flags.has(build_flag) and with_build:
		var parts := String(flags[build_flag]).split(",")
		var build := {"frame": parts[0], "tail": parts[1] if parts.size() > 1 else "",
			"paper": parts[2] if parts.size() > 2 else ""}
		return PlayerRecord.WORKSHOP.apply(k, build, KITES, 1 << 30)
	return k


## The spool a player flies: --spool (--spool2) overrides; autopilot runs use the plain
## starter spool.
func player_spool(index := 0) -> SpoolType:
	var flag := "spool" if index == 0 else "spool2"
	if flags.has(flag):
		return Profile.SPOOLS.find(flags[flag])
	if autopilot:
		return Profile.SPOOLS.starter()
	return Profile.player(index).selected_spool()


## What comes before the match starting now (cleared once taken). Autopilot runs, and scenes
## run straight from the editor or a test, start at the launch; "Skip the walk" in Settings
## leaves just the gear check.
func take_prep() -> Prep:
	var p := next_prep
	next_prep = Prep.NONE
	if flags.has("prep") and not _prep_flag_used:
		# Asked for, even under --autopilot (a playthrough: the walk and the gear check, then
		# the AI flies). For the first match only: a restart or Play Again then goes as in
		# the game (straight to the launch).
		_prep_flag_used = true
		return Prep.GEAR if flags["prep"] == "gear" else Prep.FULL
	if autopilot:
		return Prep.NONE
	if p == Prep.FULL and Profile.skip_walk:
		p = Prep.GEAR
	return p


## True when nobody sits at the keys: --autopilot, unless --prep asks for the walk and the
## gear check too (a playthrough: the gear check waits for the players' presses, then the AI
## flies).
func no_players() -> bool:
	return autopilot and not flags.has("prep")


func location_scene_path() -> String:
	return LOCATIONS[selected_location]["scene"]


func location_display_name() -> String:
	return LOCATIONS[selected_location]["name"]


## The location's full name ("Town Rooftop"), for titles.
func location_title() -> String:
	return LOCATIONS[selected_location]["title"]


## A new match at this location. From the menu the player walks to the spot and checks
## their gear first; `prep` says otherwise (GEAR after choosing a new kite in a match).
func start_match(location_id: String, prep := Prep.FULL) -> void:
	if LOCATIONS.has(location_id):
		selected_location = location_id
	next_prep = prep
	_change_scene(MATCH_SCENE)


## Local two-player: both players pick their kites and spools for this location.
func open_local_setup(location_id := "") -> void:
	if LOCATIONS.has(location_id):
		selected_location = location_id
	_change_scene(LOCAL_SETUP_SCENE)


## A local two-player match at this location. Both players check their gear at the spot first
## (there is no walk in two-player); `prep` NONE goes straight to the launch.
func start_local_match(location_id: String, prep := Prep.GEAR) -> void:
	if LOCATIONS.has(location_id):
		selected_location = location_id
	next_prep = prep
	_change_scene(LOCAL_MATCH_SCENE)


## Online play with friends: the login, friends and waiting screen.
func open_online() -> void:
	_change_scene(ONLINE_MENU_SCENE)


## The neighbourhood rivalry board (this week's boards, your area, the area pickers).
func open_rivalry() -> void:
	_change_scene(RIVALRY_SCENE)


## An online match with the friend in Online.current_match (both are in). Both check their
## gear at the spot first; there is no walk online.
func start_online_match() -> void:
	var location := String(Online.current_match.get("location", ""))
	if LOCATIONS.has(location):
		selected_location = location
	next_prep = Prep.GEAR
	_change_scene(ONLINE_MATCH_SCENE)


## The story from chapter `chapter` (on the rooftop). It plays on to the end from there.
func start_story(chapter: int) -> void:
	story_chapter = maxi(chapter, 1)
	selected_location = "rooftop"
	next_prep = Prep.NONE
	_change_scene(STORY_MATCH_SCENE)


## The main menu with the story's chapter list open.
func open_story() -> void:
	menu_panel = "story"
	_change_scene(MENU_SCENE)


## A kite-safety mission (its location comes from the mission).
func start_safety(mission_id: String) -> void:
	safety_mission = mission_id
	next_prep = Prep.NONE
	_change_scene(SAFETY_MATCH_SCENE)


## The main menu with the safety missions open (the Safety tab of the story panel).
func open_safety() -> void:
	menu_panel = "safety"
	_change_scene(MENU_SCENE)


## The same match again, straight to the launch (no walk, no gear check). In the story: the
## chapter you're on, from its start.
func restart_match() -> void:
	next_prep = Prep.NONE
	get_tree().paused = false
	Engine.time_scale = 1.0
	UiFx.wipe(get_tree().reload_current_scene)


func go_to_menu() -> void:
	_change_scene(MENU_SCENE)


## The kite shop. From a match, choosing a kite starts a new match at the same place.
## `festival`: on the festival kites.
func open_kite_select(from_match: bool, festival := false) -> void:
	kite_select_from_match = from_match
	kite_select_festival = festival
	_change_scene(KITE_SELECT_SCENE)


## Every scene change goes through the wipe (UiFx), with the game unpaused at normal speed.
func _change_scene(path: String) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	UiFx.wipe(get_tree().change_scene_to_file.bind(path))


## Dev and tests: press an input action and let go a moment later, as real input events.
func press_action(action: String, hold := 0.08) -> void:
	if not InputMap.has_action(action):
		push_warning("[Game] no input action '%s'" % action)
		return
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	get_tree().create_timer(hold, true, false, true).timeout.connect(Input.parse_input_event.bind(up))


func _save_screenshot(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(_screenshot_dir)
	# Keep Godot from importing screenshots saved inside the project.
	var ignore := _screenshot_dir.path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		FileAccess.open(ignore, FileAccess.WRITE)
	var image := get_viewport().get_texture().get_image()
	var path := _screenshot_dir.path_join(file_name)
	var err := image.save_png(path)
	print("[Game] screenshot ", path, " -> ", error_string(err))
