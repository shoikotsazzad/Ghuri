extends Control
## Main menu: start a match (single player or two players on one PC, then where to fly; or online
## with friends), play the story (its chapter list), open the kite shop, see your profile, change
## settings, quit. Menu code only: it talks to Game (scene flow) and Profile (progress and
## settings), never to the match.

@onready var _start: Button = %StartButton
@onready var _panels: Array[Control] = [%ModeCenter, %StartCenter, %ProfileCenter, %SettingsCenter, %StoryCenter]

## The button that opened the current panel (focus goes back to it on close).
var _opener: Control
## The location panel is choosing for a two-player match (else single player).
var _two_players := false
## The location panel was opened from the mode select (Back returns there).
var _from_mode := false
## The licences page (from Settings).
var _licences: LicencesPanel


func _ready() -> void:
	_start.pressed.connect(_open_mode)
	%StoryButton.pressed.connect(_open_story.bind("story"))
	(%StoryPanel as StoryPanel).back_pressed.connect(_back)
	%TwoPlayerButton.pressed.connect(_open_locations.bind(true, false))
	%SingleCard.pressed.connect(_open_locations.bind(false, true))
	%TwoCard.pressed.connect(_open_locations.bind(true, true))
	%OnlineCard.pressed.connect(Game.open_online)
	%FestivalBanner.pressed.connect(Game.open_kite_select.bind(false, true))
	%ShopButton.pressed.connect(Game.open_kite_select.bind(false))
	%RivalryButton.pressed.connect(Game.open_rivalry)
	%ProfileButton.pressed.connect(_open_profile)
	%SettingsButton.pressed.connect(_open_settings)
	%QuitButton.pressed.connect(get_tree().quit)
	%RooftopCard.pressed.connect(_pick_location.bind("rooftop"))
	%FieldCard.pressed.connect(_pick_location.bind("field"))
	%ChangeKite.pressed.connect(Game.open_kite_select.bind(false))
	for back: Button in [%Back, %ModeBack, %ProfileBack, %SettingsBack]:
		back.pressed.connect(_back)
	%ModeKeys.text = "PLAYER 1: %s, %s / %s, %s     PLAYER 2: %s, %s / %s, %s" % [
		Hud._keys("p1_pull", 1), Hud._keys("p1_steer_left", 1), Hud._keys("p1_steer_right", 1),
		Hud._keys("p1_reel", 1), Hud._keys("p2_pull", 1), Hud._keys("p2_steer_left", 1),
		Hud._keys("p2_steer_right", 1), Hud._keys("p2_reel", 1)]
	# Settings.
	%Volume.value_changed.connect(_on_volume)
	%MusicVolume.value_changed.connect(func(v: float) -> void:
		Profile.set_music_volume(v / 100.0)
		%MusicValue.text = "%d%%" % roundi(v))
	%AmbienceVolume.value_changed.connect(func(v: float) -> void:
		Profile.set_ambience_volume(v / 100.0)
		%AmbienceValue.text = "%d%%" % roundi(v))
	%Fullscreen.toggled.connect(Profile.set_fullscreen)
	%Hints.toggled.connect(Profile.set_show_hints)
	%SkipWalk.toggled.connect(Profile.set_skip_walk)
	%KiteTags.toggled.connect(Profile.set_kite_tags)
	%ResetButton.pressed.connect(_ask_reset.bind(true))
	%ResetNo.pressed.connect(_ask_reset.bind(false))
	%ResetYes.pressed.connect(_reset)
	_licences = LicencesPanel.new()
	_licences.name = "LicencesCenter"
	add_child(_licences)
	move_child(_licences, %SettingsCenter.get_index() + 1)
	_panels.append(_licences)
	_licences.back_pressed.connect(_back)
	%LicencesButton.pressed.connect(_open_licences)
	%Version.text = "Version %s" % ProjectSettings.get_setting("application/config/version", "0")
	Profile.changed.connect(_refresh)
	Festivals.changed.connect(_refresh)
	Festivals.check()
	_refresh()
	_start.grab_focus()
	# Back online if the link dropped (matches waiting for the account then sync).
	Online.reconnect.call_deferred()
	# The panel asked for (the chapter list after the story), or a dev flag's (screenshots).
	var panel := Game.menu_panel if Game.menu_panel != "" else String(Game.flags.get("menu-panel", ""))
	Game.menu_panel = ""
	match panel:
		"story":
			_open_story()
		"safety":
			_open_story("safety")
		"start":
			_open_locations(false, false)
		"mode":
			_open_mode()
		"two":
			_open_locations(true, false)
		"profile":
			_open_profile()
		"settings":
			_open_settings()
		"licences":
			_open_settings()
			_open_licences()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") and _open_panel() != null:
		_back()
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	var k := Profile.selected_kite()
	var built := Profile.player(0).built_kite()  # with the workshop build on it
	%Preview.kite = built
	%KiteName.text = k.display_name
	%StartKiteName.text = k.display_name
	%SinglePreview.kite = built
	%TwoPreviewOne.kite = built
	%TwoPreviewTwo.kite = Profile.player(1).built_kite()
	%OnlinePreviewOne.kite = k
	# A friend's kite: the next one in the shop, in its second colours.
	var kites := Profile.KITES.regular()
	%OnlinePreviewTwo.kite = kites[(kites.find(k) + 1) % kites.size()] if not kites.is_empty() else k


