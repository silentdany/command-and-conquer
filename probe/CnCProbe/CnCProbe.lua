-- CnCProbe: records what the wheel does and answers the questions only the
-- live game can answer (Tests.lua), while the player simply plays. Nothing
-- to click, nothing to type, nothing on screen, nothing in the chat, nothing
-- sent. Everything goes to CnCProbeDB, written by the game at logout.
-- tools/probe_report.lua reads the file.
--
-- No player name and no chat text is ever stored: only whether the game lets
-- add-ons read them.
local ADDON_NAME, P = ...

local MAX_ROWS = 3000
local MAX_ROWS_PER_TEST = 300 -- over all sessions of one version
local MAX_ERRORS = 30

P.VERSION = "1.0.1"
P.MAX_CLIPS = 40
P.clipsOf = {} -- reason -> clips of this version (Recorder.lua)
P.frame = CreateFrame("Frame")

local rowsOf = {} -- id -> rows in the file

---------------------------------------------------------------------------
-- Values the game may hide ("secret")
---------------------------------------------------------------------------

function P.CanUse(value)
  if canaccessvalue then return canaccessvalue(value) and true or false end
  return true
end

-- What is stored: "<secret>" when the value must not be touched, "<nil>" when
-- there is none (a nil would vanish from the saved table).
function P.Describe(value, depth)
  if not P.CanUse(value) then return "<secret>" end
  local kind = type(value)
  if kind == "nil" then return "<nil>" end
  if kind == "string" then return #value > 400 and value:sub(1, 400) or value end
  if kind == "number" or kind == "boolean" then return value end
  if kind == "table" and (depth or 0) < 2 then
    local out, count = {}, 0
    for key, item in pairs(value) do
      count = count + 1
      if count > 40 then break end
      if P.CanUse(key) and (type(key) == "string" or type(key) == "number") then
        out[key] = P.Describe(item, (depth or 0) + 1)
      end
    end
    return out
  end
  return "<" .. kind .. ">"
end

local function describeAll(ok, ...)
  if not ok then
    local err = ...
    return { err = P.CanUse(err) and tostring(err) or "<secret>" }
  end
  local out = {}
  for i = 1, select("#", ...) do out[i] = P.Describe((select(i, ...))) end
  return out
end

-- Everything a client function returns: { v1, v2... }, { err = "..." } or
-- { missing = true }. Never for functions that return player names: P.Seen.
function P.Read(fn, ...)
  if type(fn) ~= "function" then return { missing = true } end
  return describeAll(pcall(fn, ...))
end

-- First result when it can be used, or nil.
function P.First(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, value = pcall(fn, ...)
  if ok and P.CanUse(value) then return value end
  return nil
end

-- Can the first result be read? Says so without keeping it.
function P.Seen(fn, ...)
  if type(fn) ~= "function" then return "missing" end
  local ok, value = pcall(fn, ...)
  if not ok then return "error" end
  if not P.CanUse(value) then return "secret" end
  return value == nil and "nothing" or "readable"
end

---------------------------------------------------------------------------
-- Results
---------------------------------------------------------------------------

-- Seconds since 1970, or 0 outside the game.
function P.Now() return P.First(GetServerTime) or 0 end

function P.Log(test, ok, data, err)
  local db = P.db
  if not db then return end
  rowsOf[test] = (rowsOf[test] or 0) + 1
  if #db.results >= MAX_ROWS or rowsOf[test] > MAX_ROWS_PER_TEST then
    db.dropped = (db.dropped or 0) + 1
    return
  end
  db.results[#db.results + 1] = {
    t = P.Now(), test = test, ok = ok and true or false, data = data, err = err, v = db.asked,
  }
end

local function signature(value)
  if type(value) ~= "table" then return tostring(value) end
  local parts = {}
  for key, item in pairs(value) do parts[#parts + 1] = tostring(key) .. "=" .. signature(item) end
  table.sort(parts)
  return "{" .. table.concat(parts, ",") .. "}"
end

-- For what is looked at again and again: written only when the answer for
-- this key is a new one (per client build and probe version).
function P.LogNew(test, key, ok, data)
  local db = P.db
  if not db then return end
  local seen = db.seen
  local name = test .. ":" .. tostring(key)
  seen[name] = seen[name] or {}
  local mark = signature(data)
  if seen[name][mark] then return end
  seen[name][mark] = true
  P.Log(test, ok, data)
end

-- One line per different error, with how many times it came.
function P.Error(where, message, stack)
  local db = P.db
  if not db then return end
  message = P.CanUse(message) and tostring(message):sub(1, 400) or "<secret>"
  local known = db.errors[message]
  if not known then
    local n = 0
    for _ in pairs(db.errors) do n = n + 1 end
    if n >= MAX_ERRORS then return end
    known = { count = 0, where = where }
    db.errors[message] = known
  end
  known.count, known.t = known.count + 1, P.Now()
  known.stack = P.CanUse(stack) and type(stack) == "string" and stack:sub(1, 1200) or known.stack
end

---------------------------------------------------------------------------
-- Events and timers
---------------------------------------------------------------------------

local handlers = {}
P.missingEvents = {}

local function guarded(where, fn, ...)
  local ok, result = pcall(fn, ...)
  if not ok then P.Error(where, result) end
  return ok and result
end

function P.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    if not pcall(P.frame.RegisterEvent, P.frame, event) then P.missingEvents[#P.missingEvents + 1] = event end
  end
  table.insert(handlers[event], fn)
end

P.frame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event]) do guarded(event, fn, ...) end
end)

