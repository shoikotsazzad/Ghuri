-- Ghuri player progress (Sprint 6 D): XP, stats, recent matches, badges and the chosen kite
-- and spool, kept on the server for each account. The game's Player 1 record follows it
-- (src/core/profile.gd, src/online/progress_sync.gd).
--
-- Storage: collection "profile", key "progress", one object per account. Its owner can read
-- it; only the server writes it (permission_write 0), so XP comes only from here:
--   * the online match handler (ghuri_match.lua) records both players' match when it ends;
--   * the "profile_merge" RPC adds matches played away from the server (single player, local
--     two-player, an online match whose result never arrived) and, once, the progress a PC made
--     before it had an account. Each is capped at what matches can give, and each id counts
--     once, so a match sent twice (an answer lost on the way back) isn't counted twice. It also
--     sets the chosen kite and spool, if they are unlocked;
--   * "profile_get" reads it.
-- The XP and badge rules are the game's (PlayerRecord in src/core/player_record.gd); the
-- numbers come from ghuri_tuning.lua (tools/nakama/export_tuning.gd). The headless tests use a
-- GDScript copy (tests/loopback_profiles.gd). Change them together.

local nk = require("nakama")
local T = require("ghuri_tuning")

local M = {}

local COLLECTION = "profile"
local KEY = "progress"
local OUTCOMES = {win = 0, draw = 1, loss = 2, none = 3}  -- PlayerRecord.Outcome
local MERGED_KEEP = 200  -- ids of recorded matches remembered (repeats are ignored)
local WRITE_TRIES = 3    -- a write that lost a race (version changed) is tried again

local function find(list, id)
  for _, item in ipairs(list) do
    if item.id == id then
      return item
    end
  end
  return nil
end

local function has(list, value)
  for _, v in ipairs(list) do
    if v == value then
      return true
    end
  end
  return false
end

local function round(x)
  return math.floor(x + 0.5)
end

local function clamp(x, lo, hi)
  x = tonumber(x) or 0
  if x < lo then
    return lo
  elseif x > hi then
    return hi
  end
  return x
end

-- The most cuts one side can make in a match.
local function max_cuts()
  if T.match.cuts_to_win > 0 then
    return T.match.cuts_to_win
  end
  return math.floor(T.match.duration / math.max(T.match.respawn_delay, 1)) + 1
end

local function new_progress()
  return {
    xp = 0, matches = 0, wins = 0, losses = 0, draws = 0, cuts = 0,
    best_survival = 0, total_survival = 0,
    kite = T.kites[1].id, spool = T.spools[1].id,
    history = {}, badges = {}, missions = {}, merged = {},
  }
end

-- A player's progress and its storage version ("*" when none is stored yet).
function M.read(user_id)
  local objects = nk.storage_read({{collection = COLLECTION, key = KEY, user_id = user_id}})
  local fresh = new_progress()
  if objects == nil or #objects == 0 then
    return fresh, "*"
  end
  local p = objects[1].value or {}
  for k, v in pairs(fresh) do
    if p[k] == nil then
      p[k] = v
    end
  end
  return p, objects[1].version
end

-- Fails (raises) if someone else wrote it since it was read at `version`.
local function write(user_id, p, version)
  nk.storage_write({{collection = COLLECTION, key = KEY, user_id = user_id, value = p,
    version = version, permission_read = 1, permission_write = 0}})
end

-- What the game gets (without the ids of recorded matches).
function M.public(p)
  local out = {}
  for k, v in pairs(p) do
    if k ~= "merged" then
      out[k] = v
    end
  end
  return out
end

-- XP for one match, by part, as PlayerRecord.xp_for_match.
local function xp_for(outcome, cuts, survival, early_snaps, spool_id)
  local P = T.progression
  local from_result = 0
  if outcome == "win" then
    from_result = P.xp_win
  elseif outcome == "draw" then
    from_result = P.xp_draw
  elseif outcome == "loss" then
    from_result = P.xp_loss
  end
  local from_cuts = cuts * P.xp_per_cut
  local from_survival = round(survival * P.xp_per_survival_second)
  local spool = find(T.spools, spool_id)
  local penalty = early_snaps * (spool and spool.early_snap_xp or 0)
  local total = math.max(from_result + from_cuts + from_survival - penalty, 0)
  return {result = from_result, cuts = from_cuts, survival = from_survival,
    snaps = penalty > 0 and -penalty or 0, total = total}
