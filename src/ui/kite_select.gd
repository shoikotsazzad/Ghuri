extends Control
## The kite shop: kites, festival kites and spools, each a card in a rarity frame (picture, name, stats, and
## the XP a locked one needs), and a large turning preview of the selected one with a Use
## button. The Workshop tab builds the kite you fly (frame, paper, tail: WorkshopPanel) and
## shows the effect in words with green and red arrows before it is saved. Selecting a card swoops the preview in and fills its stat bars. Locked items say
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

enum Tab { KITES, FESTIVAL, SPOOLS, WORKSHOP }

var _cards: Array[KiteCard] = []
var _selected: KiteCard
var _toast_tween: Tween
var _bar_tween: Tween
var _tab := Tab.KITES
var _workshop: WorkshopPanel
## The footer hint the other tabs show.
var _hint_text := ""
## The workshop's effect line (under the preview's description).
var _effect: HFlowContainer

@onready var _grid: GridContainer = %Grid
@onready var _use: Button = %UseButton


func _ready() -> void:
	_use.pressed.connect(_on_use)
	%BackButton.pressed.connect(Game.go_to_menu)
	%KitesTab.pressed.connect(_show_tab.bind(Tab.KITES))
	%FestivalTab.pressed.connect(_show_tab.bind(Tab.FESTIVAL))
	%SpoolsTab.pressed.connect(_show_tab.bind(Tab.SPOOLS))
	%WorkshopTab.pressed.connect(_show_tab.bind(Tab.WORKSHOP))
	_build_workshop()
	# A festival began or ended while the shop is open: its kites open or lock.
	Festivals.changed.connect(func() -> void: _show_tab(_tab))
	if Game.kite_select_from_match:
		%Title.text = "Choose your kite"
		%BackButton.text = "MAIN MENU"
		%Hint.text = "Pick a kite, then fly at the %s." % Game.location_display_name().to_lower()
	var festival := Game.kite_select_festival or Game.flags.has("festival-tab") or Profile.selected_kite().festival != ""
	var first := Tab.FESTIVAL if festival else Tab.KITES
	if Game.flags.has("workshop-tab"):
		first = Tab.WORKSHOP
	elif Game.flags.has("spools-tab"):  # dev shots: --spools-tab[=id] shows that spool
		first = Tab.SPOOLS
	_show_tab(first)
	var shown := String(Game.flags.get("spools-tab", ""))
	for card in _cards:
		if card.spool and card.spool.id == shown:
			_select(card, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()


func _show_tab(tab: Tab) -> void:
	if tab != _tab:
		UiFx.settle_in(%Scroll.get_parent() as Control)
	_tab = tab
	var spools := tab == Tab.SPOOLS
	%KitesTab.set_pressed_no_signal(tab == Tab.KITES)
	%FestivalTab.set_pressed_no_signal(tab == Tab.FESTIVAL)
	%SpoolsTab.set_pressed_no_signal(spools)
	%WorkshopTab.set_pressed_no_signal(tab == Tab.WORKSHOP)
	%Scroll.visible = tab != Tab.WORKSHOP
	_workshop.visible = tab == Tab.WORKSHOP
	_effect.visible = tab == Tab.WORKSHOP
	match tab:
		Tab.KITES:
			%TabNote.text = "New kites unlock as your XP grows."
		Tab.FESTIVAL:
			%TabNote.text = "Free for everyone during the %s." % Festivals.current.display_name \
				if Festivals.current else "Open to everyone while their festival is on."
		Tab.SPOOLS:
			%TabNote.text = "Spools change how your line behaves."
		Tab.WORKSHOP:
			%TabNote.text = "Tune the frame, paper and tail."
	if _hint_text == "":
		_hint_text = %Hint.text
	%Hint.text = "Pick a frame, a paper and a tail, then save the build." if tab == Tab.WORKSHOP else _hint_text
	for c in _cards:
		c.queue_free()
	_cards.clear()
	if tab == Tab.WORKSHOP:
		_selected = null
		var me := Profile.player(0)
		_workshop.setup(me.workshop, Profile.selected_kite(), Profile.KITES, me.xp)
		if Game.flags.has("workshop-pick"):  # dev shots: frame,tail[,paper] picked, not saved
			var pick := String(Game.flags["workshop-pick"]).split(",")
			for i in pick.size():
				_workshop.choose(["frame", "tail", "paper"][mini(i, 2)], pick[i])
		_show_build(false)
		return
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
		if card.spool:
			# A locked spool still shows what it is, and when it opens.
			_select(card, true)
			if PlayerRecord.SPOOLS.unlocks_last(card.spool):
				_show_toast("%s unlocks last of the spools, at %s XP. You need %s more." % [
					it.display_name, _thousands(it.xp_required), _thousands(need)])
				return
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
		var last := PlayerRecord.SPOOLS.unlock_note(s, PlayerRecord.PROGRESSION)
		if last != "":
			%About.text += "  " + last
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
	_fill_bars(values, animate)
	_refresh_use()


## Stat bars fill up from empty (or slide to the new values).
func _fill_bars(values: Array[float], from_empty: bool) -> void:
	var bars: Array[ProgressBar] = [%Weight, %Wind, %Cut]
	if _bar_tween:
		_bar_tween.kill()
	_bar_tween = create_tween().set_parallel()
	for i in 3:
		if from_empty:
			bars[i].value = 0.0
		_bar_tween.tween_property(bars[i], "value", values[i], 0.5).set_delay(0.06 * i) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _stat_names(names: Array) -> void:
	%WeightLabel.text = names[0]
	%WindLabel.text = names[1]
	%CutLabel.text = names[2]


func _refresh_use() -> void:
	if _tab == Tab.WORKSHOP:
		var me := Profile.player(0)
		var same := PlayerRecord.WORKSHOP.clean(me.workshop, Profile.KITES, me.xp) == _workshop.build
		_use.icon = UiFx.framed_icon(_use, PLAY_ICON if Game.kite_select_from_match else CHECK_ICON)
		_use.disabled = same and not Game.kite_select_from_match
		_use.text = "SAVE AND FLY" if Game.kite_select_from_match else ("BUILD SAVED" if same else "SAVE BUILD")
		return
	var it := _selected.item()
	if not _selected.unlocked:
		if _selected.kite and _selected.kite.festival != "":
			_use.text = "RETURNS %s" % Festivals.return_date(it.festival).to_upper()
		else:
			_use.text = "UNLOCKS AT LEVEL %d" % PlayerRecord.PROGRESSION.level_for_xp(it.xp_required)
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
	if _tab == Tab.WORKSHOP:
		Profile.set_workshop(_workshop.build)
		if Game.kite_select_from_match:
			Game.start_match(Game.selected_location, Game.Prep.GEAR)
			return
		_refresh_use()
		_show_toast("Build saved. It goes on whichever kite you fly.")
		return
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


## The workshop: its panel in place of the card grid, and the effect line under the preview's
## description.
func _build_workshop() -> void:
	_workshop = WorkshopPanel.new()
	_workshop.name = "Workshop"
	_workshop.visible = false
	var col := %Scroll.get_parent() as Control
	col.add_child(_workshop)
	col.move_child(_workshop, %Scroll.get_index() + 1)
	_workshop.changed.connect(func(_b: Dictionary) -> void: _show_build(true))
	_workshop.locked_picked.connect(_show_toast)
	_effect = HFlowContainer.new()
	_effect.name = "Effect"
	_effect.visible = false
	_effect.add_theme_constant_override(&"h_separation", 18)
	_effect.add_theme_constant_override(&"v_separation", 4)
	var about := %About as Control
	about.get_parent().add_child(_effect)
	about.get_parent().move_child(_effect, about.get_index() + 1)


## The kite you fly with the build being made: preview, stats and the effect line.
func _show_build(animate: bool) -> void:
	var me := Profile.player(0)
	var base := Profile.selected_kite()
	var k := PlayerRecord.WORKSHOP.apply(base, _workshop.build, Profile.KITES, me.xp)
	var big: KitePreview = %BigPreview
	big.visible = true
	%BigSpool.visible = false
	big.kite = k
	if animate:
		big.pop()
	var w := PlayerRecord.WORKSHOP
	%KiteName.text = "Your %s" % base.display_name
	var paper := String(_workshop.build["paper"])
	var tail := w.tail_of(_workshop.build, base)
	%About.text = "%s frame, %s, %s." % [w.frame(_workshop.build["frame"]).display_name,
		"the tail matched to the wind" if tail == null and base.own_tail == null \
			else (tail if tail else base.own_tail).describe(),
		"its own paper" if paper == "" else "paper: %s" % k.variant().display_name.to_lower()]
	_fill_effect(w.effect(_workshop.build, base))
	_stat_names(["WEIGHT", "WIND RESPONSE", "CUT STRENGTH"])
	%WeightWord.text = _word(k.weight, ["Very light", "Light", "Medium", "Heavy", "Very heavy"])
	%WindWord.text = _word(k.wind_response, ["Very slow", "Slow", "Steady", "Quick", "Very quick"])
	%CutWord.text = _word(k.cut_strength, ["Mild", "Fair", "Sharp", "Very sharp", "Razor"])
	(%StageGlow as TierFrame).tier = base.tier
	(%StageFrame as TierFrame).tier = base.tier
	(%StageGlow as TierFrame).glow_color = k.body_color
	var values: Array[float] = [k.weight, k.wind_response, k.cut_strength]
	_fill_bars(values, not animate)
	_refresh_use()


## "Weight +5%, wind response -3%, cut strength +4%", each with an arrow: up or down as the
## value moves, green when that is better (lighter, quicker, sharper) and red when worse.
func _fill_effect(e: Vector3i) -> void:
	for c in _effect.get_children():
		c.queue_free()
	var caption := Label.new()
	caption.theme_type_variation = &"CaptionLabel"
	caption.text = "EFFECT"
	_effect.add_child(caption)
	if e == Vector3i.ZERO:
		var none := Label.new()
		none.theme_type_variation = &"DimLabel"
		none.text = "No change from the standard build"
		_effect.add_child(none)
		return
	var good := WorkshopCatalog.goodness(e)
	var names := ["Weight", "Wind response", "Cut strength"]
	for i in 3:
		if e[i] == 0:
			continue
		var item := HBoxContainer.new()
		item.add_theme_constant_override(&"separation", 4)
		var arrow := EffectArrow.new()
		arrow.direction = 1 if e[i] > 0 else -1
		arrow.better = good[i] > 0
		item.add_child(arrow)
		var label := Label.new()
		label.theme_type_variation = &"BetterLabel" if good[i] > 0 else &"WorseLabel"
		label.text = "%s %+d%%" % [names[i], e[i]]
		item.add_child(label)
		_effect.add_child(item)


## The workshop's effect line as plain text (tests).
func effect_text() -> String:
	var parts: Array[String] = []
	for c in _effect.get_children():
		if c is Label:
			continue
		for l in c.get_children():
			if l is Label:
				parts.append(l.text)
	return ", ".join(parts)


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