## The story's chapter list (focus on the next chapter to play), or its Safety tab.
func _open_story(tab := "story") -> void:
	var panel := %StoryPanel as StoryPanel
	panel.show_tab(tab)
	panel.refresh()
	_open(%StoryCenter, panel.focus_target())


## Single player, two players (local) or online with friends.
func _open_mode() -> void:
	_open(%ModeCenter, %SingleCard)


## Where to fly. Two players go on to the setup screen (both pick kites); single player
## starts the match.
func _open_locations(two: bool, from_mode: bool) -> void:
	_two_players = two
	_from_mode = from_mode
	%StartHeading.text = "Two players: where do you fly?" if two else "Where do you want to fly?"
	%KiteCaption.text = "EACH PLAYER PICKS A KITE NEXT" if two else "YOUR KITE"
	%StartKiteName.visible = not two
	%ChangeKite.visible = not two
	_open(%StartCenter, %RooftopCard, not from_mode)


func _pick_location(location_id: String) -> void:
	if _two_players:
		Game.open_local_setup(location_id)
	else:
		Game.start_match(location_id)


## Back from a panel: the location panel returns to the mode select it came from, the rest
## close.
func _back() -> void:
	if _licences.visible:
		_open(%SettingsCenter, %LicencesButton, false)
		return
	if %StartCenter.visible and _from_mode:
		_from_mode = false
		_open(%ModeCenter, %TwoCard if _two_players else %SingleCard, false)
		return
	_close()


func _open_panel() -> Control:
	for p in _panels:
		if p.visible:
			return p
	return null


