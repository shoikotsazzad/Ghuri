extends Control
## Main menu: start a match (pick where to fly), open the kite shop, see your profile,
## change settings, quit. Menu code only: it talks to Game (scene flow) and Profile
## (progress and settings), never to the match.

@onready var _start: Button = %StartButton
@onready var _panels: Array[Control] = [%StartCenter, %ProfileCenter, %SettingsCenter]

## The button that opened the current panel (focus goes back to it on close).
var _opener: Control


func _ready() -> void:
	_start.pressed.connect(_open.bind(%StartCenter, %RooftopCard))
	%ShopButton.pressed.connect(Game.open_kite_select.bind(false))
	%ProfileButton.pressed.connect(_open_profile)
	%SettingsButton.pressed.connect(_open_settings)
	%QuitButton.pressed.connect(get_tree().quit)
	%RooftopCard.pressed.connect(Game.start_match.bind("rooftop"))
	%FieldCard.pressed.connect(Game.start_match.bind("field"))
	%ChangeKite.pressed.connect(Game.open_kite_select.bind(false))
	for back: Button in [%Back, %ProfileBack, %SettingsBack]:
		back.pressed.connect(_close)
	# Settings.
	%Volume.value_changed.connect(_on_volume)
	%Fullscreen.toggled.connect(Profile.set_fullscreen)
	%Hints.toggled.connect(Profile.set_show_hints)
	%ResetButton.pressed.connect(_ask_reset.bind(true))
	%ResetNo.pressed.connect(_ask_reset.bind(false))
	%ResetYes.pressed.connect(_reset)
	%Version.text = "Phase 1 prototype  ·  v%s" % ProjectSettings.get_setting("application/config/version", "0")
	Profile.changed.connect(_refresh)
	_refresh()
	_start.grab_focus()
	match String(Game.flags.get("menu-panel", "")):  # dev: screenshots of each panel
		"start":
			_open(%StartCenter, %RooftopCard)
		"profile":
			_open_profile()
		"settings":
			_open_settings()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") and _open_panel() != null:
		_close()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var k := Profile.selected_kite()
	%Preview.kite = k
	%KiteName.text = k.display_name
	%StartKiteName.text = k.display_name


func _open_panel() -> Control:
	for p in _panels:
		if p.visible:
			return p
	return null


func _open(panel: Control, focus: Control) -> void:
	_opener = get_viewport().gui_get_focus_owner()
	for p in _panels:
		p.visible = p == panel
	%Dim.visible = true
	focus.grab_focus()


func _close() -> void:
	for p in _panels:
		p.visible = false
	%Dim.visible = false
	%ResetConfirm.visible = false
	%ResetButton.visible = true
	if _opener and is_instance_valid(_opener):
		_opener.grab_focus()
	else:
		_start.grab_focus()


func _open_profile() -> void:
	var lv := Profile.level()
	var prog := Profile.level_progress()
	%ProfileLevel.text = str(lv)
	%ProfileLevelTitle.text = "Level %d" % lv
	%ProfileBar.max_value = maxf(prog.y, 1.0)
	%ProfileBar.value = prog.x
	if lv >= Profile.PROGRESSION.max_level:
		%ProfileXp.text = "Top level  ·  %s XP in total" % _thousands(Profile.xp)
	else:
		%ProfileXp.text = "%d XP to level %d  ·  %s XP in total" % [prog.y - prog.x, lv + 1, _thousands(Profile.xp)]
	var unlocked := 0
	for k in Profile.KITES.kites:
		if k.is_unlocked(Profile.xp):
			unlocked += 1
	var grid: GridContainer = %StatsGrid
	for c in grid.get_children():
		c.queue_free()
	for stat in [
			["Matches", str(Profile.matches)], ["Wins", str(Profile.wins)],
			["Losses", str(Profile.losses)], ["Draws", str(Profile.draws)],
			["Kites cut", str(Profile.cuts)], ["Best time up", _clock(Profile.best_survival)],
			["Time flown", _clock(Profile.total_survival)],
			["Kites unlocked", "%d / %d" % [unlocked, Profile.KITES.kites.size()]]]:
		grid.add_child(_stat_tile(stat[0], stat[1]))
	var p := Profile.PROGRESSION
	%XpRules.text = "How to earn XP: win +%d, draw +%d, loss +%d, each kite you cut +%d, and +%s for every second your kite stays up in a fight." % [
		p.xp_win, p.xp_draw, p.xp_loss, p.xp_per_cut, _trim(p.xp_per_survival_second)]
	_open(%ProfileCenter, %ProfileBack)


func _open_settings() -> void:
	%Volume.set_value_no_signal(roundf(Profile.master_volume * 100.0))
	%VolumeValue.text = "%d%%" % roundi(Profile.master_volume * 100.0)
	%Fullscreen.set_pressed_no_signal(Profile.fullscreen)
	%Hints.set_pressed_no_signal(Profile.show_hints)
	_open(%SettingsCenter, %Volume)


func _on_volume(v: float) -> void:
	Profile.set_master_volume(v / 100.0)
	%VolumeValue.text = "%d%%" % roundi(v)


func _ask_reset(ask: bool) -> void:
	%ResetConfirm.visible = ask
	%ResetButton.visible = not ask
	(%ResetNo if ask else %ResetButton).grab_focus()


func _reset() -> void:
	Profile.reset_progress()
	_ask_reset(false)


func _stat_tile(title: String, value: String) -> Control:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"InsetPanel"
	tile.custom_minimum_size = Vector2(178, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var v := Label.new()
	v.theme_type_variation = &"ValueLabel"
	v.text = value
	var t := Label.new()
	t.theme_type_variation = &"CaptionLabel"
	t.text = title.to_upper()
	col.add_child(v)
	col.add_child(t)
	tile.add_child(col)
	return tile


static func _clock(seconds: float) -> String:
	var s := roundi(seconds)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func _trim(f: float) -> String:
	return str(f).trim_suffix(".0")
