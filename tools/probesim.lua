-- Offline test of the silent recorder (probe/CnCProbe) and of what reads its
-- file: the real add-on and the real probe on the emulated game, a few
-- "battlegrounds", then the report and the clips played again. Also plays
-- the clips kept in tools/clips (bugs seen in the real game).
--
-- From the repo root:   lua5.1 tools/probesim.lua
local function read(path)
  local f = assert(io.open(path, "rb"), "can't open " .. path)
  local s = f:read("*a")
  f:close()
  return s
end
package.path = "./?.lua;" .. package.path
local Replay = dofile("tools/sim/replay.lua")
local Emu = dofile("tools/sim/wowemu.lua")
local KEYS = { ["1"] = "CTRL-1", ["2"] = "CTRL-2", ["3"] = "CTRL-3", ["4"] = "CTRL-4", ["5"] = "CTRL-5" }
Emu.bindings = { CNC_WHEEL = { "TAB" } }
for a, key in pairs(KEYS) do Emu.bindings["CNC_" .. a] = { key } end

local passed = 0
local function check(cond, what)
  if not cond then error("FAILED: " .. tostring(what), 2) end
  passed = passed + 1
end

---------------------------------------------------------------------------
-- The part of the game only the probe uses
---------------------------------------------------------------------------

local timers = {}
C_Timer = {
  After = function(delay, fn) timers[#timers + 1] = { at = Emu.now + delay, fn = fn } end,
  NewTicker = function(delay, fn)
    local function again() fn(); C_Timer.After(delay, again) end
    C_Timer.After(delay, again)
  end,
}
local tick = Emu.tick
function Emu.tick(dt)
  tick(dt)
  local due, later = {}, {}
  for _, t in ipairs(timers) do table.insert(t.at <= Emu.now and due or later, t) end
  timers = later
  for _, t in ipairs(due) do t.fn() end
end

-- A value the add-on may hold but not touch: any use is an error.
local SECRET = setmetatable({}, { __index = function() error("secret value used") end, __eq = function() error("secret value used") end,
  __concat = function() error("secret value used") end, __tostring = function() error("secret value used") end })
function canaccessvalue(v) return not rawequal(v, SECRET) end
function GetServerTime() return 1766500000 + math.floor(Emu.now) end
function GetLocale() return "frFR" end
function IsInGroup() return true end
ScriptErrorsFrame = { errorData = {} }
C_ChatInfo = { InChatMessagingLockdown = function() return Emu.inBG, 1 end }
C_RestrictedActions = { IsAddOnRestrictionActive = function(kind) return Emu.inBG and (kind == 3 or kind == 5) end }
C_Map = { GetBestMapForUnit = function() return 1461 end, GetPlayerMapPosition = function() return Emu.inBG and SECRET or { x = 0.5, y = 0.5 } end }
C_PvP = { GetBattlefieldFlagPosition = function(i) if i == 1 then return 0.4, 0.6, 137218 end end }
local farm = 31
C_AreaPoiInfo = {
  GetAreaPOIForMap = function() return { 1, 2 } end,
  GetAreaPOIInfo = function(_, id)
    if id == 1 then return { name = "Farm", textureIndex = farm, position = { x = 0.56, y = 0.6 } } end
    return { name = SECRET, textureIndex = SECRET, position = SECRET }
  end,
}
local friend = UnitIsFriend
function UnitClass() return SECRET end
function UnitHealth(unit) if unit == "arena9" then return nil end return 100 end
UnitIsFriend = friend or function() return false end

-- What the chat gives back. "ours", "hidden" or nil (lost).
local chat = "ours"
local delivered = 0
local function deliver()
  for i = delivered + 1, #Emu.output do
    local e = Emu.output[i]
    if e[1] == "chat" and chat then
      Emu.fire(e[2] == "WHISPER" and "CHAT_MSG_WHISPER_INFORM" or "CHAT_MSG_INSTANCE_CHAT", chat == "ours" and e[3] or SECRET, SECRET)
    end
  end
  delivered = #Emu.output
end

---------------------------------------------------------------------------
-- A session
---------------------------------------------------------------------------

-- A file of the old manual probe is there: it is replaced.
CnCProbeDB = { runs = { { verdict = "old" } }, carriers = {} }
Emu.inBG = false
local ns = Emu.loadAddon("CommandAndConquer", "CommandAndConquer", read)
local W, send = ns.Wheel, ns.Wheel.send
Emu.loadAddon("CnCProbe", "probe/CnCProbe", read)
Emu.addonName = "CommandAndConquer"
local db = CnCProbeDB
check(db.runs == nil and db.results and db.sessions == 1, "new file")
Emu.wait(62)

local function wait(s) Emu.wait(s) end
local function moveTo(node)
  local x, y = Emu.centerOf(node)
  local fromX, fromY = Emu.cursorX, Emu.cursorY
  for i = 1, 6 do Emu.mouse(fromX + (x - fromX) * i / 6, fromY + (y - fromY) * i / 6); wait(1 / 60) end
end
-- { ring, index } steps, then release. `at`: where the mouse starts.
local function call(steps, options)
  options = options or {}
  local key = options.key or "TAB"
  Emu.mouse(options.x or Emu.W / 2, options.y or Emu.H / 2)
  Emu.key(key, true)
  wait(0.05)
  for _, step in ipairs(steps) do moveTo(step[2] == 0 and W.rings[step[1]].center or W.rings[step[1]].nodes[step[2]]) end
  if options.cancel then Emu.mouse(5, 5); wait(0.1) end
  Emu.key(key, false)
  deliver()
  wait(options.pause or 6)
end
local function rows(test)
  local out = {}
  for _, row in ipairs(db.results) do if row.test == test then out[#out + 1] = row end end
  return out
end
local function clips(why)
  local out = {}
  for _, clip in ipairs(db.clips) do if clip.why == why then out[#out + 1] = clip end end
  return out
end

print("== 1. Alone, in a quiet moment")
for _, id in ipairs({ "B09", "B10", "B11", "B12" }) do
  check(#rows(id) == 1 and rows(id)[1].ok, id .. " answered once")
end
call({ { 1, 4 }, { 2, 2 } })
check(rows("B02")[1].ok and rows("B02")[1].data.bg == false, "practice whisper seen")

print("== 2. Battlegrounds")
Emu.setBG(true, 489, "Warsong Gulch")
wait(6)
check(rows("B01")[1].ok and rows("B01")[1].data.wheel == "WSG", "Warsong Gulch recognised")
Emu.units.arena1 = { name = "Zugzug", friendly = false }
Emu.fire("ARENA_OPPONENT_UPDATE", "arena1", "seen")
check(#rows("B04") == 1, "carrier seen")
check(rows("B04")[1].data.name == "readable", "only whether the name is readable")
call({ { 1, 1 }, { 2, 2 } })
check(rows("B03")[1] and rows("B03")[1].ok and rows("B03")[1].data.ping:find("^/ping"), "ping noted")
check(rows("B03")[1].data.unit == "arena1", "the ping goes to the carrier: " .. tostring(rows("B03")[1].data.unit))
chat = "hidden"
call({ { 1, 4 }, { 2, 2 } })
check(rows("B02")[3].data.seen == "hidden", "hidden chat")
-- Two calls in 4 s, two hidden lines: one each (Warsong Gulch, 23/12/2026,
-- the first call took both and the second was said lost).
call({ { 1, 1 }, { 2, 6 } }, { pause = 2 })
call({ { 1, 1 }, { 2, 6 } })
check(#rows("B02") == 5 and rows("B02")[4].data.seen == "hidden" and rows("B02")[5].data.seen == "hidden", "two hidden calls in 4 s")
check(#clips("call-lost") == 0, "no call lost")
Emu.setBG(true, 529, "Arathi Basin")
wait(6)
check(#rows("B01") == 2 and rows("B01")[2].data.wheel == "AB", "Arathi Basin recognised")
local before = #rows("B05")
farm = 32
Emu.fire("AREA_POIS_UPDATED")
Emu.fire("AREA_POIS_UPDATED")
check(#rows("B05") == before + 1, "a base that changes hands is one row")
check(rows("B07")[1].data.position == "<secret>", "hidden position")
check(#db.clips == 0, "nothing wrong so far, no clip")

print("== 3. The dashcam")
chat = "ours"
call({ { 1, 3 }, { 7, 2 } }, { pause = 1 })
call({ { 1, 3 }, { 7, 3 } })
check(#clips("corrected") == 1, "two calls in a row")
call({ { 1, 3 }, { 7, 2 } }, { cancel = true })
check(#clips("cancelled") == 1, "cancelled after a pick")
call({ { 1, 1 } })
check(#clips("nothing-sent") == 1, "released too early")
call({ { 7, 1 } }, { key = KEYS["5"], x = 20 })
check(#clips("shifted") == 1, "opened near the edge")
chat = nil
call({ { 1, 3 }, { 7, 4 } })
check(#clips("call-lost") == 1, "never seen in the chat")
chat = "ours"
Emu.fire("ADDON_ACTION_BLOCKED", "CommandAndConquer", "Bar()")
check(#clips("blocked") == 0 and clips("call-lost")[1].also == "blocked", "two problems at once: one clip")
wait(6)
Emu.fire("ADDON_ACTION_BLOCKED", "SomebodyElse", "Foo()")
check(#clips("blocked") == 0, "not ours")
Emu.fire("ADDON_ACTION_BLOCKED", "CommandAndConquer", "CnCWheelButton:Hide()")
check(#clips("blocked") == 1, "blocked action")
wait(6)
table.insert(ScriptErrorsFrame.errorData, { message = "Interface/AddOns/Other/x.lua:1: no", stack = "Other", count = 1 })
table.insert(ScriptErrorsFrame.errorData, { message = SECRET, stack = SECRET, count = 1 })
table.insert(ScriptErrorsFrame.errorData, { message = "Interface/AddOns/CommandAndConquer/Core.lua:1: oops", stack = "[string]", count = 1 })
wait(8)
check(#clips("lua-error") == 1, "error of ours only")
table.insert(ScriptErrorsFrame.errorData, { message = "Interface/AddOns/CommandAndConquer/Core.lua:1: oops", stack = "[string]", count = 1 })
wait(8)
check(#clips("lua-error") == 1, "the same error again: counted, no other clip")
Emu.setBG(true, 9999, "New Battleground")
wait(12)
check(#clips("battleground") == 1 and not rows("B01")[3].ok, "unknown battleground")
Emu.setBG(true, 529, "Arathi Basin")
Emu.setCombat(true)
call({ { 1, 2 }, { 7, 1 } })
Emu.setCombat(false)
local usage = db.usage.AB
check(usage.results.sent >= 5 and usage.results.cancel == 1 and usage.paths["3-2"], "use of the wheel counted")

print("== 4. Silent, and no name in the file")
for _, e in ipairs(Emu.output) do check(e[1] ~= "print" or not e[2]:find("Probe"), "printed: " .. tostring(e[2])) end
local Report = dofile("tools/probe_report.lua")
local file = "CnCProbeDB = " .. Report.Serialize(db) .. "\n"
check(not file:find("Zugzug") and not file:find("Elemente"), "player name in the file")
for _, name in ipairs({ "timer", "tick", "recorder", "B09", "B10", "B11", "B12" }) do
  for message, e in pairs(db.errors) do check(e.where ~= name, name .. ": " .. message) end
end

print("== 5. Caps")
local n = #db.clips
for _ = 1, 20 do call({ { 1, 1 } }, { pause = 5.5 }) end
check(#clips("nothing-sent") == 8 and db.clipsMissed > 0 and #db.clips == n + 7, "8 clips for one reason")
for _, clip in ipairs(db.clips) do check(#clip.log <= 600, "size of a clip: " .. #clip.log) end

print("== 6. The report")
local bundle = "--@@ account1/SavedVariables/CommandAndConquer.lua\nCnCDB = " .. Report.Serialize(CnCDB) ..
  "\n--@@ account1/SavedVariables/CnCProbe.lua\n" .. file
local got = Report.Parse(bundle)
check(#got.CnCProbeDB == 1 and #got.CnCDB == 1, "both files read")
local text = Report.Markdown(got)
for _, want in ipairs({ "| B01 |", "Unknown", "Core.lua:1: oops", "Arathi", "blocked" }) do check(text:find(want, 1, true), "report says " .. want) end
check(text:find("the carrier, ", 1, true) or text:find("the carrier: ", 1, true), "report says who is pinged")
check(not text:find("%d%d:%d%d:%d%d"), "no time of play in what is committed")
local old = Report.Markdown(Report.Parse('CnCProbeDB = { ["runs"] = {} }'))
check(old:find("old manual one", 1, true) and not old:find("| B01 |", 1, true), "file of the old probe")
-- A situation seen only by an older version keeps its answer, with a note.
local two = Report.Answers({ asked = "2/1.0.1/0.12", results = {
  { test = "B02", ok = true, v = "2/1.0.0/0.11", data = { bg = true, seen = "hidden", delay = 0.2 } },
  { test = "B02", ok = true, v = "2/1.0.1/0.12", data = { bg = false, seen = "ours", delay = 0.2 } },
} })
check(two[2][3] == "YES" and two[2][4]:find("[with 2, probe 1.0.0, add-on 0.11]", 1, true), two[2][4])
check(two[3][3] == "YES" and not two[3][4]:find("with 2", 1, true), two[3][4])
-- No carrier shown by the game: a ping on nobody is no failure, a refused one is.
local function pinged(refused)
  for _, row in ipairs(Report.Answers({ asked = "2/1/1", results = {
    { test = "B03", ok = not refused, v = "2/1/1", data = { bg = true, unit = "arena1", error = refused } },
    { test = "B03", ok = true, v = "2/1/1", data = { bg = true, unit = "nobody" } },
  } })) do if row[2] == "Who is pinged" then return row[3], row[4] end end
end
check(pinged() == "YES" and select(2, pinged()):find("nobody: 1", 1, true), tostring(pinged()))
check(pinged("no") == "NO", tostring(pinged("no")))
local journal = table.concat(Report.Journal({
  "23:59:50 [zone] entered a battleground: Warsong Gulch (instanceID; x), wheel WSG",
  "23:59:55 [call] BG WSG cancel:  (2)",
  "00:00:02 [call] BG WSG sent: TAKE: emergency, take their flag now (3-2) [fit r1:0,-2]",
  "00:00:30 [session] end, stats: ",
  "00:00:40 [zone] entered a battleground: Warsong Gulch (instanceID; x), wheel WSG",
  "00:01:00 [zone] left the battleground, stats: ",
  "00:02:00 [call] practice WSG sent: DEF: defend MID (4-4)",
}), "\n")
check(journal:find("1 games, 1 calls, 1 cancelled", 1, true), journal)
check(journal:find("2 then TAKE: emergency, take their flag now (1)", 1, true), journal)
check(not pcall(Report.Parse, "nothing"), "an empty file is an error")

print("== 7. Clips played again end the same way")
local function replayAll(list, name)
  local calls, different = 0, 0
  for _, clip in ipairs(list) do
    for _, c in ipairs(Replay(Emu, ns, clip, "TAB", KEYS)) do
      calls = calls + 1
      if not c.same then
        different = different + 1
        print(("  different: %s, %s, %.1f s, %s: %s %s \"%s\", now %s %s \"%s\""):format(name, clip.why, c.at, tostring(c.map),
          tostring(c.before.result), tostring(c.before.path), tostring(c.before.msg), tostring(c.now.result), tostring(c.now.path), tostring(c.now.msg)))
      end
    end
  end
  return calls, different
end
Emu.setBG(false)
local calls, different = replayAll(got.CnCProbeDB[1].clips, "session")
check(calls > 20 and different == 0, different .. " of " .. calls .. " calls different")
-- The replay does tell a difference.
local wrong = got.CnCProbeDB[1].clips[1]
for _, entry in ipairs(wrong.log) do if entry.e == "close" then entry.msg = "?" end end
local _, seen = replayAll({ wrong }, "expected, on purpose")
check(seen > 0, "a different call is seen")

print("== 8. Clips from the real game")
local kept = 0
for path in io.popen("ls tools/clips/*.lua 2>/dev/null"):lines() do
  local some, bad = replayAll(dofile(path), path)
  check(bad == 0, bad .. " of " .. some .. " calls different in " .. path)
  kept = kept + some
end
print("  " .. kept .. " calls")

if arg and arg[1] == "--show" then print(text) end
print("ALL OK, " .. passed .. " checks")
