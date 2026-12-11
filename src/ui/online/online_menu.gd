class_name OnlineMenu
extends Control
## Online play with friends: log in or make an account, the friends list (add by username,
## accept or decline requests, who is online), invites from friends, Join Friend, and the
## waiting screen until the friend is in. Then the online match starts (Game).
## Menu code only: it talks to Online (the server) and Game (scene flow), never to a match.
##
## Dev: --online-demo shows sample friends and an invite with no server (screenshots);
## --online-view=login|friends|waiting opens that view.

enum View { LOGIN, FRIENDS, WAITING }

## Seconds the "friend is here" message shows before the match loads.
@export var start_delay := 1.2
## Seconds an outcome ("they said no", "no answer") shows before the friends list returns.
@export var outcome_time := 3.0

const PLACES := {"rooftop": "Rooftop", "field": "Field"}

var _view := View.LOGIN
var _views: Dictionary = {}
var _leaving := false
var _demo := false
## Where your invites ask friends to fly.
var _place := "rooftop"

# Header and footer.
var _status_chip: StatusChip
var _status_text: Label
var _back: Button
# Login.
var _new_account := false
var _login_heading: Label
var _tab_login: Button
var _tab_new: Button
var _name_row: Control
var _name_field: LineEdit
var _email_field: LineEdit
var _password_field: LineEdit
var _stay: CheckButton
var _login_message: Label
var _login_button: Button
# Friends.
var _friend_rows: VBoxContainer
var _friends_empty: Label
var _friends_heading: Label
var _add_field: LineEdit
var _add_message: Label
var _invite_rows: VBoxContainer
var _invites_empty: Label
var _me_name: Label
var _me_level: Label
var _me_ring: LevelRing
var _place_buttons: Dictionary = {}
var _refresh_left := 0.0
# Waiting.
var _wait_heading: Label
var _wait_detail: Label
var _wait_message: Label
var _wait_spinner: TextureRect
var _wait_button: Button
var _wait_since := 0.0
## "waiting", "joining", "start", "over" (an outcome is showing).
var _wait_state := ""
var _wait_close_at := -1.0


func _ready() -> void:
	_demo = Game.flags.has("online-demo")
	_build()
	Online.status_changed.connect(_on_status)
	Online.friends_changed.connect(_fill_friends)
	Online.invites_changed.connect(_fill_invites)
	Online.lobby_event.connect(_on_lobby)
	_email_field.text = Online.last_email()
	var forced := String(Game.flags.get("online-view", ""))
	if _demo or Online.is_online():
		_show(View.FRIENDS)
	else:
		_show(View.LOGIN)
	if forced == "login":
		_show(View.LOGIN)
	elif forced == "waiting":
		_begin_wait("Rahim", false)
	_on_status()


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _view == View.FRIENDS and Online.is_online():
		_refresh_left -= delta
		if _refresh_left <= 0.0:
			_refresh_left = Online.SETTINGS.friends_refresh
			Online.refresh_friends()
	if _view == View.WAITING:
		_wait_spinner.rotation += delta * (2.6 if _wait_state in ["waiting", "joining"] else 0.0)
		if _wait_state == "waiting":
			var waited := now - _wait_since
			var left := maxf(Online.SETTINGS.invite_wait - waited, 0.0)
			_wait_detail.text = "Waited %s  ·  the invite lasts %s more" % [_clock(waited), _clock(left)]
		if _wait_close_at > 0.0 and now >= _wait_close_at:
			_wait_close_at = -1.0
			if _wait_state == "start":
				_leaving = Game.start_online_match()
				if not _leaving:
					Online.leave_match()
					_end_wait("Not yet", "This build can't play online matches yet.")
			else:
				_show(View.FRIENDS)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or not event.is_action_pressed("menu"):
		return
	get_viewport().set_input_as_handled()
	_go_back()


# --- Building ------------------------------------------------------------------------