end

local function every_kite_unlocked(xp)
  for _, k in ipairs(T.kites) do
    if xp < k.xp then
      return false
    end
  end
  return true
end

-- Badges `p` has earned now and didn't have, added to it (in the game's order). `this` holds
-- the tests of one match (hat_trick, survivor).
local function award(p, this)
  local checks = {
    first_win = p.wins >= 1,
    first_cut = p.cuts >= 1,
    hat_trick = this.hat_trick == true,
    survivor = this.survivor == true,
    regular = p.matches >= T.progression.regular_matches,
    collector = every_kite_unlocked(p.xp),
  }
  local earned = {}
  for _, id in ipairs(T.badges) do
    if checks[id] and not has(p.badges, id) then
      table.insert(p.badges, id)
      table.insert(earned, id)
    end
  end
  return earned
end

-- Adds one match to `p`, as PlayerRecord.record. `e`: {outcome, cuts, against, survival,
-- early_snaps, spool}, already checked. Returns {xp (by part), old_xp, new_xp, badges}.
local function add_match(p, e)
  local x = xp_for(e.outcome, e.cuts, e.survival, e.early_snaps, e.spool)
  local old_xp = p.xp
  p.xp = old_xp + x.total
  p.matches = p.matches + 1
  if e.outcome == "win" then
    p.wins = p.wins + 1
  elseif e.outcome == "loss" then
    p.losses = p.losses + 1
  elseif e.outcome == "draw" then
    p.draws = p.draws + 1
  end
  p.cuts = p.cuts + e.cuts
  p.best_survival = math.max(p.best_survival, e.survival)
  p.total_survival = p.total_survival + e.survival
  table.insert(p.history, {outcome = OUTCOMES[e.outcome], cuts = e.cuts, against = e.against,
    survival = e.survival, xp = x.total})
  while #p.history > T.progression.history_size do
    table.remove(p.history, 1)
  end
  local earned = award(p, {
    hat_trick = e.cuts >= T.progression.hat_trick_cuts,
    survivor = e.survival >= T.progression.survivor_seconds,
  })
  return {xp = x, old_xp = old_xp, new_xp = p.xp, badges = earned}
end

local function remember(p, id)
  table.insert(p.merged, id)
  while #p.merged > MERGED_KEEP do
    table.remove(p.merged, 1)
  end
end

-- A match the game sent, checked and capped at what one match can give; nil when it can't be
-- right (an unknown outcome, a win without more cuts than the other side...).
local function checked(raw)
  if type(raw) ~= "table" or OUTCOMES[raw.outcome] == nil then
    return nil
  end
  local top = max_cuts()
  local e = {
    outcome = raw.outcome,
    cuts = math.floor(clamp(raw.cuts, 0, top)),
    against = math.floor(clamp(raw.against, 0, top)),
    survival = clamp(raw.survival, 0, T.match.duration),
    spool = tostring(raw.spool or ""),
  }
  e.early_snaps = math.floor(clamp(raw.early_snaps, 0, e.against))
  if (e.outcome == "win" and e.cuts <= e.against) or (e.outcome == "loss" and e.cuts >= e.against)
      or (e.outcome == "draw" and e.cuts ~= e.against) then
    return nil
  end
  return e
end

