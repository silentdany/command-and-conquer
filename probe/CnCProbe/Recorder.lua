-- The dashcam: the last 30 seconds of the wheel are always in memory. When
-- something looks wrong, they are saved as a clip with the 5 seconds that
-- follow. tools/sim/replay.lua plays a clip again on the emulated game, with
-- the same mouse, the same screen and the same wheel.
--
-- Entries, `at` in seconds of the clip, x and y in UIParent units:
--   { at, e = "open", x, y, step, path, combat }   path: a direct key ("4")
--   { at, e = "cur", x, y }                        the mouse, 20 times a second
--   { at, e = "pick", x, y, step, path }
--   { at, e = "close", x, y, result, path, msg, fit }
--   { at, e = "note", what = "...", ... }          anything else
local _, P = ...

local KEEP_BEFORE, KEEP_AFTER = 30, 5
local MAX_ENTRIES = 400 -- in memory
local MAX_PER_REASON = 8

local log = {}
local recording, recordUntil -- the clip being completed
local wheelOpen, openedAt, lastX, lastY, lastMove = false, 0, nil, nil, 0

local function round(v, k) return math.floor(v * k + 0.5) / k end

local function cursor()
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  return round(x / scale, 10), round(y / scale, 10)
end

local function add(entry)
  entry.at = round(GetTime(), 1000)
  log[#log + 1] = entry
  while log[1] and (#log > MAX_ENTRIES or log[1].at < entry.at - KEEP_BEFORE) do table.remove(log, 1) end
  if recording then
    if entry.at > recordUntil then
      recording = nil
    else
      table.insert(recording.log, entry)
    end
  end
end

function P.Note(what, data)
  local entry = { e = "note", what = what, combat = InCombatLockdown() and true or nil }
  for key, value in pairs(data or {}) do entry[key] = value end
  add(entry)
end

-- Saves what just happened. Stored at once: the 5 next seconds add to it.
function P.Keep(why, detail)
  local db, W = P.db, P.cnc and P.cnc.Wheel
  if not db then return end
  P.Note("kept", { why = why })
  if recording and GetTime() <= recordUntil then -- already in a clip
    recording.also = (recording.also and recording.also .. ", " or "") .. why
    return
  end
  local count = P.clipsOf[why] or 0
  if count >= MAX_PER_REASON or #db.clips >= P.MAX_CLIPS then
    db.clipsMissed = (db.clipsMissed or 0) + 1
    return
  end
  P.clipsOf[why] = count + 1
  local clip = {
    why = why, detail = detail, v = db.asked, t = P.Now(),
    map = W and W.map, bg = P.cnc and P.cnc.CurrentBattleground and P.cnc.CurrentBattleground() or nil,
    screen = { round(UIParent:GetWidth(), 100), round(UIParent:GetHeight(), 100) },
    scale = CnCDB and CnCDB.scale or 1, log = {},
  }
  for i, entry in ipairs(log) do clip.log[i] = entry end
  db.clips[#db.clips + 1] = clip
  recording, recordUntil = clip, GetTime() + KEEP_AFTER
end

---------------------------------------------------------------------------
-- The wheel
---------------------------------------------------------------------------

local lastCall -- { at, msg, map }

-- How often each sector is used, and how: { calls, cancelled, seconds }.
local function countUse(map, result, path, seconds)
  local usage = P.db.usage
  usage[map] = usage[map] or { results = {}, paths = {}, seconds = 0 }
  local u = usage[map]
  u.results[result] = (u.results[result] or 0) + 1
  if result:find("^sent") then
    u.paths[path] = (u.paths[path] or 0) + 1
    u.seconds = round(u.seconds + seconds, 10)
  end
end

local function onClosed(send, map)
  local result = tostring(send:GetAttribute("result"))
  local path = send:GetAttribute("path") or ""
  local msg = send:GetAttribute("msg") or ""
  local fit = send:GetAttribute("fit") or ""
  local x, y = cursor()
  add({ e = "close", x = x, y = y, result = result, path = path, msg = msg, fit = fit ~= "" and fit or nil })
  local seconds = GetTime() - openedAt
  countUse(map, result, path, seconds)
  if result:find("^sent") then
    -- Another call right after: the first one was not the right one.
    if lastCall and lastCall.map == map and lastCall.msg ~= msg and GetTime() - lastCall.at < 4 then
      P.Keep("corrected", lastCall.msg .. " > " .. msg)
    elseif fit ~= "" then
      P.Keep("shifted", fit)
    end
    lastCall = { at = GetTime(), msg = msg, map = map }
    P.CallSent(send, msg)
  elseif path ~= "" then
    P.Keep(result == "cancel" and "cancelled" or "nothing-sent", path)
  end
end

local function onState(send)
  local state = send:GetAttribute("state")
  local W = P.cnc.Wheel
  if state == "closed" then
    if not wheelOpen then return end
    wheelOpen = false
    P.mouse:Hide()
    onClosed(send, W.map or "?")
    return
  end
  local x, y = cursor()
  lastX, lastY = x, y
  local entry = { e = "pick", x = x, y = y, step = send:GetAttribute("step"), path = send:GetAttribute("path") }
  if state == "open" then
    wheelOpen, openedAt, lastMove = true, GetTime(), GetTime()
    entry.e, entry.map, entry.combat = "open", W.map, InCombatLockdown() and true or nil
    P.mouse:Show()
  end
  add(entry)
end

-- Reads the mouse only while the wheel is open.
P.mouse = CreateFrame("Frame")
P.mouse:Hide()
P.mouse:SetScript("OnUpdate", function()
  if GetTime() - lastMove < 0.05 then return end
  lastMove = GetTime()
  local x, y = cursor()
  if x == lastX and y == lastY then return end
  lastX, lastY = x, y
  add({ e = "cur", x = x, y = y })
end)

-- The wheel is built at login, or after the first fight.
local attached
P.EverySecond(function()
  if attached or not (P.cnc and P.cnc.Wheel and P.cnc.Wheel.built) then return end
  attached = true
  P.cnc.Wheel.send:HookScript("OnAttributeChanged", function(send, name)
    if name ~= "state" then return end
    local ok, err = pcall(onState, send)
    if not ok then P.Error("recorder", err) end
  end)
end)

---------------------------------------------------------------------------
-- What else goes wrong
---------------------------------------------------------------------------

-- `whose` is the add-on the game blames. Macros have none: ours if a call
-- has just left.
local function onBlocked(event, whose, what)
  P.Note(event, { action = P.Describe(what), whose = P.Describe(whose) })
  local ours
  if event:find("^MACRO") then ours = lastCall and GetTime() - lastCall.at < 1
  else ours = P.CanUse(whose) and (whose == "CommandAndConquer" or whose == "CnCProbe") end
  if ours then
    P.Error(event, event .. ": " .. tostring(P.Describe(what)))
    P.Keep("blocked", event)
  end
end
P.On("ADDON_ACTION_BLOCKED", function(whose, what) onBlocked("ADDON_ACTION_BLOCKED", whose, what) end)
P.On("ADDON_ACTION_FORBIDDEN", function(whose, what) onBlocked("ADDON_ACTION_FORBIDDEN", whose, what) end)
P.On("MACRO_ACTION_BLOCKED", function(what) onBlocked("MACRO_ACTION_BLOCKED", nil, what) end)
P.On("MACRO_ACTION_FORBIDDEN", function(what) onBlocked("MACRO_ACTION_FORBIDDEN", nil, what) end)

-- Lua errors: the game's own error window keeps them all, even when it is
-- set not to show. Reading it is enough, nothing of the game is replaced.
local OURS = { "CommandAndConquer", "CnCProbe" }
local errorsRead = 0
P.EverySecond(function()
  local list = ScriptErrorsFrame and ScriptErrorsFrame.errorData
  if type(list) ~= "table" then return end
  while list[errorsRead + 1] do
    errorsRead = errorsRead + 1
    local item = list[errorsRead]
    local text = ""
    for _, part in ipairs({ "message", "stack" }) do
      if P.CanUse(item[part]) and type(item[part]) == "string" then text = text .. item[part] end
    end
    for _, name in ipairs(OURS) do
      if text:find(name, 1, true) then
        P.Error("lua", item.message, item.stack)
        -- One clip per different error and version (db.errors has the count).
        local message, known = P.Describe(item.message), false
        for _, clip in ipairs(P.db and P.db.clips or {}) do
          known = known or clip.why == "lua-error" and clip.v == P.db.asked and clip.detail == message
        end
        if not known then P.Keep("lua-error", message) end
        break
      end
    end
  end
end)

P.On("PLAYER_REGEN_DISABLED", function() P.Note("combat") end)
P.On("PLAYER_REGEN_ENABLED", function() P.Note("combat over") end)