func _build() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 56.0
	root.offset_right = -56.0
	root.offset_top = 22.0
	root.offset_bottom = -26.0
	root.add_theme_constant_override("separation", 12)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Header: the title, and the connection on the right.
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "Online"
	head.add_child(title)
	head.add_child(_spacer())
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 10)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_chip = StatusChip.new()
	_status_chip.icon = load("res://assets/ui/icons/signal.png")
	_status_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(_status_chip)
	_status_text = _label("", &"DimLabel")
	_status_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(_status_text)
	head.add_child(status)
	root.add_child(head)
	var sub := _label("Fly against your friends. Add them by username, then press Join Friend.", &"SubtitleLabel")
	root.add_child(sub)
	# The views.
	var body := CenterContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body)
	_views[View.LOGIN] = _build_login()
	_views[View.FRIENDS] = _build_friends()
	_views[View.WAITING] = _build_waiting()
	for v: Control in _views.values():
		body.add_child(v)
	# Footer.
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back = _button("Back", &"QuietButton", "back")
	_back.pressed.connect(_go_back)
	foot.add_child(_back)
	foot.add_child(_spacer())
	var server := _label("SERVER  %s:%d" % [Online.SETTINGS.host, Online.SETTINGS.port], &"CaptionLabel")
	server.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(server)
	root.add_child(foot)


func _build_login() -> Control:
	var panel := _card(Vector2(640, 0))
	var col := _column(panel, 14)
	_login_heading = _label("Log in", &"HeadingLabel")
	col.add_child(_login_heading)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 22)
	_tab_login = _button("Log In", &"TealButton")
	_tab_login.pressed.connect(_set_new_account.bind(false))
	tabs.add_child(_tab_login)
	_tab_new = _button("New Account", &"QuietButton", "add_friend")
	_tab_new.pressed.connect(_set_new_account.bind(true))
	tabs.add_child(_tab_new)
	col.add_child(tabs)
	_name_field = _field("Pick a username (friends add you by it)")
	_name_field.max_length = 20
	_name_row = _field_row("USERNAME", _name_field)
	col.add_child(_name_row)
	_email_field = _field("you@example.com")
	col.add_child(_field_row("EMAIL", _email_field))
	_password_field = _field("At least 8 characters")
	_password_field.secret = true
	_password_field.text_submitted.connect(func(_t: String) -> void: _submit_login())
	col.add_child(_field_row("PASSWORD", _password_field))
	_stay = CheckButton.new()
	_stay.text = "Stay logged in on this computer"
	_stay.button_pressed = true
	col.add_child(_stay)
	_login_message = _label("", &"AccentLabel")
	_login_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_login_message)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_login_button = _button("Log In", &"PrimaryButton", "play")
	_login_button.custom_minimum_size = Vector2(250, 56)
	_login_button.pressed.connect(_submit_login)
	row.add_child(_login_button)
	row.add_child(_spacer())
	var offline := _label("No account? Single player and two players\nwork without one.", &"DimLabel")
	offline.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	offline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(offline)
	col.add_child(row)
	_set_new_account(false)
	return panel


