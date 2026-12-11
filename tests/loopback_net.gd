extends Node
## One PC's end of the loopback stand-in for the Nakama server (headless tests): what an
## OnlineMatch needs from the Online autoload (OnlineMatch.net), wired to a LoopbackReferee.

signal match_message(op: int, data: PackedByteArray, user_id: String)
signal lobby_event(kind: String, data: Dictionary)

var user_id := ""
var username := ""
## The spool this player flies (what the game sends when it joins a match).
var spool_id := ""
var current_match: Dictionary = {}
var round_trip := 0.08
## This PC's error in its estimate of the server clock, s.
var clock_error := 0.0
var referee: Node
## The server time the referee was last heard from (it answers pings every second).
var _heard_at := 0.0


func in_match() -> bool:
	return not current_match.is_empty()


func server_time() -> float:
	return referee.server_time() + clock_error


## Seconds since anything came from the referee (as Online.server_quiet_time()).
func server_quiet_time() -> float:
	return referee.server_time() - _heard_at if in_match() and _heard_at > 0.0 else 0.0


func send_bytes(op: int, data: PackedByteArray) -> void:
	if in_match():
		referee.from_client(self, op, data)


func send_json(op: int, data: Dictionary) -> void:
	send_bytes(op, JSON.stringify(data).to_utf8_buffer())


func leave_match() -> void:
	if in_match():
		current_match = {}
		referee.left(self)


## A message from the referee reaching this PC.
func receive(op: int, data: PackedByteArray, from_id: String) -> void:
	if not in_match():
		return
	_heard_at = referee.server_time()
	if op == NetProtocol.PONG:
		return
	var kinds := {NetProtocol.START: "start", NetProtocol.DECLINED: "declined",
		NetProtocol.EXPIRED: "expired", NetProtocol.LEFT: "left", NetProtocol.LOBBY: "lobby"}
	if kinds.has(op):
		var v: Variant = JSON.parse_string(data.get_string_from_utf8())
		lobby_event.emit(kinds[op], v if typeof(v) == TYPE_DICTIONARY else {})
	else:
		match_message.emit(op, data, from_id)
