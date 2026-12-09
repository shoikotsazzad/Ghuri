extends Control
## The kite shop: a card for every kite (picture, name, stats, the XP a locked one needs)
## and a large turning preview of the selected kite with a Use button. Locked kites show
## what they need and can't be selected. Opened from a match (pause menu or result screen),
## choosing a kite starts a new match at the same place.
## Menu code only: it talks to Game (scene flow) and Profile (XP and the chosen kite).

const CARD_SCENE := preload("res://src/ui/kite_card.tscn")
const CHECK_ICON := preload("res://assets/ui/icons/check.png")
const PLAY_ICON := preload("res://assets/ui/icons/play.png")
const LOCK_ICON := preload("res://assets/ui/icons/locked.png")

## How long the "locked" message stays up, s.
@export var toast_seconds := 2.6

var _cards: Array[KiteCard] = []
var _selected: KiteCard
var _toast_tween: Tween

@onready var _grid: GridContainer = %Grid
@onready var _use: Button = %UseButton


func _ready() -> void:
	var in_use := Profile.selected_kite()
	for k in Profile.KITES.kites:
		var card := CARD_SCENE.instantiate() as KiteCard
		_grid.add_child(card)
		card.setup(k, k.is_unlocked(Profile.xp), k == in_use)
		card.picked.connect(_on_picked)
		_cards.append(card)
	_use.pressed.connect(_on_use)
	%BackButton.pressed.connect(Game.go_to_menu)
	if Game.kite_select_from_match:
		%Title.text = "Choose your kite"
		%BackButton.text = "Main menu"
		%Hint.text = "Pick a kite, then fly at the %s." % Game.location_display_name().to_lower()
	for card in _cards:
		if card.kite == in_use:
			_select(card)
			card.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		Game.go_to_menu()


func _on_picked(card: KiteCard) -> void:
	if not card.unlocked:
		card.shake()
		var need := card.kite.xp_required - Profile.xp
		_show_toast("%s unlocks at %s XP. You need %s more." % [
			card.kite.display_name, _thousands(card.kite.xp_required), _thousands(need)])
		return
	_select(card)


func _select(card: KiteCard) -> void:
	_selected = card
	for c in _cards:
		c.set_selected(c == card)
	var k := card.kite
	%BigPreview.kite = k
	%KiteName.text = k.display_name
	%About.text = k.description
	%Weight.value = k.weight
	%Wind.value = k.wind_response
	%Cut.value = k.cut_strength
	%WeightWord.text = _word(k.weight, ["Very light", "Light", "Medium", "Heavy", "Very heavy"])
	%WindWord.text = _word(k.wind_response, ["Very slow", "Slow", "Steady", "Quick", "Very quick"])
	%CutWord.text = _word(k.cut_strength, ["Mild", "Fair", "Sharp", "Very sharp", "Razor"])
	_refresh_use()


func _refresh_use() -> void:
	var k := _selected.kite
	var in_use := Profile.selected_kite() == k
	if Game.kite_select_from_match:
		_use.text = "Fly with this kite"
		_use.icon = PLAY_ICON
		_use.disabled = false
	elif in_use:
		_use.text = "In use"
		_use.icon = CHECK_ICON
		_use.disabled = true
	else:
		_use.text = "Use this kite"
		_use.icon = CHECK_ICON
		_use.disabled = false


func _on_use() -> void:
	if _selected == null or not Profile.select_kite(_selected.kite):
		return
	for c in _cards:
		c.set_in_use(c == _selected)
	if Game.kite_select_from_match:
		Game.start_match(Game.selected_location)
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