func _build_friends() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	# Left: the friends list and adding a friend.
	var panel := _card(Vector2(820, 600))
	var col := _column(panel, 12)
	var head := HBoxContainer.new()
	_friends_heading = _label("Friends", &"HeadingLabel")
	head.add_child(_friends_heading)
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_friend_rows = VBoxContainer.new()
	_friend_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_friend_rows)
	col.add_child(scroll)
	_friends_empty = _label("No friends yet. Add someone by their username below: they see your request "
		+ "when they log in.", &"DimLabel")
	_friends_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_friend_rows.add_child(_friends_empty)
	var add := HBoxContainer.new()
	add.add_theme_constant_override("separation", 22)
	_add_field = _field("Friend's username")
	_add_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_field.text_submitted.connect(func(_t: String) -> void: _add_friend())
	add.add_child(_add_field)
	var add_button := _button("Add Friend", &"TealButton", "add_friend")
	add_button.pressed.connect(_add_friend)
	add.add_child(add_button)
	col.add_child(add)
	_add_message = _label("", &"DimLabel")
	col.add_child(_add_message)
	row.add_child(panel)
	# Right: you, where to fly, invites, log out.
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(500, 0)
	side.add_theme_constant_override("separation", 14)
	var me := _card(Vector2(0, 0))
	var me_row := HBoxContainer.new()
	me_row.add_theme_constant_override("separation", 14)
	_me_ring = LevelRing.new()
	_me_ring.custom_minimum_size = Vector2(58, 58)
	me_row.add_child(_me_ring)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", -2)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	_me_name = _label("", &"BigCardTitleLabel")
	who.add_child(_me_name)
	_me_level = _label("", &"DimLabel")
	who.add_child(_me_level)
	me_row.add_child(who)
	me_row.add_child(_spacer())
	var logout := _button("Log Out", &"QuietButton", "exit")
	logout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logout.pressed.connect(_logout)
	me_row.add_child(logout)
	me.add_child(me_row)
	side.add_child(me)
	var where := _card(Vector2(0, 0))
	var where_col := _column(where, 10)
	where_col.add_child(_label("WHERE YOUR INVITES FLY", &"SectionLabel"))
	var places := HBoxContainer.new()
	places.add_theme_constant_override("separation", 22)
	for id: String in PLACES:
		var b := _button(PLACES[id], &"QuietButton", id)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_place.bind(id))
		places.add_child(b)
		_place_buttons[id] = b
	where_col.add_child(places)
	side.add_child(where)
	var inv := _card(Vector2(0, 0))
	inv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inv_col := _column(inv, 10)
	inv_col.add_child(_label("INVITES", &"SectionLabel"))
	_invite_rows = VBoxContainer.new()
	_invite_rows.add_theme_constant_override("separation", 8)
	inv_col.add_child(_invite_rows)
	_invites_empty = _label("No invites right now. When a friend presses Join Friend on you, it shows here.",
		&"DimLabel")
	_invites_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_invite_rows.add_child(_invites_empty)
	side.add_child(inv)
	row.add_child(side)
	_set_place(_place)
	return row


func _build_waiting() -> Control:
	var panel := _card(Vector2(660, 0))
	var col := _column(panel, 16)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	_wait_heading = _label("", &"HeadingLabel")
	_wait_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_wait_heading)
	var spin_box := CenterContainer.new()
	spin_box.custom_minimum_size = Vector2(0, 120)
	_wait_spinner = TextureRect.new()
	_wait_spinner.texture = load("res://assets/ui/icons/online.png")
	_wait_spinner.custom_minimum_size = Vector2(96, 96)
	_wait_spinner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wait_spinner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wait_spinner.pivot_offset = Vector2(48, 48)
	_wait_spinner.modulate = get_theme_color(&"info", &"StatusChip")
	spin_box.add_child(_wait_spinner)
	col.add_child(spin_box)
	_wait_message = _label("", &"SubtitleLabel")
	_wait_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_wait_message)
	_wait_detail = _label("", &"DimLabel")
	_wait_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_wait_detail)
	var buttons := CenterContainer.new()
	_wait_button = _button("Cancel", &"QuietButton", "close")
	_wait_button.pressed.connect(_cancel_wait)
	buttons.add_child(_wait_button)
	col.add_child(buttons)
	return panel


# --- Views -----------------------------------------------------------------------------

func _show(v: View) -> void:
	_view = v
	for k: View in _views:
		(_views[k] as Control).visible = k == v
	# The waiting card has its own Cancel/Back. Hide this one but keep its room, so the footer
	# doesn't move.
	var back_on := v != View.WAITING
	_back.modulate.a = 1.0 if back_on else 0.0
	_back.disabled = not back_on
	_back.mouse_filter = Control.MOUSE_FILTER_STOP if back_on else Control.MOUSE_FILTER_IGNORE
	match v:
		View.LOGIN:
			_login_message.text = Online.last_error
			(_email_field if _email_field.text == "" else _password_field).grab_focus.call_deferred()
		View.FRIENDS:
			_refresh_left = 0.0
			_fill_me()
			_fill_friends()
			_fill_invites()
			_add_message.text = ""


