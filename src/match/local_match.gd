class_name LocalMatch
extends Match
## A local two-player match on one PC: player 1 flies from the player's spot on their own keys
## (the left of the keyboard or the first gamepad), player 2 from the rival's spot (the right
## of the keyboard or the second gamepad). There is no AI. Rules, clock, respawns, restart and
## cutting are the single-player ones (Match). Each player flies the kite and spool chosen in
## their own profile record; player 2's kite wears its next colourway if it matches player
## 1's. Both lines use the same tuning file (set in local_match.tscn). There is no walk to the
## spot: both players check their gear there first.
##
## Online play (Sprint 6) can add its own controller beside this one, the same way.

## Input actions of each player (PlayerInput.prefix).
const PREFIXES := ["p1_", "p2_"]


func is_two_player() -> bool:
	return true


func can_walk_in() -> bool:
	return false


## Player 1's nosedive penalty goes in profile record 1, player 2's in record 2.
func penalty_key(flyer: Flyer) -> String:
	return "Player2" if flyer == rival else "Player"


func _setup_gear() -> void:
	var one := Game.player_kite(0)
	var two := Game.player_kite(1)
	_apply_kite(player, one)
	# The same kite in the same colours: player 2's wears the next colourway.
	_apply_kite(rival, two, KiteType.same_colours(one, two))
	player.spool_type = Game.player_spool(0)
	rival.spool_type = Game.player_spool(1)


func _setup_pilots() -> void:
	if Game.autopilot:
		# Demos and screenshots: the AI flies both kites.
		_add_ai(player, rival)
		_add_ai(rival, player)
		return
	_add_input(player, PREFIXES[0])
	_add_input(rival, PREFIXES[1])


## Both players: player 1 (record 0, "p1_" keys) and player 2 (record 1, "p2_" keys, the next
## colourway when both fly the same kite in the same colours). Autopilot runs have nobody.
func human_players() -> Array[Dictionary]:
	if Game.no_players():
		return []
	return [
		{"flyer": player, "slot": 0, "prefix": PREFIXES[0], "kite": player_kite,
			"spool": player.spool_type, "second_colours": false},
		{"flyer": rival, "slot": 1, "prefix": PREFIXES[1], "kite": rival_kite,
			"spool": rival.spool_type, "second_colours": rival.kite_second},
	]


## Player 1 or 2 (index 0 or 1) as a flyer.
func flyer_of(index: int) -> Flyer:
	return player if index == 0 else rival


## Which player (0 or 1) flies this flyer.
func index_of(flyer: Flyer) -> int:
	return 1 if flyer == rival else 0
