extends Control
## The kite shop: kites, festival kites and spools, each a card in a rarity frame (picture, name, stats, and
## the XP a locked one needs), and a large turning preview of the selected one with a Use
## button. Selecting a card swoops the preview in and fills its stat bars. Locked items say
## what they need and can't be chosen. Opened from a match (pause menu or result screen),
## choosing starts a new match at the same place. Festival kites are locked outside their
## festival, with the date they return.
## Menu code only: it talks to Game (scene flow) and Profile (XP, the chosen kite and spool).

const CARD_SCENE := preload("res://src/ui/kite_card.tscn")
const CHECK_ICON := preload("res://assets/ui/icons/check.png")
const LOCK_ICON := preload("res://assets/ui/icons/locked.png")
const PLAY_ICON := preload("res://assets/ui/icons/play.png")
const TIER_NAMES := ["Common", "Rare", "Epic", "Legendary"]

## How long the "locked" message stays up, s.
@export var toast_seconds := 2.6

enum Tab { KITES, FESTIVAL, SPOOLS }

var _cards: Array[KiteCard] = []
var _selected: KiteCard
var _toast_tween: Tween
var _bar_tween: Tween
var _tab := Tab.KITES

@onready var _grid: GridContainer = %Grid
@onready var _use: Button = %UseButton


func _ready() -> void:
	_use.pressed.connect(_on_use)
	%BackButton.pressed.connect(Game.go_to_menu)
	%KitesTab.pressed.connect(_show_tab.bind(Tab.KITES))
	%FestivalTab.pressed.connect(_show_tab.bind(Tab.FESTIVAL))
	%SpoolsTab.pressed.connect(_show_tab.bind(Tab.SPOOLS))
	# A festival began or ended while the shop is open: its kites open or lock.
	Festivals.changed.connect(func() -> void: _show_tab(_tab))
	if Game.kite_select_from_match:
		%Title.text = "Choose your kite"
		%BackButton.text = "MAIN MENU"
		%Hint.text = "Pick a kite, then fly at the %s." % Game.location_display_name().to_lower()
	var festival := Game.kite_select_festival or Game.flags.has("festival-tab") or Profile.selected_kite().festival != ""
	_show_tab(Tab.FESTIVAL if festival else Tab.KITES)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()


func _show_tab(tab: Tab) -> void:
	_tab = tab
	var spools := tab == Tab.SPOOLS
	%KitesTab.set_pressed_no_signal(tab == Tab.KITES)
	%FestivalTab.set_pressed_no_signal(tab == Tab.FESTIVAL)
	%SpoolsTab.set_pressed_no_signal(spools)
	match tab:
		Tab.KITES:
			%TabNote.text = "New kites unlock as your XP grows."
		Tab.FESTIVAL:
			%TabNote.text = "Free for everyone during the %s." % Festivals.current.display_name \
				if Festivals.current else "Open to everyone while their festival is on."
		Tab.SPOOLS:
			%TabNote.text = "Spools change how your line behaves."
	for c in _cards:
		c.queue_free()
	_cards.clear()
	var rec := Profile.player(0)
	var in_use: Resource = Profile.selected_spool() if spools else Profile.selected_kite()
	var items: Array = Profile.SPOOLS.spools
	if tab == Tab.KITES:
		items = Profile.KITES.regular()
	elif tab == Tab.FESTIVAL:
		items = _festival_kites()
	for it: Resource in items:
		var card := CARD_SCENE.instantiate() as KiteCard
		_grid.add_child(card)
		var open: bool = it.is_unlocked(rec.xp)
		var fresh := open and rec.is_new(it.id)
		if spools:
			card.setup_spool(it, open, it == in_use, fresh)
		else:
			card.setup(it, open, it == in_use, fresh)
		card.picked.connect(_on_picked)
		_cards.append(card)
	# Start on the one in use, else the first open one, else the first.
	var start: KiteCard = null
	for card in _cards:
		if card.item() == in_use or start == null or (card.unlocked and not start.unlocked):
			if start == null or start.item() != in_use:
				start = card
	if start:
		_select(start, false)
		start.grab_focus.call_deferred()


## The festival kites, those of the festival going on now first.
func _festival_kites() -> Array[KiteType]:
	var open: Array[KiteType] = []
	var shut: Array[KiteType] = []
	for k in Profile.KITES.kites:
		if k.festival != "":
			(open if k.is_unlocked(0) else shut).append(k)
	open.append_array(shut)
	return open


func _on_picked(card: KiteCard) -> void:
	var it := card.item()
	if not card.unlocked:
		card.shake()
		if card.kite and card.kite.festival != "":
			var e := Festivals.CALENDAR.find(card.kite.festival)
			_select(card, true)
			_show_toast("%s is a %s kite. It returns on %s." % [card.kite.display_name,
				e.display_name if e else "festival", Festivals.return_date(card.kite.festival)])
			return
		var need: int = it.xp_required - Profile.xp
		_show_toast("%s unlocks at %s XP. You need %s more." % [
			it.display_name, _thousands(it.xp_required), _thousands(need)])
		return
	_select(card, true)