function P.After(seconds, fn) C_Timer.After(seconds, function() guarded("timer", fn) end) end

local ticks = {}
function P.EverySecond(fn) ticks[#ticks + 1] = fn end

-- Runs once per client build and probe version, 10 s after login at the
-- earliest, out of combat and out of instances. `fn` returns "later" when
-- it cannot answer yet.
local jobs = {}
function P.Once(id, fn) jobs[#jobs + 1] = { id = id, fn = fn } end

local age = 0
local function tick()
  age = age + 1
  for _, fn in ipairs(ticks) do guarded("tick", fn) end
  if age % 10 ~= 0 or InCombatLockdown() or P.First(IsInInstance) ~= false then return end
  for _, job in ipairs(jobs) do
    if not P.db.done[job.id] then
      -- Marked first: a job that breaks the client must not run at each login.
      P.db.done[job.id] = true
      if guarded(job.id, job.fn) ~= "later" then return end
      P.db.done[job.id] = nil
    end
  end
end

P.On("ADDON_LOADED", function(name)
  if name ~= ADDON_NAME then return end
  local db = type(CnCProbeDB) == "table" and CnCProbeDB or {}
  -- Files of the old manual probe (before 1.0.0) have nothing in common.
  if not db.results then db = {} end
  CnCProbeDB, P.db = db, db
  for _, key in ipairs({ "results", "clips", "errors", "usage", "seen", "done" }) do db[key] = db[key] or {} end
  db.sessions = (db.sessions or 0) + 1
  local version, build, _, toc = GetBuildInfo()
  db.client = { version = version, build = build, toc = toc, locale = P.First(GetLocale) }
  -- The add-on's own table (Core.lua).
  P.cnc = CommandAndConquer
  db.addon = P.cnc and P.cnc.VERSION
  -- A new client, or a new version of either add-on, asks everything again,
  -- and makes room for the answers: the oldest go first.
  local asked = ("%s/%s/%s"):format(tostring(build), P.VERSION, tostring(db.addon))
  if db.asked ~= asked then
    db.asked, db.seen, db.done = asked, {}, {}
    while #db.results > MAX_ROWS / 2 do table.remove(db.results, 1) end
    while #db.clips > P.MAX_CLIPS / 2 do table.remove(db.clips, 1) end
  end
  for _, row in ipairs(db.results) do
    if row.v == asked then rowsOf[row.test] = (rowsOf[row.test] or 0) + 1 end
  end
  for _, clip in ipairs(db.clips) do
    if clip.v == asked then P.clipsOf[clip.why] = (P.clipsOf[clip.why] or 0) + 1 end
  end
  C_Timer.NewTicker(1, tick)
end)