func _go_back() -> void:
	if _leaving:
		return
	if _view == View.WAITING:
		_cancel_wait()
		return
	_leaving = true
	Game.go_to_menu()


func _on_status() -> void:
	match Online.status:
		Online.Status.ONLINE:
			_status_chip.kind = StatusChip.Kind.INFO
			_status_chip.text = "Online"
			_status_text.text = "as %s" % Online.username
		Online.Status.CONNECTING:
			_status_chip.kind = StatusChip.Kind.WARN
			_status_chip.text = "Connecting"
			_status_text.text = ""
		_:
			_status_chip.kind = StatusChip.Kind.WARN if _demo else StatusChip.Kind.DANGER
			_status_chip.text = "Demo" if _demo else "Offline"
			_status_text.text = "sample friends, no server" if _demo else ""
	if _demo:
		return
	if Online.is_online() and _view == View.LOGIN:
		_show(View.FRIENDS)
	elif Online.status == Online.Status.OFFLINE and _view != View.LOGIN and _wait_state != "start":
		if _view == View.WAITING:
			_wait_state = "over"
		_show(View.LOGIN)
	_login_button.disabled = Online.status == Online.Status.CONNECTING
	if Online.status == Online.Status.CONNECTING:
		_login_message.text = "Connecting..."
	elif _view == View.LOGIN:
		_login_message.text = Online.last_error


# --- Login -----------------------------------------------------------------------------

func _set_new_account(on: bool) -> void:
	_new_account = on
	_name_row.visible = on
	_login_heading.text = "Make an account" if on else "Log in"
	_login_button.text = "Create Account" if on else "Log In"
	_tab_login.theme_type_variation = &"QuietButton" if on else &"TealButton"
	_tab_new.theme_type_variation = &"TealButton" if on else &"QuietButton"
	_login_message.text = ""
	(_name_field if on else _email_field).grab_focus.call_deferred()


func _submit_login() -> void:
	if Online.status == Online.Status.CONNECTING:
		return
	var email := _email_field.text.strip_edges()
	if email == "" or not email.contains("@"):
		_login_message.text = "Type your email address."
		return
	if _password_field.text == "":
		_login_message.text = "Type your password."
		return
	Online.remember_email(email)
	var err: String
	if _new_account:
		err = await Online.sign_up(_name_field.text, email, _password_field.text, _stay.button_pressed)
	else:
		err = await Online.login(email, _password_field.text, _stay.button_pressed)
	if err != "":
		_login_message.text = err
	else:
		_password_field.text = ""


func _logout() -> void:
	if _demo:
		return
	Online.logout()
	_show(View.LOGIN)


# --- Friends and invites -------------------------------------------------------------------

func _friends() -> Array[Dictionary]:
	if _demo:
		return [
			{"id": "d1", "name": "Rahim", "state": "received", "online": true},
			{"id": "d2", "name": "Tuhin", "state": "friend", "online": true},
			{"id": "d3", "name": "Mitu", "state": "friend", "online": true},
			{"id": "d4", "name": "Sabbir", "state": "friend", "online": false},
			{"id": "d5", "name": "Nadia", "state": "sent", "online": false},
		]
	return Online.friends


func _invites() -> Array[Dictionary]:
	if _demo:
		return [{"notification_id": "", "match_id": "demo", "from_id": "d3", "from_name": "Mitu",
			"location": "field"}]
	return Online.invites


func _fill_me() -> void:
	var rec := Profile.player(0)
	_me_name.text = Online.username.to_upper() if Online.username != "" else ("YOU" if not _demo else "ARIF")
	_me_level.text = "Level %d  ·  %s  ·  %s" % [rec.level(), LevelBadge.title_for(rec.level()),
		rec.selected_kite().display_name if rec.selected_kite() else ""]
	_me_ring.level = rec.level()
	var prog := rec.level_progress()
	_me_ring.progress = float(prog.x) / maxf(prog.y, 1.0)


