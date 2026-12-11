-- Ghuri online match (Sprint 6): the referee between two friends. It never runs physics:
-- each PC flies its own kite, decides the cuts of its own line and sends its state, which
-- this relays to the other PC. Created by the "invite_friend" RPC (ghuri.lua) for one host
-- and one guest.
--
-- The lobby: only the host and the invited guest may join. When both are in, START goes to
-- both with the wind seed, the location and both players' kites, and the gear check
-- begins ("prep"). An invite nobody answers expires; the guest can decline it.
--
-- The match: the launch starts when both have sent "ready" (gear checked), the countdown
-- when both have sent "up" (kite up) or the launch takes too long, then the fight runs on
-- the clock. Each "cut" scores for the other player; first to cuts_to_win, or the most cuts
-- at time-up, wins. Phase changes are sent ahead with their time on the server clock
-- ("at", ms) so both PCs change together. If a player leaves, the match ends with no result.
-- The numbers come from ghuri_tuning.lua (made by tools/nakama/export_tuning.gd).
--
-- XP: when a match whose fight began ends, both players' match goes on their accounts
-- (ghuri_profile.lua, once per match id) and each player still here gets RESULT with the XP.
-- Time up comes from each player's "air" events (their kite went up or came down, at time
-- `t` on the shared clock), counted only during the fight; a cut marked "early" (too soon on
-- a glass spool) costs its owner the spool's penalty. A match called off after the fight
-- began counts as no contest: no result XP, but cuts and time up count.
--
-- Op codes (the same numbers are in src/online/net_protocol.gd):
local OP = {
  STATE = 1,     -- client: kite pose and flyer state (binary), relayed to the other player
  LINE = 2,      -- client: line shape (binary), relayed
  EVENT = 3,     -- client: {kind = ready|up|air|cut|crash, t, life, point, up, early} (JSON), relayed and read
  PHASE = 4,     -- server: {phase, at, duration, result, reason}
  CLOCK = 5,     -- (not used: the clock follows the "playing" phase's start time)
  SCORE = 6,     -- server: {host, guest, victim, attacker}
  RESULT = 7,    -- server: your match as recorded on your account {match_id, outcome, xp, old_xp, new_xp, badges, profile...}
  LEFT = 8,      -- server: {user_id}, a player left
  PING = 9,      -- client: {t}
  PONG = 10,     -- server: {t, s} (the client's time back, and the server's in ms)
  START = 20,    -- server: both are in {seed, location, server_time, host, guest}
  EXPIRED = 21,  -- server: the invite timed out
  DECLINED = 22, -- server: the guest declined
  LOBBY = 23,    -- server: who is in {inside = [user ids]}
}

local nk = require("nakama")
local T = require("ghuri_tuning")
local profile = require("ghuri_profile")

local TICK_RATE = 10          -- loops per second
local INVITE_SECONDS = 120    -- how long the host waits for the guest
local EMPTY_SECONDS = 15      -- a started match with nobody connected closes after this
local FINISHED_SECONDS = 300  -- a finished match closes after this even if someone stays
local INVITE_GONE_CODE = 102  -- kept (persistent), so a guest who was offline drops the invite too

local M = {}

local function player_info(state, who)
  local l = state.lobby[who.id] or {}
  return {id = who.id, name = who.name, level = l.level or 1, kite = l.kite or "", spool = l.spool or ""}
end

local function other_id(state, user_id)
  if user_id == state.host.id then
    return state.guest.id
  end
  return state.host.id
end

local function other_presence(state, user_id)
  for id, p in pairs(state.presences) do
    if id ~= user_id then
      return p
    end
  end
  return nil
end

-- Tell both players about a phase starting at `at` (server ms).
local function set_phase(dispatcher, state, phase, at, extra)
  state.phase = phase
  state.phase_at = at
  local msg = {phase = phase, at = at}
  for k, v in pairs(extra or {}) do
    msg[k] = v
  end
  dispatcher.broadcast_message(OP.PHASE, nk.json_encode(msg))
end

local function lead_ms()
  return math.floor(T.online.phase_lead * 1000)
end

-- The countdown at `at`, and the fight right after it (both sent now).
local function start_countdown(dispatcher, state, at)
  set_phase(dispatcher, state, "countdown", at)
  state.playing_at = at + math.floor(T.match.countdown * 1000)
  dispatcher.broadcast_message(OP.PHASE, nk.json_encode({
    phase = "playing", at = state.playing_at, duration = T.match.duration}))
end

-- Adds the part of [from_ms, to_ms] that falls in the fight to a player's time up.
local function count_air(state, uid, from_ms, to_ms)
  if state.playing_at <= 0 then
    return
  end
  local lo = math.max(from_ms, state.playing_at)
  local hi = math.min(to_ms, state.playing_at + T.match.duration * 1000)
  if hi > lo then
    state.air[uid].total = state.air[uid].total + (hi - lo)
  end
end

-- A player's kite went up or came down at `t` (s on the shared clock, since START).
local function air_event(state, uid, up, t, now)
  local a = state.air[uid]
  local at = math.min(state.started_at + t * 1000, now + 1000)  -- never far ahead of the server
  at = math.max(at, a.last or 0)
  a.last = at
  if up and a.since == nil then
    a.since = at
  elseif not up and a.since ~= nil then
    count_air(state, uid, a.since, at)
    a.since = nil
  end
end

-- One player's match, as their account records it.
local function match_entry(state, uid, result)
  local outcome = "none"
  if result == "draw" then
    outcome = "draw"
  elseif result == "host" or result == "guest" then
    local winner = result == "host" and state.host.id or state.guest.id
    outcome = uid == winner and "win" or "loss"
  end
  local against = state.score[other_id(state, uid)]
  local lobby = state.lobby[uid] or {}
  return {outcome = outcome, cuts = state.score[uid], against = against,
    survival = math.min(state.air[uid].total / 1000, T.match.duration),
    early_snaps = math.min(state.early[uid], against), spool = lobby.spool or ""}
end

-- Both players' match goes on their accounts, and each player still here gets RESULT. A match
-- called off before the fight began gives nothing.
local function record_results(dispatcher, state, result, now)
  if state.playing_at <= 0 or now < state.playing_at then
    return
  end
  for _, who in ipairs({state.host, state.guest}) do
    local e = match_entry(state, who.id, result)
    local ok, report, p = pcall(profile.record, who.id, state.match_id, e)
    if not ok then
      nk.logger_error(("ghuri_match: couldn't save the match for %s: %s"):format(who.id, tostring(report)))
    elseif report ~= nil and state.presences[who.id] ~= nil then
      dispatcher.broadcast_message(OP.RESULT, nk.json_encode({
        match_id = state.match_id, outcome = e.outcome, cuts = e.cuts, against = e.against,
        survival = e.survival, early_snaps = e.early_snaps,
        xp = report.xp, old_xp = report.old_xp, new_xp = report.new_xp, badges = report.badges,
        profile = profile.public(p),
      }), {state.presences[who.id]})
    end
  end
end

local function finish(dispatcher, state, result, reason)
  if state.phase == "finished" then
    return
  end
  local now = nk.time()
  state.result = result
  for uid, a in pairs(state.air) do
    if a.since ~= nil then
      count_air(state, uid, a.since, now)
      a.since = nil
    end
  end
  set_phase(dispatcher, state, "finished", now, {
    result = result, reason = reason,
    host_cuts = state.score[state.host.id], guest_cuts = state.score[state.guest.id]})
  record_results(dispatcher, state, result, now)
end

local function result_by_score(state)
  local h, g = state.score[state.host.id], state.score[state.guest.id]
  if h > g then
    return "host"
  elseif g > h then
    return "guest"
  end
  return "draw"
end

local function both(set, state)
  return set[state.host.id] and set[state.guest.id]
end

-- An event a player sent about their own flyer.
local function on_event(dispatcher, state, uid, e)
  local now = nk.time()
  if e.kind == "ready" and state.phase == "prep" then
    state.ready[uid] = true
    if both(state.ready, state) then
      set_phase(dispatcher, state, "launch", now + lead_ms())
    end
  elseif e.kind == "up" and state.phase == "launch" then
    state.up[uid] = true
    if both(state.up, state) then
      start_countdown(dispatcher, state, math.max(now, state.phase_at) + lead_ms())
    end
  elseif e.kind == "air" and (state.phase == "launch" or state.phase == "countdown" or state.phase == "playing") then
    air_event(state, uid, e.up == true, tonumber(e.t) or 0, now)
  elseif e.kind == "cut" and state.phase == "playing" then
    -- The owner of a line decides its cut; a kite (life) is cut only once.
    local life = tonumber(e.life) or -1
    if state.cut_lives[uid] == life then
      return
    end
    state.cut_lives[uid] = life
    if e.early == true then
      state.early[uid] = state.early[uid] + 1  -- too soon on a glass spool: the owner's XP penalty
    end
    local attacker = other_id(state, uid)
    state.score[attacker] = state.score[attacker] + 1
    dispatcher.broadcast_message(OP.SCORE, nk.json_encode({
      host = state.score[state.host.id], guest = state.score[state.guest.id],
      victim = uid, attacker = attacker}))
    if T.match.cuts_to_win > 0 and state.score[attacker] >= T.match.cuts_to_win then
      finish(dispatcher, state, attacker == state.host.id and "host" or "guest", "cuts")
    end
  end
end

function M.match_init(context, params)
  local state = {
    host = {id = params.host_id, name = params.host_name},
    guest = {id = params.guest_id, name = params.guest_name},
    location = params.location or "rooftop",
    presences = {},   -- user id -> presence
    lobby = {},       -- user id -> {level, kite, spool}
    started = false,
    ended = false,
    empty_since = nil,
    seed = math.floor(nk.time() % 999999937) + 1,  -- the wind seed; differs per match
    phase = "lobby",  -- lobby, prep, launch, countdown, playing, finished
    phase_at = 0,     -- server ms the phase began (or begins)
    playing_at = 0,
    ready = {},
    up = {},
    score = {[params.host_id] = 0, [params.guest_id] = 0},
    cut_lives = {},
    result = nil,
    match_id = context.match_id,
    started_at = 0,   -- server ms of START: the players' shared clock counts from here
    air = {[params.host_id] = {total = 0}, [params.guest_id] = {total = 0}},  -- ms up in the fight
    early = {[params.host_id] = 0, [params.guest_id] = 0},  -- cuts too soon on a glass spool
  }
  return state, TICK_RATE, nk.json_encode({host = params.host_id, guest = params.guest_id})
end

function M.match_join_attempt(context, dispatcher, tick, state, presence, metadata)
  local uid = presence.user_id
  if uid ~= state.host.id and uid ~= state.guest.id then
    return state, false, "not invited"
  end
  if state.ended or state.started then
    return state, false, "match over"
  end
  if state.presences[uid] ~= nil then
    return state, false, "already in"
  end
  metadata = metadata or {}
  state.lobby[uid] = {level = tonumber(metadata.level) or 1, kite = metadata.kite or "", spool = metadata.spool or ""}
  return state, true
end

function M.match_join(context, dispatcher, tick, state, presences)
  for _, p in ipairs(presences) do
    state.presences[p.user_id] = p
  end
  state.empty_since = nil
  local inside = {}
  for id, _ in pairs(state.presences) do
    table.insert(inside, id)
  end
  dispatcher.broadcast_message(OP.LOBBY, nk.json_encode({inside = inside}))
  if not state.started and state.presences[state.host.id] and state.presences[state.guest.id] then
    state.started = true
    local now = nk.time()
    state.started_at = now
    state.match_id = state.match_id or context.match_id
    dispatcher.broadcast_message(OP.START, nk.json_encode({
      seed = state.seed, location = state.location, server_time = now,
      host = player_info(state, state.host), guest = player_info(state, state.guest),
    }))
    set_phase(dispatcher, state, "prep", now)
  end
  return state
end

function M.match_leave(context, dispatcher, tick, state, presences)
  for _, p in ipairs(presences) do
    state.presences[p.user_id] = nil
    if state.started then
      dispatcher.broadcast_message(OP.LEFT, nk.json_encode({user_id = p.user_id}))
      finish(dispatcher, state, "none", "left")
    elseif p.user_id == state.host.id then
      -- The host stopped waiting: the invite is gone.
      state.ended = true
      nk.notification_send(state.guest.id, "Invite cancelled", {match_id = context.match_id},
        INVITE_GONE_CODE, state.host.id, true)
    end
  end
  return state
end

-- Phase changes that come with time: the launch running out, the countdown ending, the
-- clock running out. Returns false when the match should close.
local function advance(dispatcher, state)
  local now = nk.time()
  if state.phase == "launch" and now >= state.phase_at + T.match.launch_time_limit * 1000 then
    start_countdown(dispatcher, state, now + lead_ms())
  elseif state.phase == "countdown" and now >= state.playing_at then
    state.phase = "playing"
    state.phase_at = state.playing_at
  elseif state.phase == "playing" and now >= state.phase_at + T.match.duration * 1000 then
    finish(dispatcher, state, result_by_score(state), "time")
  elseif state.phase == "finished" and now >= state.phase_at + FINISHED_SECONDS * 1000 then
    return false
  end
  return true
end

function M.match_loop(context, dispatcher, tick, state, messages)
  if state.ended then
    return nil
  end
  -- First the clock (so a cut that arrives just after time-up doesn't count), then messages.
  if state.started and not advance(dispatcher, state) then
    return nil
  end
  for _, m in ipairs(messages) do
    local op = m.op_code
    local uid = m.sender.user_id
    if op == OP.PING then
      local ok, ping = pcall(nk.json_decode, m.data)
      if ok and type(ping) == "table" then
        dispatcher.broadcast_message(OP.PONG, nk.json_encode({t = ping.t, s = nk.time()}), {m.sender})
      end
    elseif op == OP.STATE or op == OP.LINE or op == OP.EVENT then
      local other = other_presence(state, uid)
      if other then
        dispatcher.broadcast_message(op, m.data, {other}, m.sender)
      end
      if op == OP.EVENT then
        local ok, e = pcall(nk.json_decode, m.data)
        if ok and type(e) == "table" then
          on_event(dispatcher, state, uid, e)
        end
      end
    end
  end
  if not state.started then
    if tick > INVITE_SECONDS * TICK_RATE then
      dispatcher.broadcast_message(OP.EXPIRED, "{}")
      nk.notification_send(state.guest.id, "Invite expired", {match_id = context.match_id},
        INVITE_GONE_CODE, state.host.id, true)
      return nil
    end
    return state
  end
  if next(state.presences) == nil then
    state.empty_since = state.empty_since or tick
    if tick - state.empty_since > EMPTY_SECONDS * TICK_RATE then
      return nil
    end
  end
  return state
end

function M.match_signal(context, dispatcher, tick, state, data)
  local ok, msg = pcall(nk.json_decode, data)
  if ok and type(msg) == "table" and msg.kind == "decline" and not state.started and msg.user_id == state.guest.id then
    dispatcher.broadcast_message(OP.DECLINED, nk.json_encode({user_id = msg.user_id}))
    state.ended = true
  end
  return state, ""
end

function M.match_terminate(context, dispatcher, tick, state, grace_seconds)
  return state
end

return M
