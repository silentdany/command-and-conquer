-- The questions only the live game can answer. Each has an id, used by
-- tools/probe_report.lua. All are answered by watching: the player does
-- nothing special.
local _, P = ...

local function inBG()
  local ok, inside, kind = pcall(IsInInstance)
  return ok and P.CanUse(inside) and inside and P.CanUse(kind) and kind == "pvp"
end

local function mapID() return C_Map and P.First(C_Map.GetBestMapForUnit, "player") end

---------------------------------------------------------------------------
-- B01: is each battleground recognised, and how?
---------------------------------------------------------------------------

local function lookAtZone()
  if not inBG() or not P.cnc then return end
  local key, how, seen = P.cnc.CurrentBattleground()
  local known = key ~= nil and key ~= "OTHER" and how ~= "unknown, Warsong Gulch by default"
  local map = P.cnc.Wheel.map
  P.LogNew("B01", key, known, { bg = key, how = how, seen = seen, wheel = map, uiMap = mapID() or "<nil>",
    group = P.Read(IsInGroup, LE_PARTY_CATEGORY_INSTANCE or 2) })
  -- A battleground with a wheel must show that wheel, once out of combat.
  local wrong = P.cnc.MAPS[key] and map ~= key and not InCombatLockdown()
  if not known or wrong then P.Keep("battleground", tostring(key) .. ", wheel " .. tostring(map) .. ", " .. tostring(seen)) end
end
local function onZone()
  P.Note("zone", { bg = inBG() or false })
  P.After(5, lookAtZone)
end
P.On("PLAYER_ENTERING_WORLD", onZone)
P.On("ZONE_CHANGED_NEW_AREA", onZone)

---------------------------------------------------------------------------
-- B02, B03: does each call reach the chat, and its ping the game?
---------------------------------------------------------------------------

local waiting = {} -- calls sent less than 4 s ago

