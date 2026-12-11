-- Ghuri server module (Sprint 6): friend invites. Nakama loads every .lua file in
-- data/modules at start (docker-compose.yml mounts this folder there).
--
-- Join Friend: the host calls the "invite_friend" RPC. It creates an authoritative match
-- (ghuri_match.lua) for the two of them and sends the friend a notification with its id.
-- The host joins the match and waits; the friend joins it from the notification, or
-- declines it ("decline_invite").

local nk = require("nakama")

-- Notification codes (the game reads them in src/online/online.gd).
local INVITE_CODE = 101       -- a friend wants to fly with you: {match_id, from_id, from_name, location}
local INVITE_GONE_CODE = 102  -- that invite was cancelled or expired: {match_id}

local function is_friend(user_id, other_id)
  local cursor = nil
  repeat
    local friends, next_cursor = nk.friends_list(user_id, 100, 0, cursor)
    for _, f in ipairs(friends or {}) do
      if f.user.user_id == other_id then
        return true
      end
    end
    cursor = next_cursor
  until cursor == nil or cursor == ""
  return false
end

-- Payload: {friend_id, location}. Returns {match_id}.
local function invite_friend(context, payload)
  local args = nk.json_decode(payload or "{}")
  local friend_id = args.friend_id
  if friend_id == nil or friend_id == "" or friend_id == context.user_id then
    error({"pick a friend to invite", 3})
  end
  if not is_friend(context.user_id, friend_id) then
    error({"you can only invite friends", 9})
  end
  local users = nk.users_get_id({friend_id})
  if users == nil or #users == 0 then
    error({"no such player", 5})
  end
  local location = args.location
  if location ~= "rooftop" and location ~= "field" then
    location = "rooftop"
  end
  local match_id = nk.match_create("ghuri_match", {
    host_id = context.user_id, host_name = context.username,
    guest_id = friend_id, guest_name = users[1].username,
    location = location,
  })
  nk.notification_send(friend_id, context.username .. " wants to fly kites", {
    match_id = match_id, from_id = context.user_id, from_name = context.username, location = location,
  }, INVITE_CODE, context.user_id, true)
  return nk.json_encode({match_id = match_id})
end
nk.register_rpc(invite_friend, "invite_friend")

-- Payload: {match_id}. The match tells the host and closes.
local function decline_invite(context, payload)
  local args = nk.json_decode(payload or "{}")
  if args.match_id ~= nil and args.match_id ~= "" then
    pcall(nk.match_signal, args.match_id, nk.json_encode({kind = "decline", user_id = context.user_id}))
  end
  return "{}"
end
nk.register_rpc(decline_invite, "decline_invite")

return {INVITE_CODE = INVITE_CODE, INVITE_GONE_CODE = INVITE_GONE_CODE}
