-- Offline test of the wheel: the real add-on files on the WoW emulation
-- (tools/sim/wowemu.lua). The mouse really moves, key bindings really
-- click the secure button, secure snippets run in a restricted
-- environment, timers really wait.
--
-- From the repo root:   lua5.1 tools/wheelsim.lua
-- The same file also runs under Lua 5.4 in node (tools/websim-check.mjs),
-- the runtime of the website (silentdany/cnc-site).

local ROOT = CNC_ROOT or "."
local read = CNC_READ or function(path)
  local f = assert(io.open(path, "rb"), "can't open " .. path)
  local s = f:read("*a")
  f:close()
  return s
end
local loadIn = (setfenv and loadstring) and function(src, name) return assert(loadstring(src, name)) end
  or function(src, name) return assert(load(src, name)) end

local Emu = loadIn(read(ROOT .. "/tools/sim/wowemu.lua"), "@wowemu.lua")()
Emu.bindings = { CNC_WHEEL = { "TAB" }, CNC_5 = { "SHIFT-TAB" }, CNC_1 = { "CTRL-TAB" }, CNC_3 = { "ALT-TAB" } }
Emu.units.target = { name = "Gruk", friendly = false }

local ns = Emu.loadAddon("CommandAndConquer", ROOT .. "/CommandAndConquer", read)
Emu.watchCalls(ns)
local W = ns.Wheel
local send = W.send
local R1, R2, R3, R4, R5, R6 = W.rings[1], W.rings[2], W.rings[3], W.rings[4], W.rings[5], W.rings[6]

local passed = 0
local function check(cond, what)
  if not cond then error("FAILED: " .. tostring(what), 2) end
  passed = passed + 1
end

-- Output since the last call: chats, pings, marks, calls, blocked, prints.
local log = { chat = {}, ping = {}, mark = {}, call = {}, blocked = {}, print = {} }
local function drain()
  for _, e in ipairs(Emu.output) do
    if log[e[1]] then table.insert(log[e[1]], e) end
  end
  Emu.output = {}
end
local function reset()
  drain()
  for k in pairs(log) do log[k] = {} end
end