func _fill_friends() -> void:
	if _friend_rows == null:
		return
	for c in _friend_rows.get_children():
		if c != _friends_empty:
			c.queue_free()
	var list := _friends()
	_friends_empty.visible = list.is_empty()
	var online := 0
	for f in list:
		if f["state"] == "friend" and f["online"]:
			online += 1
		_friend_rows.add_child(_friend_row(f))
	_friends_heading.text = "Friends" if list.is_empty() else "Friends  ·  %d online" % online


func _friend_row(f: Dictionary) -> Control:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"TilePanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", -2)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(_label(String(f["name"]), &"ValueLabel"))
	var state := ""
	match f["state"]:
		"received":
			state = "Wants to be your friend"
		"sent":
			state = "Request sent, waiting for them"
		_:
			state = "Online now" if f["online"] else "Offline"
	who.add_child(_label(state, &"DimLabel"))
	row.add_child(who)
	var chip := StatusChip.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if f["state"] == "received":
		chip.kind = StatusChip.Kind.WARN
		chip.text = "Request"
	elif f["state"] == "friend" and f["online"]:
		chip.kind = StatusChip.Kind.INFO
		chip.icon = load("res://assets/ui/icons/signal.png")
		chip.text = "Online"
	row.add_child(chip)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 22)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var id := String(f["id"])
	match f["state"]:
		"received":
			var yes := _button("Accept", &"TealButton", "check")
			yes.pressed.connect(_friend_action.bind("accept", id))
			buttons.add_child(yes)
			var no := _button("Decline", &"QuietButton", "close")
			no.pressed.connect(_friend_action.bind("remove", id))
			buttons.add_child(no)
		"sent":
			var cancel := _button("Cancel", &"QuietButton", "close")
			cancel.pressed.connect(_friend_action.bind("remove", id))
			buttons.add_child(cancel)
		_:
			if f["online"]:
				var join := _button("Join Friend", &"PrimaryButton", "play")
				join.pressed.connect(_join_friend.bind(f))
				buttons.add_child(join)
			else:
				var remove := _button("Remove", &"QuietButton", "close")
				remove.pressed.connect(_friend_action.bind("remove", id))
				buttons.add_child(remove)
	row.add_child(buttons)
	tile.add_child(row)
	return tile


func _friend_action(what: String, id: String) -> void:
	if _demo:
		return
	if what == "accept":
		Online.accept_friend(id)
	else:
		Online.remove_friend(id)


func _add_friend() -> void:
	if _demo:
		_add_message.text = "(demo: no server)"
		return
	var name := _add_field.text.strip_edges()
	_add_message.text = "Sending..."
	var err := await Online.add_friend(name)
	if err == "":
		_add_message.text = "Friend request sent to %s." % name
		_add_field.text = ""
	else:
		_add_message.text = err


func _fill_invites() -> void:
	if _invite_rows == null:
		return
	for c in _invite_rows.get_children():
		if c != _invites_empty:
			c.queue_free()
	var list := _invites()
	_invites_empty.visible = list.is_empty()
	for inv in list:
		var tile := PanelContainer.new()
		tile.theme_type_variation = &"TilePanel"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var who := VBoxContainer.new()
		who.add_theme_constant_override("separation", -2)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.add_child(_label(String(inv["from_name"]), &"ValueLabel"))
		who.add_child(_label("wants to fly  ·  %s" % PLACES.get(String(inv["location"]), "Rooftop"), &"DimLabel"))
		row.add_child(who)
		var join := _button("Join", &"PrimaryButton", "play")
		join.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		join.pressed.connect(_accept_invite.bind(inv))
		row.add_child(join)
		var no := _button("No", &"QuietButton", "close")
		no.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		no.pressed.connect(_decline_invite.bind(inv))
		row.add_child(no)
		tile.add_child(row)
		_invite_rows.add_child(tile)


func _set_place(id: String) -> void:
	_place = id
	for k: String in _place_buttons:
		(_place_buttons[k] as Button).theme_type_variation = &"TealButton" if k == id else &"QuietButton"


# --- Join Friend and waiting ------------------------------------------------------------------

