-- Ghuri online match (Sprint 6): the referee between two friends. It never runs physics;
-- each PC simulates its own kite and line and sends its state, which this relays to the
-- other PC. Created by the "invite_friend" RPC (ghuri.lua) for one host and one guest.
--
-- The lobby: only the host and the invited guest may join. When both are in, START goes to
-- both with the wind seed, the location and both players' kites. An invite nobody answers
-- expires; the guest can decline it.
--
-- Op codes (the same numbers are in src/online/net_protocol.gd):
local OP = {
  STATE = 1,     -- client: kite pose and flyer state (binary), relayed to the other player
  LINE = 2,      -- client: line shape (binary), relayed
  EVENT = 3,     -- client: launch, helper, cut, crash... (JSON), relayed
  PHASE = 4,     -- server: phase changes
  CLOCK = 5,     -- server: time left
  SCORE = 6,     -- server: both scores
  RESULT = 7,    -- server: the result and XP
  LEFT = 8,      -- server: the other player left
  PING = 9,      -- client: {t}
  PONG = 10,     -- server: {t, s} (the client's time back, and the server's)
  START = 20,    -- server: both are in {seed, location, server_time, host, guest}
  EXPIRED = 21,  -- server: the invite timed out
  DECLINED = 22, -- server: the guest declined
  LOBBY = 23,    -- server: who is in {inside = [user ids]}
}

local nk = require("nakama")

local TICK_RATE = 10        -- loops per second
local INVITE_SECONDS = 120  -- how long the host waits for the guest
local EMPTY_SECONDS = 15    -- a started match with nobody connected closes after this
local INVITE_GONE_CODE = 102  -- kept (persistent), so a guest who was offline drops the invite too

local M = {}

local function player_info(state, who)
  local l = state.lobby[who.id] or {}
  return {id = who.id, name = who.name, level = l.level or 1, kite = l.kite or "", spool = l.spool or ""}
end

local function other_presence(state, user_id)
  for id, p in pairs(state.presences) do
    if id ~= user_id then
      return p
    end
  end
  return nil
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
  }
  return state, TICK_RATE, nk.json_encode({host = params.host_id, guest = params.guest_id})
end

function M.match_join_attempt(context, dispatcher, tick, state, presence, metadata)
  local uid = presence.user_id
  if uid ~= state.host.id and uid ~= state.guest.id then
    return state, false, "not invited"
  end
  if state.ended then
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
    dispatcher.broadcast_message(OP.START, nk.json_encode({
      seed = state.seed, location = state.location, server_time = nk.time(),
      host = player_info(state, state.host), guest = player_info(state, state.guest),
    }))
  end
  return state
end

function M.match_leave(context, dispatcher, tick, state, presences)
  for _, p in ipairs(presences) do
    state.presences[p.user_id] = nil
    if state.started then
      dispatcher.broadcast_message(OP.LEFT, nk.json_encode({user_id = p.user_id}))
    elseif p.user_id == state.host.id then
      -- The host stopped waiting: the invite is gone.
      state.ended = true
      nk.notification_send(state.guest.id, "Invite cancelled", {match_id = context.match_id},
        INVITE_GONE_CODE, state.host.id, true)
    end
  end
  return state
end

function M.match_loop(context, dispatcher, tick, state, messages)
  if state.ended then
    return nil
  end
  for _, m in ipairs(messages) do
    local op = m.op_code
    if op == OP.PING then
      local ok, ping = pcall(nk.json_decode, m.data)
      if ok and ping then
        dispatcher.broadcast_message(OP.PONG, nk.json_encode({t = ping.t, s = nk.time()}), {m.sender})
      end
    elseif op == OP.STATE or op == OP.LINE or op == OP.EVENT then
      local other = other_presence(state, m.sender.user_id)
      if other then
        dispatcher.broadcast_message(op, m.data, {other}, m.sender)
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
  elseif next(state.presences) == nil then
    state.empty_since = state.empty_since or tick
    if tick - state.empty_since > EMPTY_SECONDS * TICK_RATE then
      return nil
    end
  end
  return state
end

function M.match_signal(context, dispatcher, tick, state, data)
  local ok, msg = pcall(nk.json_decode, data)
  if ok and msg and msg.kind == "decline" and not state.started and msg.user_id == state.guest.id then
    dispatcher.broadcast_message(OP.DECLINED, nk.json_encode({user_id = msg.user_id}))
    state.ended = true
  end
  return state, ""
end

function M.match_terminate(context, dispatcher, tick, state, grace_seconds)
  return state
end

return M