local function lastChat() drain(); local e = log.chat[#log.chat]; return e and e[3] end
local function lastPing() drain(); local e = log.ping[#log.ping]; return e and (e[2] .. "@" .. e[3]) end
local function lastMacro() return Emu.macros[#Emu.macros] end

local function frameStep() Emu.tick(1 / 60) end
local function moveTo(node)
  check(node:IsVisible(), "node not visible")
  Emu.mouse(Emu.centerOf(node))
  frameStep()
end
local function key(k, down) Emu.key(k, down); frameStep() end
local function open(k) key(k or "TAB", true) end
local function release(k) key(k or "TAB", false) end

-- Opens the wheel, follows sectors given as {ring, index} (index 0 =
-- center), releases. Returns the chat message sent (or nil).
local function call(...)
  local before = #Emu.macros
  Emu.mouse(Emu.W / 2, Emu.H / 2) -- away from the edges (see 22)
  open()
  for _, step in ipairs({ ... }) do
    local ring = W.rings[step[1]]
    moveTo(step[2] == 0 and ring.center or ring.nodes[step[2]])
  end
  release()
  if #Emu.macros == before then return nil end
  return lastChat()
end
local function wait(s) Emu.wait(s) end

-- Moves the cursor dist wheel units from the active ring's center, along
-- the bearing (degrees clockwise from the top). With dist beyond the
-- ring's outer radius plus the gap, the cursor is in the red cancel ring.
local function toRing(dist, bearing)
  local ring = W.rings[send:GetAttribute("step") or 1]
  local x, y = Emu.centerOf(ring)
  local k = ring:GetEffectiveScale()
  local a = math.rad(bearing or 90)
  Emu.mouse(x + math.sin(a) * dist * k, y + math.cos(a) * dist * k)
  frameStep()
end
local function cancelDist()
  return W.RINGS[send:GetAttribute("step") or 1].outer + W.CANCEL_GAP + 15
end
-- Same as call(), but releases with the cursor in the red ring.
local function cancelCall(...)
  local before = #Emu.macros
  if select("#", ...) > 0 then Emu.mouse(Emu.W / 2, Emu.H / 2) end
  open()
  for _, step in ipairs({ ... }) do
    local ring = W.rings[step[1]]
    moveTo(step[2] == 0 and ring.center or ring.nodes[step[2]])
  end
  toRing(cancelDist())
  release()
  return #Emu.macros - before
end

-- Self-test at login: the emulated timers hide after 0.3 s.
wait(0.5)
drain()
check(ns.timersOK == true, "self-test should pass in the emulation")

print("== 1. DEF > ROOF, release")
Emu.looking, Emu.rightDown = true, true
check(call({ 1, 4 }, { 2, 2 }) == "DEF: defend OUR ROOF", lastChat())
check(not W.root:IsShown(), "wheel closed")
check(Emu.looking, "camera given back")
wait(1.1)

print("== 2. Step 1 has 5 sectors, pentagon, labels")
check(#R1.nodes == 5, "5 actions")
open()
local labels = {}
for i = 1, 5 do labels[i] = R1.nodes[i].label.text end
check(table.concat(labels, ",") == "EFC,ATTACK,FC,DEF,WARN", table.concat(labels, ","))
local x1, y1 = Emu.centerOf(R1.nodes[1])
local cx, cy = Emu.centerOf(R1)
check(math.abs(x1 - cx) < 0.01 and y1 > cy, "EFC on top")
release()
check(lastChat() == "DEF: defend OUR ROOF", "release at step 1 sends nothing")

print("== 3. Place layout (pyramid), the same for every action")
open(); moveTo(R1.nodes[4])
local want = { "FR", "ROOF", "RAMP", "MID", "GY", "TUN" }
for i = 1, 6 do check(R2.nodes[i].label.text == want[i], "slot " .. i .. " " .. tostring(R2.nodes[i].label.text)) end
check(R2.nodes[1].ring.color[3] > 0.9 and R2.nodes[1].ring.color[1] < 0.5, "DEF places are blue")
check(R2.nodes[4].ring.color == W.COLOR_RING_IDLE or R2.nodes[4].ring.color[2] == W.COLOR_RING_IDLE[2], "mid has no side")
release()

print("== 4. DEF and ATTACK counts")
wait(1.1)
check(call({ 1, 4 }, { 2, 1 }, { 4, 4 }) == "DEF: 3 defend OUR FLAG ROOM", lastChat())
wait(1.1)
check(call({ 1, 4 }, { 2, 6 }, { 4, 1 }) == "DEF: everyone defend OUR TUNNEL", lastChat())
wait(1.1)
reset()
check(call({ 1, 2 }, { 2, 2 }, { 4, 1 }) == "ATTACK: everyone attack EROOF", lastChat())
drain()
check(#log.ping == 0, "no ping with ATTACK (v0.9.1)")
wait(1.1)
check(call({ 1, 2 }, { 2, 3 }, { 4, 2 }) == "ATTACK: 1 attack ERAMP", lastChat())
wait(1.1)
check(call({ 1, 2 }, { 2, 4 }) == "ATTACK: attack MID", lastChat())
wait(1.1)
check(call({ 1, 2 }, { 2, 6 }, { 4, 0 }) == "ATTACK: attack ETUNNEL", "count center = without count")
check(R4.nodes[1].big.text == "ALL" and R4.nodes[6].big.text == "5", "count labels")
check(R4.nodes[5].big.text == "", "no 0 for ATTACK (WARN only)")
wait(1.1)
check(call({ 1, 4 }, { 2, 3 }, { 4, 5 }) == "DEF: defend OUR RAMP", "no 0 for DEF: empty sector ignored")

-- v0.11.2: ATTACK released at once = TAKE, without a ping.
wait(1.1)
drain(); reset()
check(call({ 1, 2 }) == "TAKE: emergency, take their flag now", lastChat())
wait(1.1)
check(call({ 1, 2 }, { 2, 0 }) == "TAKE: emergency, take their flag now", "center of the places")
drain()
check(#log.ping == 0, "no ping with TAKE")
open(); moveTo(R1.nodes[2])
check(W.preview.text.text == "TAKE: emergency, take their flag now", "preview after ATTACK")
check(ns.BuildTree().views["2"].center.icon == "take", "TAKE's icon at the center")
check(ns.BuildTree("AB").msgs["2"] == nil and ns.BuildTree("DI").msgs["2"] == nil, "Warsong Gulch only")
moveTo(R2.nodes[4]); release()
check(lastChat() == "ATTACK: attack MID", "the places still work")

print("== 5. EFC: release after step 1 = their carrier")
wait(1.1)
reset()
check(call({ 1, 1 }) == "EFC: attack their flag carrier", lastChat())
check(lastPing() == "attack@target", tostring(lastPing()))
wait(1.1)
check(call({ 1, 1 }, { 2, 3 }) == "EFC: their flag carrier is at OUR RAMP", lastChat())
wait(1.1)
check(call({ 1, 1 }, { 2, 3 }, { 3, 1 }) == "EFC: their flag carrier is at ERAMP", lastChat())
check(R3.nodes[1].ring.color[1] > 0.8 and R3.nodes[1].ring.color[3] < 0.3, "flip sector is red")
wait(1.1)
check(call({ 1, 1 }, { 2, 4 }) == "EFC: their flag carrier is at MID", lastChat())
check(not R3:IsShown(), "mid has no side")
-- v0.9: the flag room, on both sides.
wait(1.1)
check(call({ 1, 1 }, { 2, 1 }) == "EFC: their flag carrier is at OUR FLAG ROOM", lastChat())
check(R2.nodes[1].label.text == "FR" and R2.nodes[1].ring.color[3] > 0.9, "EFC flag room, blue")
wait(1.1)
check(call({ 1, 1 }, { 2, 1 }, { 3, 1 }) == "EFC: their flag carrier is at EFR", lastChat())
-- The side ring has no CANCEL sector any more: only the big sector.
Emu.mouse(Emu.W / 2, Emu.H / 2)
open(); moveTo(R1.nodes[1]); moveTo(R2.nodes[3])
check(R3:IsShown() and R3.nodes[1].icon:IsShown(), "big sector shown")
check(not R3.nodes[2].icon:IsShown() and not R3.nodes[3].icon:IsShown(), "no CANCEL sector")
moveTo(R3.nodes[3])
check(send:GetAttribute("path") == "1-3", "empty sector ignored")
release()
check(lastChat() == "EFC: their flag carrier is at OUR RAMP", lastChat())

-- v0.11.3: the carriers are arena1 and arena2, in any order. The one of the
-- right side is pinged, whoever the target is; the target when he is unknown
-- or dead; nobody when nothing fits.
print("== 5b. The ping finds the carrier")
local target = Emu.units.target
for _, enemyFirst in ipairs({ true, false }) do
  local e, f = enemyFirst and "arena1" or "arena2", enemyFirst and "arena2" or "arena1"
  Emu.units[e], Emu.units[f] = { name = "Zug", friendly = false }, { name = "Ally", friendly = true }
  for _, friendly in ipairs({ true, false }) do
    Emu.units.target = { name = "Someone", friendly = friendly }
    wait(1.1); call({ 1, 1 })
    check(lastPing() == "attack@" .. e, "their carrier: " .. tostring(lastPing()))
    wait(1.1); call({ 1, 3 })
    check(lastPing() == "assist@" .. f, "our carrier: " .. tostring(lastPing()))
  end
  Emu.units.target = { name = "Orc", friendly = false }
  Emu.units[e].dead = true
  wait(1.1); call({ 1, 1 })
  check(lastPing() == "attack@target", "dead carrier: the target")
  Emu.units[e], Emu.units.target = nil, nil
  drain()
  local count = #log.ping
  wait(1.1); call({ 1, 1 })
  drain()
  check(#log.ping == count, "only our carrier is known: EFC pings nobody")
  Emu.units[f] = nil
end
Emu.units.target = target

print("== 6. FC: DEF, TAKE, CAP first (v0.9.1)")
wait(1.1)
Emu.units.target = { name = "Bob", friendly = true }
reset()
check(call({ 1, 3 }) == "FC: escort our carrier", lastChat())
check(lastPing() == "assist@target", tostring(lastPing()))
Emu.mouse(Emu.W / 2, Emu.H / 2)
open(); moveTo(R1.nodes[3])
check(R6:IsShown() and not R2:IsShown(), "FC opens its ring of 3")
labels = {}
for i = 1, 3 do labels[i] = R6.nodes[i].label.text end
check(table.concat(labels, ",") == "DEF,TAKE,CAP", table.concat(labels, ","))
local tx, ty = Emu.centerOf(R6.nodes[1])
local rx, ry = Emu.centerOf(R6)
check(math.abs(tx - rx) < 0.01 and ty > ry, "DEF on top")
check(W.preview.text.text == "FC: escort our carrier", "preview at the center")
release()
check(lastChat() == "FC: escort our carrier", lastChat())
wait(1.1)
check(call({ 1, 3 }, { 6, 0 }) == "FC: escort our carrier", "center = escort")
check(lastPing() == "assist@target", tostring(lastPing()))
wait(1.1)
reset()
check(call({ 1, 3 }, { 6, 1 }) == "FC: escort our carrier", "DEF released at once = escort")
check(lastPing() == "assist@target", tostring(lastPing()))
wait(1.1)
reset()
check(call({ 1, 3 }, { 6, 2 }) == "TAKE: emergency, take their flag now", lastChat())
drain()
check(#log.ping == 0, "no ping with TAKE")
wait(1.1)
check(call({ 1, 3 }, { 6, 3 }) == "CAP: emergency, our flag is home, cap now", lastChat())
drain()
check(#log.ping == 0, "no ping with CAP")
check(not R2:IsShown() and not W.root:IsShown(), "TAKE and CAP end the call")
wait(1.1)
reset()
check(call({ 1, 3 }, { 6, 1 }, { 2, 6 }) == "FC: escort our carrier, ETUNNEL", lastChat())
check(lastPing() == "assist@target", tostring(lastPing()))
wait(1.1)
check(call({ 1, 3 }, { 6, 1 }, { 2, 6 }, { 3, 1 }) == "FC: escort our carrier, OUR TUNNEL", lastChat())
-- The flag room is back in FC (CAP left the places ring).
wait(1.1)
check(call({ 1, 3 }, { 6, 1 }, { 2, 1 }) == "FC: escort our carrier, EFR", lastChat())
check(R2.nodes[1].label.text == "FR" and R2.nodes[1].ring.color[1] > 0.8, "FC flag room, red first")
wait(1.1)
check(call({ 1, 3 }, { 6, 1 }, { 2, 1 }, { 3, 1 }) == "FC: escort our carrier, OUR FLAG ROOM", lastChat())
wait(1.1)
check(call({ 1, 3 }, { 6, 1 }, { 2, 4 }) == "FC: escort our carrier, MID", lastChat())
Emu.units.target = { name = "Gruk", friendly = false }

print("== 7. WARN (ex INC): home, their side, counts")
wait(1.1)
check(call({ 1, 5 }, { 2, 6 }) == "WARN: enemies coming at OUR TUNNEL", lastChat())
wait(1.1)
check(call({ 1, 5 }, { 2, 6 }, { 4, 4 }) == "WARN: 3 enemies coming at OUR TUNNEL", lastChat())
wait(1.1)
reset()
check(call({ 1, 5 }, { 2, 6 }, { 4, 2 }) == "WARN: 1 enemy coming at OUR TUNNEL", lastChat())
drain()
check(#log.ping == 0, "no ping with WARN (v0.9.1)")
wait(1.1)
check(call({ 1, 5 }, { 2, 3 }, { 4, 1 }) == "WARN: enemies at ERAMP", lastChat())
wait(1.1)
check(call({ 1, 5 }, { 2, 3 }, { 4, 1 }, { 5, 3 }) == "WARN: 2 enemies at ERAMP", lastChat())
wait(1.1)
check(call({ 1, 5 }, { 2, 3 }, { 4, 1 }, { 5, 1 }) == "WARN: all enemies at ERAMP", lastChat())
wait(1.1)
check(call({ 1, 5 }, { 2, 4 }, { 4, 1 }) == "WARN: all enemies coming at MID", lastChat())
wait(1.1)
-- 0 = nobody there (v0.9.1), bottom left, on both count rings.
check(call({ 1, 5 }, { 2, 3 }, { 4, 5 }) == "WARN: OUR RAMP clear", lastChat())
check(R4.nodes[5].big.text == "0", "0 bottom left: " .. tostring(R4.nodes[5].big.text))
wait(1.1)
check(call({ 1, 5 }, { 2, 3 }, { 4, 1 }, { 5, 5 }) == "WARN: ERAMP clear", lastChat())
check(R5.nodes[5].big.text == "0", "0 after the side change")
wait(1.1)
check(call({ 1, 5 }, { 2, 4 }, { 4, 5 }) == "WARN: MID clear", lastChat())
wait(1.1)
check(call({ 1, 5 }, { 2, 1 }, { 4, 5 }) == "WARN: OUR FLAG ROOM clear", lastChat())
drain()
check(#log.ping == 0, "no ping on a clear")

print("== 8. Nothing sent: centers, step 1")
local count = #Emu.macros
check(call({ 1, 4 }, { 2, 0 }) == nil, "places center of DEF sends nothing")
check(call() == nil, "release at step 1")
check(#Emu.macros == count, "nothing sent")

print("== 8b. Red cancel ring (v0.9): release in it = nothing sent, at every step")
reset()
count = #Emu.macros
local cancels = (CnCDB.report.stats.cancel or 0)
check(cancelCall() == 0, "step 1")
check(cancelCall({ 1, 1 }) == 0, "after EFC (center would send their carrier)")
check(cancelCall({ 1, 3 }) == 0, "FC ring (center would escort)")
check(cancelCall({ 1, 3 }, { 6, 1 }, { 2, 6 }) == 0, "FC > DEF > TUN, places ring")
check(cancelCall({ 1, 3 }, { 6, 1 }, { 2, 6 }, { 3, 1 }) == 0, "side ring, after the flip")
check(cancelCall({ 1, 5 }, { 2, 3 }, { 4, 1 }, { 5, 4 }) == 0, "second count ring")
check(cancelCall({ 1, 2 }, { 2, 2 }, { 4, 0 }) == 0, "count ring center picked, then the ring")
drain()
check(#Emu.macros == count and #log.ping == 0, "no message, no ping")
check(CnCDB.report.stats.cancel == cancels + 7, "cancels counted: " .. tostring(CnCDB.report.stats.cancel))
check(send:GetAttribute("result") == "cancel" and not W.root:IsShown(), "closed, result cancel")
check(W.toast:IsShown() and W.toast.text.text == "Cancelled", "toast says cancelled")
-- Every direction, every ring: just inside the gap still sends.
for _, bearing in ipairs({ 0, 45, 135, 200, 300 }) do
  open(); moveTo(R1.nodes[4]); moveTo(R2.nodes[2])
  toRing(W.RINGS[4].outer + W.CANCEL_GAP - 3, bearing)
  release()
  check(lastChat() == "DEF: defend OUR ROOF", "inside the gap at " .. bearing .. ": " .. tostring(lastChat()))
  reset()
  check(cancelCall({ 1, 4 }, { 2, 2 }) == 0, "ring at " .. bearing)
end
-- Into the ring and back: the call is sent as usual.
open(); moveTo(R1.nodes[2]); moveTo(R2.nodes[4])
toRing(cancelDist(), 30)
check(W.aim == -1, "aim says cancel")
check(W.preview:IsShown() and W.preview.text.text == "Cancel", "preview says cancel")
local side = R4.cancelSide
check(math.abs(R4.cancel.width - side * 1.07) < 0.01 and R4.cancel.color[4] > 0.9, "ring grows and lights up")
toRing(0)
check(W.aim ~= -1 and W.preview.text.text == "ATTACK: attack MID", "back inside")
check(math.abs(R4.cancel.width - side) < 0.01 and R4.cancel.color[4] < 0.5, "ring back to discreet")
release()
check(lastChat() == "ATTACK: attack MID", lastChat())
-- Ring sizes: inner edge right outside the wheel.
for r, ring in ipairs(W.rings) do
  check(math.abs(ring.cancelSide * 0.40 - (W.RINGS[r].outer + W.CANCEL_GAP)) < 0.01, "ring " .. r .. " inner edge")
end

print("== 9. Direct keys")
wait(1.1)
open("SHIFT-TAB"); check(R2:IsShown() and not R1:IsShown(), "key 5 (top left, WARN) opens the places")
moveTo(R2.nodes[5]); moveTo(R4.nodes[6]); release("SHIFT-TAB")
check(lastChat() == "WARN: 5 enemies coming at OUR GRAVEYARD", lastChat())
wait(1.1)
open("CTRL-TAB"); release("CTRL-TAB")
check(lastChat() == "EFC: attack their flag carrier", "key 1 (top, EFC), release = their carrier")
wait(1.1)
open("ALT-TAB"); check(R6:IsShown() and not R1:IsShown() and not R2:IsShown(), "key 3 (bottom right, FC) opens the FC ring")
moveTo(R6.nodes[2]); release("ALT-TAB")
check(lastChat() == "TAKE: emergency, take their flag now", lastChat())
wait(1.1)
open("ALT-TAB"); moveTo(R6.nodes[1]); moveTo(R2.nodes[3]); release("ALT-TAB")
check(lastChat() == "FC: escort our carrier, ERAMP", lastChat())
wait(1.1)
open("ALT-TAB"); release("ALT-TAB")
check(lastChat() == "FC: escort our carrier", "key 3 released at once = escort")
check(BINDING_NAME_CNC_1 == "C&C: 1 top" and BINDING_NAME_CNC_5 == "C&C: 5 top left", tostring(BINDING_NAME_CNC_5))
check(BINDING_NAME_CNC_INC == nil and BINDING_NAME_CNC_EFC == nil, "old action keys gone")

print("== 10. No anti-spam: calls right after each other all go")
wait(1.1)
check(call({ 1, 4 }, { 2, 5 }) == "DEF: defend OUR GRAVEYARD", lastChat())
reset()
check(call({ 1, 2 }, { 2, 5 }) == "ATTACK: attack EGY", "second call at once goes")
check(call({ 1, 2 }, { 2, 5 }) == "ATTACK: attack EGY", "the same call again goes")

print("== 11. Outside a BG: practice whisper (automatic)")
wait(1.1)
Emu.setBG(false)
check(call({ 1, 3 }, { 6, 3 }) == "CAP: emergency, our flag is home, cap now", lastChat())
check(lastMacro():match("^/w Elemente%-Venera CAP"), lastMacro())
Emu.setBG(true)

print("== 11b. Which battleground: Arathi Basin gets its own wheel")
-- Dany, 19/12/2026: in Arathi the add-on still sent WSG calls to /bg.
local R7 = W.rings[ns.RING_BASES]
local function lastPrint() drain(); local e = log.print[#log.print]; return e and e[2] or "" end
local AB_WARN = "WARN: 3 enemies coming at BLACKSMITH"
for _, bg in ipairs({
  { 529, "Arathi Basin" },     -- Classic instanceID
  { 2107, "Arathi Basin" },    -- modern instanceID
  { 0, "Bassin d'Arathi" },    -- French client, no ID: the name
  { 0, "Bassin d\226\128\153Arathi" }, -- same, curly apostrophe
  { 99999, "Arathi Basin" },   -- unknown ID, English name
}) do
  wait(1.1)
  reset()
  Emu.setBG(true, bg[1], bg[2])
  check(ns.CurrentBattleground() == "AB", bg[2] .. " " .. bg[1] .. " seen as " .. tostring(ns.CurrentBattleground()))
  check(W.map == "AB", "wheel " .. tostring(W.map))
  check(lastPrint():find("Arathi Basin: Arathi Basin wheel, calls go to /bg.", 1, true), lastPrint())
  check(call({ 1, 5 }, { 7, 1 }, { 4, 4 }) == AB_WARN, lastChat())
  check(lastMacro() == "/bg " .. AB_WARN, "AB call in /bg, no ping: " .. lastMacro())
  Emu.setBG(true) -- back to Warsong Gulch
  check(W.map == "WSG" and lastPrint():find("Warsong Gulch: Warsong Gulch wheel, calls go to /bg", 1, true), lastPrint())
end
-- Darkspear Islands: map 2997 in Forever's client data.
for _, bg in ipairs({
  { 2997, "Darkspear Islands" }, { 0, "Darkspear Islands" },
  { 0, "\195\142les des Sombrelances" }, { 2997, "Îles des Sombrelances" },
}) do
  wait(1.1)
  Emu.setBG(false)
  Emu.setBG(true, bg[1], bg[2])
  check(ns.CurrentBattleground() == "DI" and W.map == "DI", bg[2] .. " seen as " .. tostring(ns.CurrentBattleground()))
  check(lastPrint():find("Darkspear Islands: Darkspear Islands wheel, calls go to /bg.", 1, true), lastPrint())
  check(call({ 1, 5 }, { 7, 4 }, { 4, 4 }) == "WARN: 3 enemies coming at CAMP", lastChat())
  check(lastMacro() == "/bg WARN: 3 enemies coming at CAMP", lastMacro())
end
-- Another battleground Forever has or could add: never the wrong wheel in /bg.
for _, bg in ipairs({ { 3005, "Battle for Gilneas", "BFG" }, { 0, "Bataille de Gilnéas", "BFG" }, { 12345, "?", "OTHER" } }) do
  wait(1.1)
  Emu.setBG(false)
  Emu.setBG(true, bg[1], bg[2])
  check(ns.CurrentBattleground() == bg[3], bg[2] .. " seen as " .. tostring(ns.CurrentBattleground()))
  check(lastPrint():find("no wheel for this battleground yet", 1, true), lastPrint())
  check(call({ 1, 3 }, { 6, 3 }) == "CAP: emergency, our flag is home, cap now", lastChat())
  check(lastMacro():match("^/w "), "whispered in " .. bg[2] .. ": " .. lastMacro())
end
-- Alterac: no wheel, nothing to /bg.
wait(1.1)
Emu.setBG(true, 30, "Alterac Valley")
check(ns.CurrentBattleground() == "AV" and W.map == "WSG", tostring(W.map))
check(lastPrint():find("Alterac Valley: no wheel for this battleground yet", 1, true), lastPrint())
check(call({ 1, 3 }, { 6, 3 }) == "CAP: emergency, our flag is home, cap now", lastChat())
check(lastMacro():match("^/w Elemente%-Venera CAP"), "whispered in Alterac: " .. lastMacro())
for _, bg in ipairs({ { 489, "Warsong Gulch" }, { 2106, "Warsong Gulch" }, { 0, "Goulet des Chanteguerres" }, { 0, "?" } }) do
  wait(1.1)
  Emu.setBG(false)
  Emu.setBG(true, bg[1], bg[2])
  check(ns.CurrentBattleground() == "WSG" and W.map == "WSG", bg[2] .. " " .. bg[1])
  check(call({ 1, 3 }, { 6, 3 }) == "CAP: emergency, our flag is home, cap now", lastChat())
  check(lastMacro():match("^/bg CAP"), "/bg in " .. bg[2] .. ": " .. lastMacro())
end
-- Into Arathi in combat: the wheel changes when the fight ends.
wait(1.1)
Emu.setCombat(true)
Emu.setBG(true, 2107, "Arathi Basin")
check(W.map == "WSG", "no change in combat")
Emu.setCombat(false)
check(W.map == "AB", "Arathi after combat")
check(call({ 1, 5 }, { 7, 1 }, { 4, 4 }) == AB_WARN and lastMacro() == "/bg " .. AB_WARN, lastMacro())

print("== 11c. Arathi Basin wheel: actions, bases, counts")
local abTree = W.trees.AB
local function abCall(keys, want)
  local path = assert(ns.PathFromKeys(abTree, keys), keys)
  local steps, base = {}, ""
  for idx in path:gmatch("%d+") do
    steps[#steps + 1] = { abTree.views[base].ring, tonumber(idx) }
    base = (base == "") and idx or (base .. "-" .. idx)
  end
  wait(1.1)
  local got = call((table.unpack or unpack)(steps))
  check(got == want, keys .. " -> " .. tostring(got))
  check(lastMacro() == "/bg " .. want, lastMacro())
end
-- Step 1: RETAKE top, ATTACK top right, HELP bottom right, DEF bottom left, WARN top left.
for i, key in ipairs({ "RETAKE", "ATTACK", "HELP", "DEF", "WARN" }) do
  check(abTree.views[""].nodes[i].key == key, "AB action " .. i)
end
-- Step 2: the bases as on the map, north up.
for i, key in ipairs({ "BS", "GM", "FARM", "LM", "ST" }) do
  check(abTree.views["1"].nodes[i].key == key and abTree.views["1"].nodes[i].side == "neutral", "AB base " .. i)
end
check(abTree.views["1"].ring == ns.RING_BASES and R7.nodes[5] and not R7.nodes[6], "5 bases on ring 7")
abCall("RETAKE > LM", "RETAKE: they are capping LUMBER MILL, retake it now")
abCall("RETAKE > LM > 2", "RETAKE: 2 retake LUMBER MILL now")
abCall("ATTACK > GM", "ATTACK: go take GOLD MINE")
abCall("ATTACK > GM > ALL", "ATTACK: everyone go take GOLD MINE")
abCall("ATTACK > GM > 5", "ATTACK: 5 go take GOLD MINE")
abCall("HELP > FARM", "HELP: fighting at FARM, need help")
abCall("HELP > FARM > 2", "HELP: need 2 more at FARM")
abCall("HELP > FARM > ALL", "HELP: everyone come to FARM")
abCall("DEF > ST", "DEF: defend STABLES")
abCall("DEF > ST > 1", "DEF: 1 defend STABLES")
abCall("WARN > BS", "WARN: enemies coming at BLACKSMITH")
abCall("WARN > BS > 1", "WARN: 1 enemy coming at BLACKSMITH")
abCall("WARN > BS > ALL", "WARN: all enemies coming at BLACKSMITH")
abCall("WARN > BS > 0", "WARN: BLACKSMITH clear")
check(not ns.PathFromKeys(abTree, "DEF > ST > 0"), "0 only on WARN")
-- Centers send nothing on the bases ring, a base alone on the count ring.
wait(1.1)
check(call({ 1, 4 }, { 7, 0 }) == nil, "bases ring center: nothing")
check(call({ 1, 4 }, { 7, 5 }, { 4, 0 }) == "DEF: defend STABLES", lastChat())
-- Release in the red ring: nothing.
wait(1.1)
local before = #Emu.macros
open(); moveTo(W.rings[1].nodes[2]); moveTo(R7.nodes[2])
check(send:GetAttribute("msg") == "ATTACK: go take GOLD MINE", "picked before cancelling")
local cx, cy = Emu.centerOf(W.rings[4])
Emu.mouse(cx + 240, cy); frameStep(); release()
check(#Emu.macros == before and send:GetAttribute("result") == "cancel", "cancel ring in AB")
-- Direct keys are positional: key 1 (CTRL-TAB) opens RETAKE's bases.
wait(1.1)
open("CTRL-TAB"); moveTo(R7.nodes[4]); release("CTRL-TAB")
check(lastChat() == "RETAKE: they are capping LUMBER MILL, retake it now", lastChat())
wait(1.1)
open("SHIFT-TAB"); moveTo(R7.nodes[1]); moveTo(W.rings[4].nodes[5]); release("SHIFT-TAB")
check(lastChat() == "WARN: BLACKSMITH clear", "key 5 = WARN on both maps: " .. tostring(lastChat()))
-- Nothing of the Warsong Gulch wheel is left in the secure attributes.
for path in pairs(W.trees.WSG.msgs) do
  local want = abTree.msgs[path]
  check(send:GetAttribute("m" .. path) == want, "attribute m" .. path)
  check(send:GetAttribute("p" .. path) == nil, "no ping in AB: " .. path)
end
for path in pairs(W.trees.WSG.meMsgs) do check(send:GetAttribute("m!" .. path) == nil, "m!" .. path) end
for path in pairs(W.trees.WSG.nexts) do check(send:GetAttribute("next-" .. path) == abTree.nexts[path], "next-" .. path) end
-- Back to Warsong Gulch: its messages and pings are back.
Emu.setBG(true)
for path, msg in pairs(W.trees.WSG.msgs) do check(send:GetAttribute("m" .. path) == msg, "WSG m" .. path) end
check(send:GetAttribute("p1") ~= nil, "EFC ping back")
for path in pairs(abTree.msgs) do
  if not W.trees.WSG.msgs[path] then check(send:GetAttribute("m" .. path) == nil, "AB left: " .. path) end
end

print("== 11d. Darkspear Islands wheel: Warsong Gulch's actions, 5 places")
wait(1.1)
Emu.setBG(true, 2997, "Darkspear Islands")
local diTree = W.trees.DI
local function diCall(keys, want, ping)
  local path = assert(ns.PathFromKeys(diTree, keys), keys)
  local steps, base = {}, ""
  for idx in path:gmatch("%d+") do
    steps[#steps + 1] = { diTree.views[base].ring, tonumber(idx) }
    base = (base == "") and idx or (base .. "-" .. idx)
  end
  wait(1.1)
  local got = call((table.unpack or unpack)(steps))
  check(got == want, keys .. " -> " .. tostring(got))
  check(lastMacro() == "/bg " .. want .. (ping and ("\n" .. ping) or ""), lastMacro())
end
for i, action in ipairs(ns.ACTIONS) do
  check(diTree.views[""].nodes[i].key == action.key, "step 1 is Warsong Gulch's: " .. action.key)
end
for i, key in ipairs({ "MID", "TOWER", "RUINS", "CAMP", "COVE" }) do
  check(diTree.views["1"].nodes[i].key == key and diTree.views["1"].nodes[i].side == "neutral", "DI place " .. i)
end
local PING_E = "/ping [@arena1,harm,nodead] attack; [@arena2,harm,nodead] attack; [@target,harm,nodead] attack"
local PING_F = "/ping [@arena1,help,nodead] assist; [@arena2,help,nodead] assist; [@target,help,nodead] assist"
diCall("EFC", "EFC: attack their flag carrier", PING_E)
diCall("EFC > RUINS", "EFC: their flag carrier is at RUINS", PING_E)
diCall("ATTACK > TOWER", "ATTACK: go take ABANDONED TOWER")
diCall("ATTACK > MID > ALL", "ATTACK: everyone go take MID")
diCall("FC", "FC: escort our carrier", PING_F)
diCall("FC > DEF", "FC: escort our carrier", PING_F)
diCall("FC > DEF > MID", "FC: escort our carrier, MID", PING_F)
diCall("FC > TAKE", "TAKE: the flag is free, take it now")
diCall("FC > CAP", "CAP: bring the flag to one of our bases")
diCall("FC > CAP > COVE", "CAP: bring the flag to SHIPWRECK COVE")
diCall("DEF > CAMP > 2", "DEF: 2 defend CAMP")
diCall("WARN > COVE", "WARN: enemies coming at SHIPWRECK COVE")
diCall("WARN > RUINS > 1", "WARN: 1 enemy coming at RUINS")
diCall("WARN > MID > 0", "WARN: MID clear")
check(not ns.PathFromKeys(diTree, "FC > CAP > MID"), "no base in the middle to bring the flag to")
check(not ns.PathFromKeys(diTree, "EFC > CAMP > 2"), "no count on a carrier")
-- CAP's ring: the empty top sector picks nothing, the center keeps CAP.
wait(1.1)
open(); moveTo(R1.nodes[3]); moveTo(R6.nodes[3])
check(not R7.fills[1]:IsShown() and R7.fills[2]:IsShown(), "no sector on top of CAP's bases")
check(R7.center.icon:GetTexture() == ns.ICONS.cap, "CAP in the center of its bases")
Emu.mouse(Emu.centerOf(R7.nodes[1])); frameStep()
check(send:GetAttribute("msg") == "CAP: bring the flag to one of our bases", "empty sector ignored")
check(W.aim == 0, "empty sector not lit: " .. tostring(W.aim))
release()
check(lastChat() == "CAP: bring the flag to one of our bases", lastChat())
-- Direct key 3 opens the FC ring here too.
wait(1.1)
open("ALT-TAB"); moveTo(R6.nodes[2]); release("ALT-TAB")
check(lastChat() == "TAKE: the flag is free, take it now", lastChat())
-- Nothing of another wheel is left, both ways.
local function onlyTree(want, name)
  for _, t in pairs(W.trees) do
    for path in pairs(t.msgs) do check(send:GetAttribute("m" .. path) == want.msgs[path], name .. " m" .. path) end
    for path in pairs(t.meMsgs) do check(send:GetAttribute("m!" .. path) == want.meMsgs[path], name .. " m!" .. path) end
    for path in pairs(t.nexts) do check(send:GetAttribute("next-" .. path) == want.nexts[path], name .. " next-" .. path) end
    for path in pairs(t.msgs) do
      check(send:GetAttribute("p" .. path) == (want.msgs[path] and ns.PingLine(want.pings[path], {}) or nil), name .. " p" .. path)
    end
  end
end
onlyTree(diTree, "DI")
Emu.setBG(true, 529, "Arathi Basin")
onlyTree(abTree, "AB")
Emu.setBG(true)
onlyTree(W.trees.WSG, "WSG")

print("== 11e. The game's own icons")
-- Every icon named in the trees has its file number, and no number is used
-- by two sectors of the same ring.
for map, tree in pairs(W.trees) do
  for base, view in pairs(tree.views) do
    local seen = {}
    for i, node in pairs(view.nodes) do
      if node.icon then
        local id = ns.ICONS[node.icon]
        check(type(id) == "number", map .. " " .. base .. ": no file for " .. node.icon)
        check(not seen[id or ""], map .. " " .. base .. ": twice " .. node.icon)
        seen[id or ""] = true
      else
        check(node.count, map .. " " .. base .. " " .. i .. ": no icon")
      end
    end
  end
end
for map, icons in pairs({ AB = { "bs", "gm", "farm", "lm", "st" }, DI = { "mid", "tower", "ruins", "camp", "cove" } }) do
  wait(1.1)
  Emu.setBG(true, map == "AB" and 529 or 2997, ns.MAPS[map].name)
  open(); moveTo(R1.nodes[4])
  for i, name in ipairs(icons) do
    local node = R7.nodes[i]
    check(node.icon:GetTexture() == ns.ICONS[name] and node.icon.mask, map .. " icon " .. i)
    check((node.icon.color or { 1 })[1] == 1 and node.ring:IsShown(), "in its own colors, in its ring")
    check(node.ring.color[2] == W.COLOR_RING_IDLE[2], "no side here")
  end
  check(R7.center.icon:GetTexture() == ns.ICONS.def, "action in the center")
  moveTo(R7.nodes[3])
  check(R4.center.icon:GetTexture() == ns.ICONS[icons[3]], "the base picked, in the center of the counts")
  check(not R4.nodes[1].icon:IsShown() and not R4.nodes[1].ring:IsShown(), "numbers have no icon and no ring")
  check(Emu.draw():find("\t" .. ns.ICONS[icons[3]] .. "\t", 1, true), "drawn by the emulation")
  check(Emu.draw():find("\to\n"), "cut round")
  release()
end
wait(1.1)
Emu.setBG(true)

print("== 11f. /cnc map: practice wheel outside battlegrounds")
wait(1.1)
Emu.setBG(false)
SlashCmdList.COMMANDANDCONQUER("map ab")
check(W.map == "AB" and CnCDB.practiceMap == "AB", tostring(W.map))
check(call({ 1, 5 }, { 7, 1 }, { 4, 4 }) == AB_WARN, lastChat())
check(lastMacro() == "/w Elemente-Venera " .. AB_WARN, lastMacro())
Emu.setBG(true) -- Warsong Gulch picks its wheel whatever the practice wheel
check(W.map == "WSG", "WSG in WSG")
SlashCmdList.COMMANDANDCONQUER("map wsg")
check(W.map == "WSG" and CnCDB.practiceMap == "WSG", "practice wheel back to WSG")
Emu.setBG(false)
SlashCmdList.COMMANDANDCONQUER("map di")
check(W.map == "DI" and CnCDB.practiceMap == "DI", "Darkspear Islands practice wheel")
CnCDB.practiceMap = "GONE" -- saved by another version of the add-on
Emu.setBG(true); Emu.setBG(false)
check(W.map == "WSG", "unknown practice wheel saved: Warsong Gulch")
SlashCmdList.COMMANDANDCONQUER("map wsg")
Emu.setBG(true)
SlashCmdList.COMMANDANDCONQUER("map xyz")
check(lastPrint():find("usage: /cnc map wsg|ab|di ", 1, true), lastPrint())
Emu.setCombat(true)
SlashCmdList.COMMANDANDCONQUER("map ab")
check(CnCDB.practiceMap == "WSG" and lastPrint():find("in combat", 1, true), "no change in combat")
Emu.setCombat(false)

print("== 12. Every message fits a macro, every path has a view")
for path, msg in pairs(ns.BuildTree("AB").msgs) do
  check(#("/bg " .. msg) < 255, "AB " .. path)
  check(msg:match("^%u+: "), "abbreviation first: " .. msg)
  check(not msg:find("OUR ") and not msg:find("FLAG"), "no WSG word in AB: " .. msg)
end
for path, r in pairs(ns.BuildTree("AB").nexts) do check(ns.BuildTree("AB").views[path].ring == r, "AB view " .. path) end
for path, msg in pairs(diTree.msgs) do
  for _, opts in ipairs({ {}, { enemyUnit = "arena1", friendUnit = "arena2" } }) do
    check(#("/bg " .. msg .. "\n" .. (ns.PingLine(diTree.pings[path], opts) or "")) < 255, "DI " .. path)
  end
  check(msg:match("^%u+: "), "abbreviation first: " .. msg)
  check(not msg:find("OUR ") and not msg:find("FLAG ROOM") and not msg:find("RAMP"), "no WSG place in DI: " .. msg)
end
for path, r in pairs(diTree.nexts) do check(diTree.views[path].ring == r, "DI view " .. path) end
local tree = ns.BuildTree()
local total = 0
for path, msg in pairs(tree.msgs) do
  total = total + 1
  for _, opts in ipairs({ {}, { enemyUnit = "arena1", friendUnit = "arena2" } }) do
    check(#("/bg " .. msg .. "\n" .. (ns.PingLine(tree.pings[path], opts) or "")) < 255, path)
  end
  check(msg:match("^%u+: "), "abbreviation first: " .. msg)
end
for path, r in pairs(tree.nexts) do check(tree.views[path] and tree.views[path].ring == r, "view " .. path) end
-- Pings only on the carriers (v0.9.1), never on TAKE or CAP.
for path, msg in pairs(tree.msgs) do
  local abbr = msg:match("^(%u+):")
  local want = (abbr == "EFC" or abbr == "FC")
  check((tree.pings[path] ~= nil) == want, "ping on " .. path .. ": " .. msg)
end
print("  " .. total .. " messages")

print("== 12b. Side of every call: ring colour, OUR / THEIR in the message")
-- Dany saw a call with the wrong side (04/12/2026). Every path with a side
-- is played for real: the ring of the picked icon must have the side's colour, and the
-- message must say that side, and never the other one. Their side is
-- written E + place since v0.9.1 ("ERAMP"), our side "OUR RAMP".
local ENAME = {}
for _, place in ipairs(ns.PLACES) do ENAME[place.key] = place.ename end
local SIDE_COLOR = { ours = W.COLOR_RING.ours, theirs = W.COLOR_RING.theirs, neutral = W.COLOR_RING_IDLE }
local function stepsOf(path)
  local steps, base, ring = {}, "", 1
  for idx in path:gmatch("%d+") do
    steps[#steps + 1] = { ring, tonumber(idx) }
    base = (base == "") and idx or (base .. "-" .. idx)
    ring = tree.nexts[base]
  end
  return steps
end
local played = 0
local keys = {}
for path in pairs(tree.msgs) do keys[#keys + 1] = path end
table.sort(keys)
for _, path in ipairs(keys) do
  local info, msg = tree.paths[path], tree.msgs[path]
  if info.side then
    local our = msg:find("OUR ") ~= nil
    local ename = ENAME[info.place]
    local their = ename ~= nil and msg:find(ename, 1, true) ~= nil
    check(not msg:find("THEIR "), path .. " old THEIR form: " .. msg)
    if info.side == "theirs" then check(ename and msg:sub(-#ename) == ename or msg:find(ename .. " clear", 1, true), path .. " E form: " .. msg) end
    if info.side == "ours" then check(our and not their, path .. " should say OUR: " .. msg)
    elseif info.side == "theirs" then check(their and not our, path .. " should say THEIR: " .. msg)
    else check(not our and not their, path .. " has no side: " .. msg) end
    -- Played: the last sector picked that shows a side is the place.
    local steps = stepsOf(path)
    Emu.mouse(Emu.W / 2, Emu.H / 2)
    open()
    local placeNode, base = nil, ""
    for _, st in ipairs(steps) do
      local node = W.rings[st[1]].nodes[st[2]]
      moveTo(node)
      if tree.views[base].nodes[st[2]].side then placeNode = node end
      base = (base == "") and ("" .. st[2]) or (base .. "-" .. st[2])
    end
    local c, want = placeNode.ring.color, SIDE_COLOR[info.side]
    check(math.abs(c[1] - want[1]) < 0.01 and math.abs(c[3] - want[3]) < 0.01, path .. " ring colour")
    check(W.preview.text.text == msg, path .. " preview: " .. tostring(W.preview.text.text))
    release()
    check(lastChat() == msg, path .. " sent: " .. tostring(lastChat()))
    played = played + 1
  end
end
print("  " .. played .. " calls with a side played")

print("== 13. Experimental: hover delay")
wait(1.1)
SlashCmdList.COMMANDANDCONQUER("exp on")
check(send:GetAttribute("dwell") == 0.1, "dwell on")
-- Flick across DEF to ATTACK in less than 0.1 s: only ATTACK counts.
open()
Emu.mouse(Emu.centerOf(R1.nodes[4])); Emu.tick(0.03)
check(not R2:IsShown(), "not picked yet")
Emu.mouse(Emu.centerOf(R1.nodes[2])); Emu.wait(0.15)
check(R2:IsShown() and send:GetAttribute("a") == 2, "ATTACK picked after the delay")
Emu.mouse(Emu.centerOf(R2.nodes[1])); Emu.wait(0.15)
release()
check(lastChat() == "ATTACK: attack EFR", lastChat())
-- Released before the delay: the pending sector is not taken.
wait(1.1)
open(); Emu.mouse(Emu.centerOf(R1.nodes[4])); Emu.wait(0.15)
Emu.mouse(Emu.centerOf(R2.nodes[3])); Emu.tick(0.03)
release()
check(lastChat() == "ATTACK: attack EFR", "pending pick dropped on release")

print("== 14. Experimental: Ignore my last call")
wait(1.1)
local function slowCall(...)
  local before = #Emu.macros
  open()
  for _, step in ipairs({ ... }) do
    local ring = W.rings[step[1]]
    Emu.mouse(Emu.centerOf(step[2] == 0 and ring.center or ring.nodes[step[2]]))
    Emu.wait(0.15)
  end
  release()
  if #Emu.macros > before then return lastChat() end
end
check(slowCall({ 1, 4 }, { 2, 6 }) == "DEF: defend OUR TUNNEL", lastChat())
wait(0.5)
check(slowCall() == "Ignore my last call", "tap within 3 s")
wait(0.5)
check(slowCall() == nil, "only once")
wait(1.1)
check(slowCall({ 1, 4 }, { 2, 6 }) == "DEF: defend OUR TUNNEL", lastChat())
wait(3.1)
check(slowCall() == nil, "after 3 s a tap sends nothing")
wait(1.1)
check(slowCall({ 1, 4 }, { 2, 6 }) == "DEF: defend OUR TUNNEL", lastChat())
wait(0.5)
check(cancelCall() == 0 and send:GetAttribute("result") == "cancel", "release in the red ring is not a tap")
SlashCmdList.COMMANDANDCONQUER("exp hover")
SlashCmdList.COMMANDANDCONQUER("exp undo")
check(send:GetAttribute("dwell") == nil and not send:GetAttribute("exp-undo"), "features off")

print("== 15. Experimental: carriers")
wait(1.1)
SlashCmdList.COMMANDANDCONQUER("carrier enemy arena1")
SlashCmdList.COMMANDANDCONQUER("carrier friend arena2")
reset()
check(call({ 1, 1 }, { 2, 6 }) == "EFC: their flag carrier is at OUR TUNNEL", lastChat())
check(lastPing() == "attack@target", "no carrier unit: falls back to the target")
Emu.units.arena1 = { name = "Zug", friendly = false }
Emu.units.arena2 = { name = "Ally", friendly = true }
wait(1.1)
check(call({ 1, 1 }) == "EFC: attack their flag carrier", lastChat())
check(lastPing() == "attack@arena1", tostring(lastPing()))
drain()
check(log.mark[#log.mark] and log.mark[#log.mark][2] == "8" and log.mark[#log.mark][4] == "Zug", "skull on their carrier")
wait(1.1)
check(call({ 1, 3 }) == "FC: escort our carrier", lastChat())
check(lastPing() == "assist@arena2", tostring(lastPing()))
-- You carry: UnitIsUnit is not in the restricted environment, so nothing
-- changes, unless Forever has it (hypothesis switch of the website).
Emu.units.arena2 = Emu.units.player
wait(1.1)
check(call({ 1, 3 }) == "FC: escort our carrier", "no UnitIsUnit in secure code")
Emu.secureExtras.UnitIsUnit = UnitIsUnit
wait(1.1)
check(call({ 1, 3 }, { 6, 1 }, { 2, 3 }) == "FC: I have their flag, escort me, ERAMP", lastChat())
check(lastPing() == "assist@player", tostring(lastPing()))
Emu.secureExtras.UnitIsUnit = nil
SlashCmdList.COMMANDANDCONQUER("exp off")
SlashCmdList.COMMANDANDCONQUER("carrier clear")
Emu.units.arena1, Emu.units.arena2 = nil, nil

print("== 16. In combat: nothing blocked, everything works")
wait(1.1)
reset()
Emu.setCombat(true)
check(call({ 1, 5 }, { 2, 1 }, { 4, 3 }) == "WARN: 2 enemies coming at OUR FLAG ROOM", lastChat())
wait(1.1)
check(call({ 1, 1 }, { 2, 2 }, { 3, 1 }) == "EFC: their flag carrier is at EROOF", lastChat())
SlashCmdList.COMMANDANDCONQUER("scale 1.5")
drain()
check(#log.blocked == 0, "blocked action in combat: " .. tostring(log.blocked[1] and log.blocked[1][2]))
Emu.setCombat(false)

print("== 17. /cnc scale keeps the wheel under the cursor")
SlashCmdList.COMMANDANDCONQUER("scale 1.4"); check(CnCDB.scale == 1.4, "scale")
SlashCmdList.COMMANDANDCONQUER("scale 9"); check(CnCDB.scale == 1.4, "bad scale refused")
wait(1.1)
check(call({ 1, 4 }, { 2, 2 }) == "DEF: defend OUR ROOF", "scaled wheel works")
SlashCmdList.COMMANDANDCONQUER("scale 1")

print("== 18. Aim highlight follows the cursor angle, empty sectors ignored")
open()
local ox, oy = Emu.centerOf(R1)
Emu.mouse(ox + 50, oy + 40); frameStep() -- ~51 degrees, before the icon: ATTACK (top right)
check(W.aim == 2, "aim " .. tostring(W.aim))
Emu.mouse(ox, oy + 20); frameStep()
check(W.aim == 0, "hollow center")
Emu.mouse(ox, oy + (W.RINGS[1].outer + W.CANCEL_GAP + 5)); frameStep()
check(W.aim == -1, "red ring: aim -1")
Emu.mouse(ox, oy); frameStep()
release()

print("== 19. Situations: every one still has its call in the wheel")
-- Each file on its battleground's wheel; ids are unique.
local ids = {}
local function checkSituations(file, mapTree, min)
  local text = read(ROOT .. "/tools/situations/" .. file)
  local n = 0
  for line in (text .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    if line:match("%S") and not line:match("^%s*#") then
      local fields = {}
      for field in (line .. "|"):gmatch("([^|]*)|") do fields[#fields + 1] = field:match("^%s*(.-)%s*$") end
      local path, err = ns.PathFromKeys(mapTree, fields[4] or "")
      check(path, file .. ": situation " .. tostring(fields[1]) .. ": " .. tostring(err))
      check(not ids[fields[1]], "duplicate situation id " .. tostring(fields[1]))
      ids[fields[1]] = true
      n = n + 1
    end
  end
  check(n >= min, file)
  print("  " .. n .. " situations in " .. file)
end
checkSituations("wsg.txt", tree, 10)
checkSituations("ab.txt", ns.BuildTree("AB"), 10)

print("== 20. Report")
local lines = CnCDB.report.lines
local joined = table.concat(lines, "\n")
check(joined:find("%[selftest%] secure timers OK"), "self-test noted")
check(joined:find("UnitIsUnit=false"), "secure env noted")
check(joined:find("%[call%] BG WSG sent"), "calls noted")
check(joined:find("%[call%] BG AB sent: WARN"), "Arathi calls noted")
check(joined:find("%[zone%] entered a battleground: Arathi Basin %(instanceID; instanceID 529"), "Arathi entry noted with its ID")
check(CnCDB.report.stats.blocked == nil, "nothing blocked")

print("== 21. Debug mode does not break anything")
SlashCmdList.COMMANDANDCONQUER("debug")
wait(1.1)
check(call({ 1, 3 }, { 6, 3 }) == "CAP: emergency, our flag is home, cap now", lastChat())
SlashCmdList.COMMANDANDCONQUER("debug")

print("== 22. The wheel stays on screen")
wait(1.1)
reset()
local function near(f, half)
  local x, y = Emu.centerOf(f)
  return math.abs(Emu.cursorX - x) <= half and math.abs(Emu.cursorY - y) <= half
end
local function inside(ring, spec)
  local x, y = Emu.centerOf(ring)
  local r = (spec.outer + 12) * ring:GetEffectiveScale()
  return x - r >= -0.01 and x + r <= Emu.W + 0.01 and y - r >= -0.01 and y + r <= Emu.H + 0.01
end
-- Opened at the top edge: the first ring opens whole, shifted down, and
-- the cursor ends up on EFC (top sector), which the shift does not pick.
Emu.mouse(Emu.W / 2, Emu.H - 60)
open()
check(inside(R1, W.RINGS[1]), "first ring on screen")
check(near(R1.nodes[1], W.RINGS[1].hit / 2 * R1:GetEffectiveScale()), "cursor on EFC after the shift")
check(send:GetAttribute("path") == "", "the shift picks nothing: " .. tostring(send:GetAttribute("path")))
Emu.mouse(Emu.centerOf(R1))
frameStep()
moveTo(R1.nodes[1])
check(send:GetAttribute("path") == "1", "EFC picked after a real move")
-- The places ring, opened on EFC near the top, is shifted down as well.
check(inside(R2, W.RINGS[2]), "places ring on screen")
local ax, ay = Emu.centerOf(R1.nodes[1])
local bx, by = Emu.centerOf(R2)
check(math.abs(ay - by) > 1, "places ring shifted from EFC")
moveTo(R2.nodes[3])
check(send:GetAttribute("path"):sub(1, 3) == "1-3", "RAMP picked: " .. tostring(send:GetAttribute("path")))
release()
check(lastChat() == "EFC: their flag carrier is at OUR RAMP", lastChat())
check(CnCDB.report.lines[#CnCDB.report.lines]:find("%[fit r1:0,%-"), "shift noted in the report: " .. CnCDB.report.lines[#CnCDB.report.lines])
-- Near the left edge, deeper rings: every ring stays whole.
wait(1.1)
Emu.mouse(30, Emu.H / 2)
open()
check(inside(R1, W.RINGS[1]), "first ring on screen (left)")
Emu.mouse(Emu.centerOf(R1))
frameStep()
moveTo(R1.nodes[4])
check(inside(R2, W.RINGS[2]), "places ring on screen (left)")
moveTo(R2.nodes[5])
check(send:GetAttribute("step") == 4, "count ring open")
check(inside(R4, W.RINGS[4]), "count ring on screen (left)")
release()
check(lastChat() == "DEF: defend OUR GRAVEYARD", lastChat())
-- Shifted rings cancel too: the red ring follows the ring, not the cursor.
reset()
Emu.mouse(30, Emu.H / 2)
check(cancelCall() == 0, "shifted first ring")
Emu.mouse(30, Emu.H / 2)
open(); Emu.mouse(Emu.centerOf(R1)); frameStep(); moveTo(R1.nodes[4]); moveTo(R2.nodes[5])
toRing(cancelDist(), 90)
release()
check(send:GetAttribute("result") == "cancel", "shifted count ring")
-- Away from the edges, nothing moves: the next ring opens right on the
-- picked sector.
wait(1.1)
Emu.mouse(Emu.W / 2, Emu.H / 2)
open()
local ox, oy = Emu.centerOf(R1)
check(math.abs(ox - Emu.W / 2) < 0.01 and math.abs(oy - Emu.H / 2) < 0.01, "first ring under the cursor")
moveTo(R1.nodes[4])
ax, ay = Emu.centerOf(R1.nodes[4])
bx, by = Emu.centerOf(R2)
check(math.abs(ax - bx) < 0.01 and math.abs(ay - by) < 0.01, "ring 2 on the picked sector")
release()
reset()

print("== 23. Key binding bodies compile as the game wraps them")
-- The game compiles each <Binding> body inside a function, on one line: a
-- line comment there comments out the closing "end" (error at login).
local xml = read(ROOT .. "/CommandAndConquer/Bindings.xml")
-- XML first: a comment may not contain a double hyphen (0.8.4 broke the
-- whole file this way: "not well-formed (invalid token)").
for body in xml:gmatch("<!%-%-(.-)%-%->") do
  check(not body:find("%-%-"), "double hyphen inside an XML comment of Bindings.xml")
end
local nb = 0
for name, body in xml:gmatch('<Binding name="([%w_]+)"[^>]*>(.-)</Binding>') do
  local ok, err = pcall(loadIn, "return function(keystate) " .. body .. " end", name)
  check(ok, "binding " .. name .. ": " .. tostring(err))
  nb = nb + 1
end
check(nb == 6, "bindings found: " .. nb)

print("== 24. /cnc timers runs the secure timer test again")
SlashCmdList.COMMANDANDCONQUER("timers")
wait(1)
local last = CnCDB.report.lines[#CnCDB.report.lines]
check(last:find("%[selftest%] secure timers OK %(probe hid after") and last:find("/cnc timers"), last)

print("ALL OK, " .. passed .. " checks, " .. #Emu.macros .. " macros sent (" .. _VERSION .. ")")