func _join_friend(f: Dictionary) -> void:
	_begin_wait(String(f["name"]), false)
	if _demo:
		return
	var err := await Online.invite_friend(String(f["id"]), _place)
	if err != "":
		_end_wait("Couldn't invite %s." % f["name"], err)


func _accept_invite(inv: Dictionary) -> void:
	_begin_wait(String(inv["from_name"]), true)
	if _demo:
		return
	var err := await Online.accept_invite(inv)
	if err != "":
		_end_wait("Couldn't join %s." % inv["from_name"], err)


func _decline_invite(inv: Dictionary) -> void:
	if not _demo:
		Online.decline_invite(inv)


func _begin_wait(friend_name: String, joining: bool) -> void:
	_wait_state = "joining" if joining else "waiting"
	_wait_since = Time.get_ticks_msec() / 1000.0
	_wait_close_at = -1.0
	_wait_heading.text = ("Joining %s" if joining else "Waiting for %s") % friend_name
	_wait_message.text = ("Getting into %s's match..." % friend_name if joining
		else "%s has your invite to fly at the %s." % [friend_name, PLACES.get(_place, "Rooftop")])
	_wait_detail.text = ""
	_wait_button.text = "Cancel"
	_wait_button.icon = UiFx.framed_icon(_wait_button, load("res://assets/ui/icons/close.png"))
	_wait_spinner.modulate = get_theme_color(&"info", &"StatusChip")
	_show(View.WAITING)


func _end_wait(heading: String, message: String) -> void:
	_wait_state = "over"
	_wait_heading.text = heading
	_wait_message.text = message
	_wait_detail.text = ""
	_wait_spinner.rotation = 0.0
	_wait_spinner.modulate = get_theme_color(&"warn", &"StatusChip")
	_wait_button.text = "Back"
	_wait_button.icon = UiFx.framed_icon(_wait_button, load("res://assets/ui/icons/back.png"))
	_wait_close_at = Time.get_ticks_msec() / 1000.0 + outcome_time


func _cancel_wait() -> void:
	if _wait_state == "start":
		return
	if _wait_state != "over":
		Online.leave_match()
	_wait_state = ""
	_show(View.FRIENDS)


func _on_lobby(kind: String, _data: Dictionary) -> void:
	if _view != View.WAITING or _wait_state in ["over", "start"]:
		return
	var friend_name := String(Online.current_match.get("friend", {}).get("name", "your friend"))
	match kind:
		"start":
			_wait_state = "start"
			_wait_heading.text = "%s is here!" % friend_name
			_wait_message.text = "Off to the %s. Check your gear at the spot." % PLACES.get(
				String(Online.current_match.get("location", "rooftop")), "Rooftop")
			_wait_detail.text = ""
			_wait_spinner.rotation = 0.0
			_wait_button.visible = false
			_wait_close_at = Time.get_ticks_msec() / 1000.0 + start_delay
		"declined":
			_end_wait("%s can't play right now" % friend_name, "Maybe later. Try another friend.")
		"expired":
			_end_wait("No answer from %s" % friend_name, "The invite ran out.")
		"left":
			_end_wait("%s left" % friend_name, "They left before the match began.")
		"lost":
			_end_wait("Lost the connection", "The server stopped answering.")


# --- Small builders ----------------------------------------------------------------------------

func _card(min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = &"CardPanel"
	p.custom_minimum_size = min_size
	return p


func _column(parent: Control, separation: int) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", separation)
	parent.add_child(c)
	return c


func _label(text: String, type: StringName) -> Label:
	var l := Label.new()
	l.theme_type_variation = type
	l.text = text
	return l


func _button(text: String, type: StringName, icon_name := "") -> Button:
	var b := Button.new()
	b.theme_type_variation = type
	b.text = text
	if icon_name != "":
		b.icon = load("res://assets/ui/icons/%s.png" % icon_name)
	return b


func _field(placeholder: String) -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = placeholder
	f.custom_minimum_size = Vector2(0, 46)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return f


func _field_row(caption: String, field: LineEdit) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.add_child(_label(caption, &"CaptionLabel"))
	col.add_child(field)
	return col


func _spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


static func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]
