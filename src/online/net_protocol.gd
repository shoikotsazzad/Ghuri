class_name NetProtocol
extends RefCounted
## Message codes of an online match. The same numbers are in the server's match handler
## (tools/nakama/modules/ghuri_match.lua); change both together.

## Client: kite pose and flyer state (binary), relayed to the other player.
const STATE := 1
## Client: the line's shape (binary), relayed.
const LINE := 2
## Client: ready, up, air (kite up or down), cut, crash (JSON), relayed; the server reads them.
const EVENT := 3
## Server: a phase change.
const PHASE := 4
## Server: time left on the clock.
const CLOCK := 5
## Server: both scores.
const SCORE := 6
## Server: your match as recorded on your online account (the XP, your progress after it).
const RESULT := 7
## Server: the other player left.
const LEFT := 8
## Client: {t}, answered by PONG {t, s} (the client's time back and the server's), for the
## round trip and the server clock.
const PING := 9
const PONG := 10
## Server: both players are in {seed, location, server_time, host, guest}.
const START := 20
## Server: the invite timed out.
const EXPIRED := 21
## Server: the friend declined.
const DECLINED := 22
## Server: who is in the match {inside: [user ids]}.
const LOBBY := 23

## Notification codes (tools/nakama/modules/ghuri.lua).
const INVITE_CODE := 101
const INVITE_GONE_CODE := 102