function P.CallSent(send, msg)
  local call = { at = GetTime(), msg = msg, bg = send:GetAttribute("prefix") == "/bg", wheel = P.cnc.Wheel.map }
  waiting[#waiting + 1] = call
  -- The macro is written just after the wheel closes.
  P.After(0, function()
    local text = send:GetAttribute("macrotext") or ""
    call.ping = text:match("\n/ping[^\n]*")
    -- Who the macro picks: "arena1", "arena2", "target" or nobody.
    if call.ping and SecureCmdOptionParse then
      local ok, action, unit = pcall(SecureCmdOptionParse, (call.ping:gsub("^\n/ping%s*", "")))
      call.pinged = not ok and "error" or not P.CanUse(action) and "<secret>" or action and P.Describe(unit) or "nobody"
    end
    call.arena1, call.arena2 = P.First(UnitExists, "arena1"), P.First(UnitExists, "arena2")
  end)
  P.After(4, function()
    table.remove(waiting, 1) -- same delay for all: the oldest
    local seen = call.seen or "nothing"
    P.Log("B02", seen ~= "nothing", { bg = call.bg, wheel = call.wheel, seen = seen, delay = call.delay })
    if seen == "nothing" then P.Keep("call-lost", msg) end
    if call.ping then
      P.Log("B03", not call.pingError, { bg = call.bg, ping = call.ping:sub(2), error = call.pingError,
        chat = call.pingChat, unit = call.pinged, arena1 = call.arena1, arena2 = call.arena2 })
    end
  end)
end

-- Other players talk too: a line we can read counts only when it is ours. A
-- hidden line may be somebody else's, the report says so. It counts for the
-- oldest call without an answer: two calls in 4 s get one line each.
local function onChat(toBG)
  return function(text)
    local readable = P.CanUse(text)
    for _, call in ipairs(waiting) do
      if call.bg == toBG and call.seen ~= "ours" and (readable and text == call.msg or not readable and not call.seen) then
        call.delay = math.floor((GetTime() - call.at) * 100 + 0.5) / 100
        call.seen = readable and "ours" or "hidden"
        return
      end
    end
  end
end
local function lastCall()
  local call = waiting[#waiting]
  return call and GetTime() - call.at < 2 and call or nil
end
P.On("CHAT_MSG_INSTANCE_CHAT", onChat(true))
P.On("CHAT_MSG_INSTANCE_CHAT_LEADER", onChat(true))
P.On("CHAT_MSG_WHISPER_INFORM", onChat(false))
P.On("PING_SYSTEM_ERROR", function(err)
  P.Note("PING_SYSTEM_ERROR", { error = P.Describe(err) })
  local call = lastCall()
  if call then call.pingError = P.Describe(err) end
end)
P.On("CHAT_MSG_PING", function(text)
  local call = lastCall()
  if call then call.pingChat = P.CanUse(text) and "readable" or "hidden" end
end)

---------------------------------------------------------------------------
-- B04: are the flag carriers units (arena1, arena2...), and what can we read?
---------------------------------------------------------------------------

local function lookAtCarriers(why)
  if not inBG() then return end
  for i = 1, 4 do
    local unit = "arena" .. i
    if P.First(UnitExists, unit) == true then
      P.LogNew("B04", unit, true, {
        unit = unit, wheel = P.cnc and P.cnc.Wheel.map, friend = P.Read(UnitIsFriend, "player", unit), me = P.Read(UnitIsUnit, unit, "player"),
        name = P.Seen(UnitName, unit), class = P.Seen(UnitClass, unit), health = P.Seen(UnitHealth, unit), why = why,
      })
    end
  end
end
P.On("ARENA_OPPONENT_UPDATE", function(unit, reason)
  P.Note("ARENA_OPPONENT_UPDATE", { unit = P.Describe(unit), reason = P.Describe(reason) })
  lookAtCarriers("event")
end)

---------------------------------------------------------------------------
-- B05: who holds each base? B06: where is the flag? B07: where are we?
---------------------------------------------------------------------------

local function position(value)
  if not P.CanUse(value) then return "<secret>" end
  if type(value) ~= "table" then return "<nil>" end
  local x, y = value.x, value.y
  if not P.CanUse(x) or not P.CanUse(y) then return "<secret>" end
  return ("%.3f %.3f"):format(x or 0, y or 0)
end

local function lookAtBases()
  local map = inBG() and mapID()
  if not map or not C_AreaPoiInfo then return end
  local ids = P.First(C_AreaPoiInfo.GetAreaPOIForMap, map)
  if type(ids) ~= "table" then
    P.LogNew("B05", map, false, { map = map, ids = P.Seen(C_AreaPoiInfo.GetAreaPOIForMap, map) })
    return
  end
  for _, id in ipairs(ids) do
    local info = P.CanUse(id) and P.First(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
    if type(info) == "table" then
      local texture = P.Describe(info.textureIndex)
      P.LogNew("B05", map .. "/" .. id, type(texture) == "number", { map = map, poi = id, name = P.Describe(info.name),
        texture = texture, atlas = P.Describe(info.atlasName), at = position(info.position) })
    end
  end
end

local function lookAtFlags()
  local map = inBG() and mapID()
  if not map then return end
  for i = 1, 2 do
    local read = P.Seen(C_PvP and C_PvP.GetBattlefieldFlagPosition, i, map)
    P.LogNew("B06", map .. "/" .. i, read == "readable", { map = map, flag = i, position = read })
  end
  local ok, here = pcall(C_Map.GetPlayerMapPosition, map, "player")
  local read = not ok and "error" or position(here)
  P.LogNew("B07", map, read:match("^%d") ~= nil, { map = map, position = read:match("^%d") and "readable" or read })
end

---------------------------------------------------------------------------
-- B08: what does the game hide from add-ons, and when?
---------------------------------------------------------------------------

local RESTRICTIONS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch", "Map", "Chat" }
local function lookAtRestrictions()
  local active = {}
  for i, name in ipairs(RESTRICTIONS) do
    if C_RestrictedActions and P.First(C_RestrictedActions.IsAddOnRestrictionActive, i - 1) then active[#active + 1] = name end
  end
  P.LogNew("B08", inBG() and "bg" or "outside", true, { bg = inBG() or false, active = table.concat(active, " "),
    chat = P.Read(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) })
end

local turn = 0
P.EverySecond(function()
  turn = turn + 1
  if turn % 5 ~= 0 then return end
  lookAtRestrictions()
  if not inBG() then return end
  lookAtCarriers("look")
  lookAtBases()
  lookAtFlags()
end)
P.On("AREA_POIS_UPDATED", lookAtBases)

---------------------------------------------------------------------------
-- Once per version, in a quiet moment
---------------------------------------------------------------------------

-- B09: does the game know every icon of the wheel?
P.Once("B09", function()
  local texture = P.frame:CreateTexture()
  local missing, count = {}, 0
  for name, id in pairs(P.cnc.ICONS) do
    count = count + 1
    texture:SetTexture(nil)
    local ok, loaded = pcall(texture.SetTexture, texture, id)
    if not ok or loaded == false then missing[#missing + 1] = name end
  end
  table.sort(missing)
  texture:SetTexture(nil)
  P.Log("B09", #missing == 0, { count = count, missing = missing })
end)

-- B10: timers in secure code (the experimental features need them), and what
-- that code can call. The add-on tests it at login (Core.lua).
P.Once("B10", function()
  if P.cnc.timersOK == nil then return "later" end -- still testing
  local env = P.cnc.secureEnv or {}
  P.Log("B10", P.cnc.timersOK == true, { timers = tostring(P.cnc.timersOK), UnitIsUnit = env.UnitIsUnit and true or false,
    UnitExists = env.UnitExists and true or false })
end)

-- B11: is everything the probe listens to in this client? And the camera
-- functions of the wheel, which Blizzard's files do not mention?
P.Once("B11", function()
  P.Log("B11", #P.missingEvents == 0 and MouselookStop ~= nil, { missing = P.missingEvents, camera = MouselookStop ~= nil })
end)

-- The screen and the settings, to play clips again.
P.Once("B12", function()
  local keys = {}
  for _, name in ipairs({ "CNC_WHEEL", "CNC_1", "CNC_2", "CNC_3", "CNC_4", "CNC_5" }) do
    keys[name] = P.First(GetBindingKey, name) and true or false
  end
  P.Log("B12", keys.CNC_WHEEL, { screen = { UIParent:GetWidth(), UIParent:GetHeight() }, uiScale = UIParent:GetEffectiveScale(),
    scale = CnCDB.scale or 1, pings = CnCDB.ping ~= false, experimental = CnCDB.exp and CnCDB.exp.on or false, keys = keys })
end)