func _select(card: KiteCard, animate: bool) -> void:
	_selected = card
	for c in _cards:
		c.set_selected(c == card)
	if card.unlocked and Profile.player(0).is_new(card.item().id):
		Profile.mark_seen(card.item().id)
		card.clear_new()
	var big: KitePreview = %BigPreview
	var big_spool: SpoolPreview = %BigSpool
	big.visible = card.kite != null
	big_spool.visible = card.spool != null
	var glow: TierFrame = %StageGlow
	var frame: TierFrame = %StageFrame
	var values: Array[float] = []
	if card.kite:
		var k := card.kite
		big.kite = k
		if animate:
			big.pop()
		%KiteName.text = k.display_name
		%About.text = "%s  ·  %s" % [TIER_NAMES[k.tier].to_upper(), k.description]
		if k.kite_settings and k.kite_settings.provisional:
			%About.text += "  (Handling on trial: provisional values.)"
		values = [k.weight, k.wind_response, k.cut_strength]
		_stat_names(["WEIGHT", "WIND RESPONSE", "CUT STRENGTH"])
		%WeightWord.text = _word(k.weight, ["Very light", "Light", "Medium", "Heavy", "Very heavy"])
		%WindWord.text = _word(k.wind_response, ["Very slow", "Slow", "Steady", "Quick", "Very quick"])
		%CutWord.text = _word(k.cut_strength, ["Mild", "Fair", "Sharp", "Very sharp", "Razor"])
		glow.tier = k.tier
		frame.tier = k.tier
		glow.glow_color = k.body_color
	else:
		var s := card.spool
		big_spool.spool = s
		%KiteName.text = s.display_name
		%About.text = "%s  ·  %s" % [TIER_NAMES[s.tier].to_upper(), s.description]
		var sharp := clampf((s.sharpness_scale - 0.75) / 0.75, 0.0, 1.0)
		var risk := clampf(s.early_snap_xp / 20.0, 0.0, 1.0)
		var control := 0.9 if s.ratchet else 0.5
		values = [sharp, risk, control]
		_stat_names(["SHARPNESS", "RISK", "CONTROL"])
		%WeightWord.text = "x%s" % str(s.sharpness_scale).trim_suffix("0")
		%WindWord.text = "-%d XP if cut early" % s.early_snap_xp if s.early_snap_xp > 0 else "None"
		%CutWord.text = "Ratchet lock" if s.ratchet else "Free spool"
		glow.tier = s.tier
		frame.tier = s.tier
		glow.glow_color = s.core_color
	# Stat bars fill up from empty.
	var bars: Array[ProgressBar] = [%Weight, %Wind, %Cut]
	if _bar_tween:
		_bar_tween.kill()
	_bar_tween = create_tween().set_parallel()
	for i in 3:
		if animate:
			bars[i].value = 0.0
		_bar_tween.tween_property(bars[i], "value", values[i], 0.5).set_delay(0.06 * i) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_refresh_use()


func _stat_names(names: Array) -> void:
	%WeightLabel.text = names[0]
	%WindLabel.text = names[1]
	%CutLabel.text = names[2]


func _refresh_use() -> void:
	var it := _selected.item()
	if not _selected.unlocked:
		_use.text = "RETURNS %s" % Festivals.return_date(it.festival).to_upper()
		_use.icon = UiFx.framed_icon(_use, LOCK_ICON)
		_use.disabled = true
		return
	var in_use: bool = (Profile.selected_spool() if _selected.spool else Profile.selected_kite()) == it
	var noun := "spool" if _selected.spool else "kite"
	if Game.kite_select_from_match:
		_use.text = "FLY WITH THIS KITE" if _selected.kite else ("USE THIS SPOOL" if not in_use else "IN USE")
		_use.icon = UiFx.framed_icon(_use, PLAY_ICON if _selected.kite else CHECK_ICON)
		_use.disabled = _selected.spool != null and in_use
	elif in_use:
		_use.text = "IN USE"
		_use.icon = UiFx.framed_icon(_use, CHECK_ICON)
		_use.disabled = true
	else:
		_use.text = "USE THIS %s" % noun.to_upper()
		_use.icon = UiFx.framed_icon(_use, CHECK_ICON)
		_use.disabled = false


func _on_use() -> void:
	if _selected == null or not _selected.unlocked:
		return
	var ok := Profile.select_spool(_selected.spool) if _selected.spool else Profile.select_kite(_selected.kite)
	if not ok:
		return
	for c in _cards:
		c.set_in_use(c == _selected)
	if Game.kite_select_from_match and _selected.kite:
		Game.start_match(Game.selected_location, Game.Prep.GEAR)
	else:
		_refresh_use()


func _show_toast(text: String) -> void:
	%ToastText.text = text
	var toast := %Toast as Control
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(toast, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(toast_seconds)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4)


static func _word(v: float, words: Array) -> String:
	return words[clampi(int(v * words.size()), 0, words.size() - 1)]


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
