class_name OnlineSettings
extends Resource
## Online play with friends (Sprint 6): where the Nakama server is, and the network timings.

@export_group("Server")
## Address of the Nakama server (127.0.0.1: the local test server in tools/nakama).
@export var host := "127.0.0.1"
## Port of its client API and realtime socket.
@export_range(1, 65535, 1) var port := 7350
## "http" for the local server, "https" for a hosted one (the socket follows: ws / wss).
@export_enum("http", "https") var scheme := "http"
## The server's socket key (tools/nakama/local.yml, socket.server_key).
@export var server_key := "defaultkey"
## Seconds before a request to the server gives up.
@export_range(1, 30, 1) var request_timeout := 4

@export_group("Friends and invites")
## How often the friends list refreshes while it is on screen, s.
@export_range(2.0, 60.0, 0.5) var friends_refresh := 8.0
## How long the host waits for a friend to answer an invite, s (the server ends it after
## its own INVITE_SECONDS too).
@export_range(10.0, 600.0, 5.0) var invite_wait := 120.0
## An invite older than this is dropped from the list, s. A backup: the server already
## tells you when an invite is cancelled or runs out. Leave room for a wrong PC clock.
@export_range(60.0, 3600.0, 10.0) var invite_stale_after := 720.0

@export_group("Match sync")
## Kite pose and flyer state packets per second.
@export_range(5.0, 60.0, 1.0) var state_rate := 20.0
## Line shape packets per second.
@export_range(1.0, 30.0, 1.0) var line_rate := 10.0
## Pings per second (round trip and the server clock).
@export_range(0.2, 5.0, 0.1) var ping_rate := 1.0
## The friend's kite is drawn at least this far in the past, s.
@export_range(0.0, 0.5, 0.01) var interp_delay_min := 0.06
## ...and at most this far, s (the delay follows the measured jitter in between).
@export_range(0.05, 1.0, 0.01) var interp_delay_max := 0.2
## When packets are late, the friend's kite carries on with its last velocity for this
## long, s, then holds still.
@export_range(0.0, 1.0, 0.01) var extrapolate_limit := 0.25
## How strongly the friend's line is pulled toward the points they send, per second.
@export_range(0.0, 30.0, 0.5) var line_follow := 8.0
## The server schedules phase changes (launch, countdown, fight) this far ahead on its clock,
## so both PCs change at the same moment, s. The server reads it too: rerun
## tools/nakama/export_tuning.gd after changing it.
@export_range(0.0, 2.0, 0.05) var phase_lead := 0.25

@export_group("Connection")
## A round trip longer than this turns the connection icon amber, s.
@export_range(0.05, 2.0, 0.01) var slow_round_trip := 0.25
## No packet from the friend for this long: amber, s.
@export_range(0.1, 5.0, 0.1) var quiet_after := 1.0
## No packet for this long: red, "Connection lost", s.
@export_range(1.0, 30.0, 0.5) var lost_after := 5.0
## No packet from the friend for this long ends the match with no result, s.
@export_range(5.0, 120.0, 1.0) var friend_gone_after := 15.0

@export_group("Progress")
## After an online match, how long the result screen waits (beyond its own delay) for the
## server's record of it before saving it on this PC instead (to sync later), s.
@export_range(0.5, 30.0, 0.5) var result_wait := 4.0