## Show a panel and focus `focus` in it. `remember` keeps the focused button to return to on
## close (moving between the mode select and the location panel keeps the first one).
func _open(panel: Control, focus: Control, remember := true) -> void:
	if remember:
		_opener = get_viewport().gui_get_focus_owner()
	for p in _panels:
		p.visible = p == panel
	var dim := %Dim as Control
	if not dim.visible:
		dim.visible = true
		dim.modulate.a = 0.0
		create_tween().tween_property(dim, "modulate:a", 1.0, 0.18)
	focus.grab_focus()
	# The panel rises in: a short fade and grow.
	var box := panel.get_child(0) as Control
	box.pivot_offset = box.size * 0.5
	box.modulate.a = 0.0
	box.scale = Vector2(0.95, 0.95)
	var tw := create_tween().set_parallel()
	tw.tween_property(box, "modulate:a", 1.0, 0.16)
	tw.tween_property(box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	var rec := Profile.player(0)
	var lv := rec.level()
	var prog := rec.level_progress()
	var ring: LevelRing = %ProfileRing
	ring.level = lv
	ring.progress = 0.0
	ring.fill_to(float(prog.x) / maxf(prog.y, 1.0))
	%ProfileLevelTitle.text = "Level %d" % lv
	if lv >= Profile.PROGRESSION.max_level:
		%ProfileXp.text = "Top level  ·  %s XP in total" % _thousands(rec.xp)
	else:
		%ProfileXp.text = "%s XP to level %d  ·  %s XP in total" % [_thousands(prog.y - prog.x), lv + 1, _thousands(rec.xp)]
	%ProfileNext.text = _next_unlock(rec.xp)
	%WinRate.text = "%d%%" % roundi(100.0 * rec.wins / rec.matches) if rec.matches > 0 else "-"
	var unlocked := 0
	var regular := Profile.KITES.regular()
	for k in regular:
		if k.is_unlocked(rec.xp):
			unlocked += 1
	var grid: GridContainer = %StatsGrid
	for c in grid.get_children():
		c.queue_free()
	for stat in [
			["Matches", str(rec.matches), "kite"], ["Wins", str(rec.wins), "trophy"],
			["Losses", str(rec.losses), "close"], ["Draws", str(rec.draws), "medal"],
			["Kites cut", str(rec.cuts), "cut"], ["Best time up", _clock(rec.best_survival), "flame"],
			["Time flown", _clock(rec.total_survival), "clock"],
			["Kites unlocked", "%d / %d" % [unlocked, regular.size()], "unlocked"]]:
		grid.add_child(_stat_tile(stat[0], stat[1], stat[2]))
	(%ProfileChart as MatchChart).history = rec.history
	var badges: GridContainer = %BadgeRow
	for c in badges.get_children():
		c.queue_free()
	for b in PlayerRecord.BADGES:
		var icon := BadgeIcon.new()
		icon.custom_minimum_size = Vector2(84, 74)
		icon.icon = load("res://assets/ui/icons/%s.png" % b["icon"])
		icon.title = b["name"]
		icon.earned = rec.has_badge(b["id"])
		icon.tooltip_text = "%s: %s" % [b["name"], PlayerRecord.badge_about(b)] + ("" if icon.earned else " (not yet)")
		badges.add_child(icon)
	var p := Profile.PROGRESSION
	%XpRules.text = "How to earn XP: win +%d, draw +%d, loss +%d, each kite you cut +%d, and +%s for every second your kite stays up in a fight." % [
		p.xp_win, p.xp_draw, p.xp_loss, p.xp_per_cut, _trim(p.xp_per_survival_second)]
	_open(%ProfileCenter, %ProfileBack)


## The next kite or spool this XP total will unlock.
static func _next_unlock(total: int) -> String:
	var best: Resource = null
	var best_xp := 1 << 30
	var items: Array = []
	items.append_array(Profile.KITES.kites)
	items.append_array(Profile.SPOOLS.spools)
	for item: Resource in items:
		if item.xp_required > total and item.xp_required < best_xp:
			best = item
			best_xp = item.xp_required
	if best == null:
		return "Everything in the shop is unlocked"
	return "Next unlock: %s at %s XP" % [best.display_name, _thousands(best_xp)]


func _open_settings() -> void:
	%Volume.set_value_no_signal(roundf(Profile.master_volume * 100.0))
	%VolumeValue.text = "%d%%" % roundi(Profile.master_volume * 100.0)
	%MusicVolume.set_value_no_signal(roundf(Profile.music_volume * 100.0))
	%MusicValue.text = "%d%%" % roundi(Profile.music_volume * 100.0)
	%AmbienceVolume.set_value_no_signal(roundf(Profile.ambience_volume * 100.0))
	%AmbienceValue.text = "%d%%" % roundi(Profile.ambience_volume * 100.0)
	%Fullscreen.set_pressed_no_signal(Profile.fullscreen)
	%Hints.set_pressed_no_signal(Profile.show_hints)
	%SkipWalk.set_pressed_no_signal(Profile.skip_walk)
	%KiteTags.set_pressed_no_signal(Profile.kite_tags)
	_open(%SettingsCenter, %Volume)


func _open_licences() -> void:
	_open(_licences, _licences.back, false)
	_licences.open()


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


func _stat_tile(title: String, value: String, icon_name: String) -> Control:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"TilePanel"
	tile.custom_minimum_size = Vector2(208, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/icons/%s.png" % icon_name)
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = get_theme_color(&"ring_color", &"LevelRing")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	var v := Label.new()
	v.theme_type_variation = &"ValueLabel"
	v.text = value
	var t := Label.new()
	t.theme_type_variation = &"CaptionLabel"
	t.text = title.to_upper()
	col.add_child(v)
	col.add_child(t)
	row.add_child(icon)
	row.add_child(col)
	tile.add_child(row)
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