-- Adds the progress a PC made before it had an account (once), each total capped by what its
-- number of matches could give. Returns the XP it brought.
local function add_carry(p, raw)
  local P = T.progression
  local n = math.floor(clamp(raw.matches, 0, 100000))
  local top = max_cuts()
  local most_xp = P.xp_win + top * P.xp_per_cut + round(T.match.duration * P.xp_per_survival_second)
  local wins = math.floor(clamp(raw.wins, 0, n))
  local losses = math.floor(clamp(raw.losses, 0, n - wins))
  local draws = math.floor(clamp(raw.draws, 0, n - wins - losses))
  local cuts = math.floor(clamp(raw.cuts, 0, n * top))
  local total_survival = clamp(raw.total_survival, 0, n * T.match.duration)
  local best = clamp(raw.best_survival, 0, math.min(T.match.duration, total_survival))
  local claimed_missions = {}
  if type(raw.missions) == "table" then
    for _, m in ipairs(T.safety.missions) do
      if has(raw.missions, m) and not has(p.missions, m) then
        table.insert(claimed_missions, m)
      end
    end
  end
  local xp = math.floor(clamp(raw.xp, 0, n * most_xp + #claimed_missions * T.safety.xp_reward))
  for _, m in ipairs(claimed_missions) do
    table.insert(p.missions, m)
  end
  p.xp = p.xp + xp
  p.matches = p.matches + n
  p.wins = p.wins + wins
  p.losses = p.losses + losses
  p.draws = p.draws + draws
  p.cuts = p.cuts + cuts
  p.total_survival = p.total_survival + total_survival
  p.best_survival = math.max(p.best_survival, best)
  local claimed = type(raw.badges) == "table" and raw.badges or {}
  award(p, {
    hat_trick = has(claimed, "hat_trick") and cuts >= P.hat_trick_cuts,
    survivor = has(claimed, "survivor") and best >= P.survivor_seconds,
  })
  return xp
end

-- A kite-safety mission done (kind "mission"): its XP the first time. Returns the status
-- ("added", "repeat" or "refused") and the XP it gave.
local function add_mission(p, raw)
  local id = tostring(raw.mission or "")
  local known = false
  for _, m in ipairs(T.safety.missions) do
    known = known or m == id
  end
  if not known then
    return "refused", 0
  end
  if has(p.missions, id) then
    return "repeat", 0
  end
  table.insert(p.missions, id)
  p.xp = p.xp + T.safety.xp_reward
  return "added", T.safety.xp_reward
end

-- Records an online match on a player's account, once per id (the match id). `e` as in
-- add_match. Returns the report and the progress, or nil and the progress when it was there.
function M.record(user_id, id, e)
  for _ = 1, WRITE_TRIES do
    local p, version = M.read(user_id)
    if has(p.merged, id) then
      return nil, p
    end
    local report = add_match(p, e)
    remember(p, id)
    if pcall(write, user_id, p, version) then
      return report, p
    end
  end
  error("couldn't save the progress of " .. user_id)
end

-- Returns {profile}.
local function profile_get(context, payload)
  local p = M.read(context.user_id)
  return nk.json_encode({profile = M.public(p)})
end
nk.register_rpc(profile_get, "profile_get")

-- Payload: {entries = [...], kite, spool}; an entry is a match {id, outcome ("win", "draw",
-- "loss", "none"), cuts, against, survival, early_snaps, spool}, a carry {id, kind = "carry",
-- xp, matches, wins, losses, draws, cuts, best_survival, total_survival, badges, missions} or a
-- safety mission {id, kind = "mission", mission}. Returns
-- {profile, results = [{id, status, xp}]}, status "added", "carried", "repeat" or "refused".
local function profile_merge(context, payload)
  local ok, args = pcall(nk.json_decode, payload ~= "" and payload or "{}")
  if not ok or type(args) ~= "table" then
    error({"that isn't a progress update", 3})
  end
  local entries = type(args.entries) == "table" and args.entries or {}
  for _ = 1, WRITE_TRIES do
    local p, version = M.read(context.user_id)
    local results = {}
    for _, raw in ipairs(entries) do
      local id = type(raw) == "table" and tostring(raw.id or "") or ""
      local r = {id = id, xp = 0}
      if id == "" then
        r.status = "refused"
      elseif has(p.merged, id) then
        r.status = "repeat"
      elseif raw.kind == "carry" then
        r.status = "carried"
        r.xp = add_carry(p, raw)
        remember(p, id)
      elseif raw.kind == "mission" then
        r.status, r.xp = add_mission(p, raw)
        remember(p, id)
      else
        local e = checked(raw)
        if e == nil then
          r.status = "refused"
        else
          r.status = "added"
          r.xp = add_match(p, e).xp.total
        end
        remember(p, id)
      end
      table.insert(results, r)
    end
    local kite = type(args.kite) == "string" and find(T.kites, args.kite) or nil
    if kite and p.xp >= kite.xp then
      p.kite = kite.id
    end
    local spool = type(args.spool) == "string" and find(T.spools, args.spool) or nil
    if spool and p.xp >= spool.xp then
      p.spool = spool.id
    end
    if pcall(write, context.user_id, p, version) then
      return nk.json_encode({profile = M.public(p), results = results})
    end
  end
  error({"the progress was busy, try again", 10})
end
nk.register_rpc(profile_merge, "profile_merge")

return M
