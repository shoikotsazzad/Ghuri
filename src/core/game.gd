extends Node
## Global game flow (autoload "Game"): selected location, scene changes and
## command-line flags.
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

const TITLE_SCENE := "res://src/ui/title_screen.tscn"
const MATCH_SCENE := "res://src/match/match.tscn"
const LOCATIONS := {
	"rooftop": {"name": "Rooftop", "scene": "res://src/world/locations/rooftop_town.tscn"},
	"field": {"name": "Field", "scene": "res://src/world/locations/field_village.tscn"},
}

var selected_location := "rooftop"
var autopilot := false
var flags: Dictionary = {}
## Handling lost in the next match after a nosedive crash, by flyer node name (fraction).
var _penalties: Dictionary = {}

var _clock := 0.0
var _screenshot_times: Array[float] = []
var _screenshot_dir := "user://screenshots"
var _quit_at := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()


## A nosedive crash: this flyer handles worse next match (the bigger penalty wins).
func add_penalty(who: String, amount: float) -> void:
	_penalties[who] = maxf(float(_penalties.get(who, 0.0)), amount)


## The penalty this flyer carries into the match starting now (cleared once taken).
func take_penalty(who: String) -> float:
	var p := float(_penalties.get(who, 0.0))
	_penalties.erase(who)
	return p


func _exit_tree() -> void:
	# Static caches outlive the scene tree; empty them so nothing is reported as leaked.
	Sfx.clear()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		flags[parts[0]] = parts[1] if parts.size() > 1 else "true"
	if flags.has("location") and LOCATIONS.has(flags["location"]):
		selected_location = flags["location"]
	autopilot = flags.has("autopilot")
	if flags.has("screenshot"):
		for t in String(flags["screenshot"]).split(","):
			_screenshot_times.append(t.to_float())
		_screenshot_times.sort()
	if flags.has("screenshot-dir"):
		_screenshot_dir = flags["screenshot-dir"]
	if flags.has("quit-at"):
		_quit_at = String(flags["quit-at"]).to_float()


func _process(delta: float) -> void:
	_clock += delta
	if not _screenshot_times.is_empty() and _clock >= _screenshot_times[0]:
		var t: float = _screenshot_times.pop_front()
		_save_screenshot("shot_%05.1fs.png" % t)
	if _quit_at > 0.0 and _clock >= _quit_at:
		_quit_at = -1.0
		get_tree().quit()


func location_scene_path() -> String:
	return LOCATIONS[selected_location]["scene"]


func location_display_name() -> String:
	return LOCATIONS[selected_location]["name"]


func start_match(location_id: String) -> void:
	if LOCATIONS.has(location_id):
		selected_location = location_id
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MATCH_SCENE)


func restart_match() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func go_to_title() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(TITLE_SCENE)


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
