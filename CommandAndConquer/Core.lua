-- Setup, key bindings, slash commands, experimental switches.
--
-- Secure frames, attributes and override bindings can only be changed out
-- of combat, so everything here is deferred to PLAYER_REGEN_ENABLED when
-- the player is fighting.

local ADDON_NAME, ns = ...
local W = ns.Wheel
local R = ns.Report

-- For CnCProbe, the silent recorder (probe/CnCProbe): it only reads.
CommandAndConquer = ns

local PREFIX = "|cff4fa3ffCommand & Conquer|r: "

BINDING_HEADER_CNC = "Command & Conquer"
BINDING_NAME_CNC_WHEEL = "C&C: wheel"
-- Direct keys by position (v0.9): "C&C: 1 top" ... "C&C: 5 top left".
for name, a in pairs(ns.DIRECT) do
  _G["BINDING_NAME_" .. name] = "C&C: " .. ns.DIRECT_NAMES[a]
end

local function out(fmt, ...)
  local text = select("#", ...) > 0 and fmt:format(...) or fmt
  DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. text)
end
ns.Print = out

local pendingSetup = false

-- /cnc debug prints what the wheel sees, to diagnose in game.
function ns.Debug(fmt, ...)
  if not ns.debug then return end
  local text = select("#", ...) > 0 and fmt:format(...) or fmt
  DEFAULT_CHAT_FRAME:AddMessage("|cff999999[C&C debug]|r " .. text)
end

local function playerFullName()
  local name, realm
  if UnitFullName then name, realm = UnitFullName("player") end
  name = name or UnitName("player")
  if (not realm or realm == "") and GetNormalizedRealmName then realm = GetNormalizedRealmName() end
  if realm and realm ~= "" then return name .. "-" .. realm end
  return name
end

-- Automatic: /bg in the battlegrounds that have a wheel, a whisper to
-- yourself anywhere else (practice). A saved test toggle stayed on in a BG once (17/11/2026), so
-- there is no toggle any more.
local function inBattleground()
  local _, instanceType = IsInInstance()
  return instanceType == "pvp"
end

-- Which battleground (docs/recherche-arathi.md, section 4). The wheel only
-- knew Warsong Gulch: in Arathi Basin it sent WSG calls (EFC, ramp...) to
-- /bg (Dany, 19/12/2026). instanceID first, then the name (English and
-- French clients). The IDs are those of Forever's own map list (Map table,
-- build 1.60.1.71619): 489, 529, 30, 2997, 3005; 2106 and 2107 are the
-- modern client's, kept in case Forever moves to them.
local BG_NAMES = {
  WSG = "Warsong Gulch", AB = "Arathi Basin", DI = "Darkspear Islands",
  AV = "Alterac Valley", BFG = "Battle for Gilneas", OTHER = "Unknown battleground",
}
local BG_BY_ID = {
  [489] = "WSG", [2106] = "WSG", [529] = "AB", [2107] = "AB", [2997] = "DI", [30] = "AV", [3005] = "BFG",
}
local BG_BY_NAME = {
  ["warsong gulch"] = "WSG", ["goulet des chanteguerres"] = "WSG",
  ["arathi basin"] = "AB", ["bassin d'arathi"] = "AB", ["bassin arathi"] = "AB",
  ["darkspear islands"] = "DI", ["îles des sombrelances"] = "DI",
  ["alterac valley"] = "AV", ["vallée d'alterac"] = "AV",
  ["battle for gilneas"] = "BFG", ["the battle for gilneas"] = "BFG", ["bataille de gilnéas"] = "BFG",
}

-- Values the game may hide from add-ons ("secret") are left out.
local function readable(v)
  if v == nil then return nil end
  if issecretvalue then
    local ok, secret = pcall(issecretvalue, v)
    if not ok or secret then return nil end
  end
  return v
end

local function lookupName(name)
  if type(name) ~= "string" or name == "" then return nil end
  -- lower() leaves accented capitals alone; the apostrophe may be curly.
  name = name:lower():gsub("\226\128\153", "'"):gsub("\195\142", "\195\174")
  return BG_BY_NAME[name]
end

-- Returns the battleground key (of BG_NAMES), how it was found, and what
-- the game said (for the report). nil outside battlegrounds.
local function currentBattleground()
  if not inBattleground() then return nil end
  local name, id
  if GetInstanceInfo then
    local info = { pcall(GetInstanceInfo) }
    if info[1] then
      name, id = readable(info[2]), readable(info[9])
    end
  end
  local zone = GetRealZoneText and readable(GetRealZoneText())
  local seen = ("instanceID %s, name %s, zone %s"):format(tostring(id), tostring(name), tostring(zone))
  local key = type(id) == "number" and BG_BY_ID[id]
  if key then return key, "instanceID", seen end
  key = lookupName(name) or lookupName(zone)
  if key then return key, "name", seen end
  -- An ID this version does not know is another battleground: its wheel
  -- would be the wrong one. No ID at all: Warsong Gulch, as before 0.9.2.
  if type(id) == "number" and id > 0 then return "OTHER", "unknown ID", seen end
  return "WSG", "unknown, Warsong Gulch by default", seen
end
ns.CurrentBattleground = currentBattleground

-- A wheel for Warsong Gulch, one for Arathi Basin (v0.10), one for Darkspear
-- Islands (v0.11). In those, calls go to /bg; anywhere else (Alterac included) they are whispered to
-- you, with the practice wheel chosen by /cnc map (Warsong Gulch first).
local function wheelFor(bg)
  if bg and ns.MAPS[bg] then return bg, true end
  local practice = CnCDB.practiceMap
  return practice and ns.MAPS[practice] and practice or "WSG", false
end

local function callsToBG()
  local _, toBG = wheelFor(currentBattleground())
  return toBG
end

local function whisperPrefix()
  return "/w " .. playerFullName()
end

local lastZone

-- "wsg|ab|di", for the usage lines.
local MAP_KEYS = table.concat(ns.MAP_ORDER, "|"):lower()

-- force: the practice wheel changed (/cnc map).
local function updatePrefix(force)
  local bg, how, seen = currentBattleground()
  local map, toBG = wheelFor(bg)
  local zone = (bg or "none") .. ":" .. map
  if zone == lastZone and not force then return end
  local prefix = toBG and "/bg" or whisperPrefix()
  if not (W:SetMap(map) and W:SetPrefix(prefix)) then
    return false
  end
  local wasBG = lastZone ~= nil and not lastZone:find("^none:")
  lastZone = zone
  if bg then
    R:Add("zone", "entered a battleground: %s (%s; %s), wheel %s", BG_NAMES[bg], how, seen, map)
  end
  if toBG then
    out("%s: %s wheel, calls go to /bg.", BG_NAMES[bg], ns.MAPS[map].name)
  elseif bg then
    out("%s: no wheel for this battleground yet, calls are whispered to you (practice, %s wheel), nothing goes to /bg.",
      BG_NAMES[bg], ns.MAPS[map].name)
  else
    out("outside battlegrounds: calls are whispered to you (practice, %s wheel, /cnc map to change).", ns.MAPS[map].name)
    if wasBG then R:Add("zone", "left the battleground, stats: %s", R:Summary()) end
  end
  return true
end

---------------------------------------------------------------------------
-- Options and experimental switches
--
-- Uncertain features sit behind "experimental", with an automatic fallback
-- to the v0.7 behaviour (decision 18/11/2026). Timed features need the
-- secure timer self-test to pass.
---------------------------------------------------------------------------

local EXP_FEATURES = {
  hover = "hover delay: a sector is picked after 0.1 s on its icon",
  undo = "tap the key within 3 s after a call: \"Ignore my last call\"",
  carrier = "skull on their carrier (/cnc carrier), \"I have their flag\" when you carry",
}

ns.timersOK = nil -- nil = not tested yet

local function defaults()
  CnCDB.exp = CnCDB.exp or {}
  local exp = CnCDB.exp
  if exp.on == nil then exp.on = false end
  for name in pairs(EXP_FEATURES) do
    if exp[name] == nil then exp[name] = true end
  end
  CnCDB.carriers = CnCDB.carriers or {}
end

local function expOn(name)
  return CnCDB.exp.on and CnCDB.exp[name]
end

local function carrierUnits()
  if not expOn("carrier") then return {} end
  return { enemyUnit = CnCDB.carriers.enemy, friendUnit = CnCDB.carriers.friend }
end

local function applyOptions()
  if InCombatLockdown() then
    pendingSetup = true
    return false
  end
  local timers = ns.timersOK == true
  local units = carrierUnits()
  W:SetOptions({
    dwell = (timers and expOn("hover")) and 0.1 or nil,
    undo = timers and expOn("undo"),
    me = expOn("carrier") and units.friendUnit ~= nil,
    fcUnit = units.friendUnit,
  })
  W:ApplyPings(units)
  return true
end
ns.ApplyOptions = applyOptions

---------------------------------------------------------------------------
-- Bindings: Bindings.xml declares the keys (so they show in the game's key
-- binding screen); here they become clicks on the secure wheel button.
---------------------------------------------------------------------------

local BINDINGS = { { name = "CNC_WHEEL", button = "LeftButton" } }
for name, a in pairs(ns.DIRECT) do
  BINDINGS[#BINDINGS + 1] = { name = name, button = "P" .. a, action = a }
end
table.sort(BINDINGS, function(x, y) return x.name < y.name end)

local lastSignature

local function applyBindings()
  local parts, list = {}, {}
  for _, b in ipairs(BINDINGS) do
    local keys = { GetBindingKey(b.name) }
    for _, key in ipairs(keys) do
      list[#list + 1] = { key = key, button = b.button }
      parts[#parts + 1] = key .. "=" .. b.button
    end
  end
  table.sort(parts)
  local signature = table.concat(parts, ",")
  if signature == lastSignature then return #list end
  lastSignature = signature

  ClearOverrideBindings(W.send)
  for _, item in ipairs(list) do
    SetOverrideBindingClick(W.send, true, item.key, W.BUTTON_NAME, item.button)
  end
  return #list
end

local function runSelfTest(asked)
  W:SelfTest(function(ok, detail, env)
    ns.timersOK = ok
    ns.secureEnv = env
    R:Add("selftest", "secure timers %s (%s)%s; secure code sees UnitIsUnit=%s, UnitExists=%s",
      ok and "OK" or "FAILED", detail, asked and ", /cnc timers" or "", tostring(env.UnitIsUnit), tostring(env.UnitExists))
    if asked then
      out("secure timers %s (%s): hover and undo %s.", ok and "OK" or "FAILED", detail, ok and "possible" or "off")
    elseif not ok then
      ns.Debug("secure timers unavailable: hover and undo stay off.")
    end
    applyOptions()
  end)
end

local function setup()
  if InCombatLockdown() then
    pendingSetup = true
    return
  end
  pendingSetup = false
  local first = not W.built
  W:Build()
  updatePrefix()
  W:SetScale(CnCDB.scale or 1)
  W:SetPings(CnCDB.ping ~= false)
  applyOptions()
  local count = applyBindings()
  if first then
    if count == 0 then
      out("bind a key to \"C&C: wheel\" in Esc > Key Bindings > AddOns.")
    end
    runSelfTest()
  end
end

-- What every release did, for the report.
W.OnClosed = function(result, msg, path)
  if result == "none" then return end
  R:Count(result)
  local extra = ""
  if CnCDB.exp.on then
    local units = carrierUnits()
    local seen = {}
    if units.enemyUnit then seen[#seen + 1] = "enemy " .. units.enemyUnit .. "=" .. tostring(UnitExists(units.enemyUnit)) end
    if units.friendUnit then seen[#seen + 1] = "friend " .. units.friendUnit .. "=" .. tostring(UnitExists(units.friendUnit)) end
    if #seen > 0 then extra = " [units " .. table.concat(seen, ", ") .. "]" end
  end
  -- Rings shifted to stay on screen (or rects not readable), see Wheel.lua.
  local fit = W.send and W.send:GetAttribute("fit")
  if fit and fit ~= "" then extra = extra .. " [fit " .. fit:gsub("^ ", "") .. "]" end
  R:Add("call", "%s %s %s: %s%s%s", callsToBG() and "BG" or "practice", W.map or "?", result, tostring(msg),
    path and path ~= "" and (" (" .. path .. ")") or "", extra)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function help()
  out("hold your wheel key, flick toward an action, then a place, release to send.")
  out("To cancel, release with the cursor in the red ring around the wheel, at any step.")
  out("EFC and FC: release right after the action = ping the carrier, or your target when the game does not show him (only the carriers are pinged). FC: DEF (places), TAKE or CAP. ATTACK released at once in Warsong Gulch = TAKE. Optional steps: side (one big sector) and count (WARN: 0 = clear).")
  out("Warsong Gulch, Arathi Basin and Darkspear Islands each have their wheel, picked when you enter: calls go to /bg. Anywhere else they are whispered to you (practice).")
  out("Arathi Basin: RETAKE, ATTACK, HELP, DEF, WARN, then the base (as on the map, north up), then an optional count.")
  out("Darkspear Islands: same actions as Warsong Gulch, then the base (as on the map, MID = the flag, on top). FC > CAP: the base to bring the flag to.")
  out("/cnc map %s : practice wheel outside battlegrounds", MAP_KEYS)
  out("/cnc scale <0.6-2> : wheel size (default 1)")
  out("/cnc ping : turn the pings sent with calls on or off")
  out("/cnc exp [on|off|hover|undo|carrier] : experimental features")
  out("/cnc carrier enemy|friend <unit> : carrier units for the experimental pings (clear to reset)")
  out("/cnc report : test report summary (full report saved at logout or /reload)")
  out("/cnc status : show mode and bound keys")
  out("/cnc timers : test the secure timers again (experimental hover and undo need them)")
end

local function status()
  local bg = currentBattleground()
  local map = wheelFor(bg)
  out("v%s, %s, %s wheel, calls go to: %s, size %.2f, pings %s", ns.VERSION, bg and BG_NAMES[bg] or "outside battlegrounds",
    ns.MAPS[map].name, callsToBG() and "/bg" or "a whisper to you (practice)", CnCDB.scale or 1, CnCDB.ping == false and "OFF" or "ON")
  out("secure timers: %s", ns.timersOK == nil and "not tested" or (ns.timersOK and "OK" or "FAILED"))
  local list = {}
  for name in pairs(EXP_FEATURES) do list[#list + 1] = name .. (CnCDB.exp[name] and "+" or "-") end
  table.sort(list)
  out("experimental %s: %s; carriers: enemy %s, friend %s", CnCDB.exp.on and "ON" or "OFF", table.concat(list, " "),
    tostring(CnCDB.carriers.enemy), tostring(CnCDB.carriers.friend))
  for _, b in ipairs(BINDINGS) do
    local keys = { GetBindingKey(b.name) }
    local what = b.action and (" (" .. ns.MAPS[W.map or "WSG"].actions[b.action].label .. ")") or ""
    if #keys > 0 then out("  %s%s: %s", _G["BINDING_NAME_" .. b.name], what, table.concat(keys, ", ")) end
  end
end

local function expCommand(arg)
  if InCombatLockdown() then
    out("can't change experimental features in combat.")
    return
  end
  local exp = CnCDB.exp
  if arg == "on" or arg == "off" then
    exp.on = (arg == "on")
  elseif EXP_FEATURES[arg] then
    exp[arg] = not exp[arg]
  elseif arg == "" then
    exp.on = not exp.on
  else
    out("usage: /cnc exp [on|off|hover|undo|carrier]")
    return
  end
  applyOptions()
  R:Add("exp", "experimental %s, hover %s, undo %s, carrier %s", tostring(exp.on), tostring(exp.hover),
    tostring(exp.undo), tostring(exp.carrier))
  out("experimental %s.", exp.on and "ON" or "OFF")
  for name, text in pairs(EXP_FEATURES) do
    out("  %s %s: %s", exp[name] and "[x]" or "[ ]", name, text)
  end
  if exp.on and ns.timersOK == false then
    out("  secure timers failed the self-test: hover and undo stay off.")
  end
end

local function carrierCommand(who, unit)
  if InCombatLockdown() then
    out("can't change carriers in combat.")
    return
  end
  if who == "clear" then
    CnCDB.carriers = {}
  elseif (who == "enemy" or who == "friend") and unit and unit:match("^[%a%d]+$") then
    CnCDB.carriers[who] = unit
  else
    out("usage: /cnc carrier enemy|friend <unit> (for example arena1), or /cnc carrier clear")
    return
  end
  applyOptions()
  R:Add("exp", "carrier units: enemy %s, friend %s", tostring(CnCDB.carriers.enemy), tostring(CnCDB.carriers.friend))
  out("carrier units: enemy %s, friend %s.", tostring(CnCDB.carriers.enemy), tostring(CnCDB.carriers.friend))
end

SLASH_COMMANDANDCONQUER1 = "/cnc"
SlashCmdList.COMMANDANDCONQUER = function(input)
  local cmd, arg, arg2 = (input or ""):lower():match("^%s*(%S*)%s*(%S*)%s*(%S*)")
  if cmd == "scale" then
    local value = tonumber(arg)
    if not value or value < 0.6 or value > 2 then
      out("usage: /cnc scale <0.6-2> (now %.2f)", CnCDB.scale or 1)
      return
    end
    if not W:SetScale(value) then
      out("can't change size in combat.")
      return
    end
    CnCDB.scale = value
    out("wheel size %.2f.", value)
  elseif cmd == "ping" then
    if not W:SetPings(CnCDB.ping == false) then
      out("can't change pings in combat.")
      return
    end
    CnCDB.ping = (CnCDB.ping == false)
    out("pings with calls %s.", CnCDB.ping and "ON" or "OFF")
  elseif cmd == "exp" then
    expCommand(arg)
  elseif cmd == "carrier" then
    carrierCommand(arg, arg2)
  elseif cmd == "report" then
    if arg == "clear" then
      R:Clear()
      out("report cleared.")
      return
    end
    local lines = CnCDB.report and CnCDB.report.lines or {}
    out("report: %d lines, this session: %s.", #lines, R:Summary())
    out("saved at logout or /reload; CnC.cmd puts it on your desktop. /cnc report clear to empty it.")
  elseif cmd == "map" then
    local key = arg:upper()
    if not ns.MAPS[key] then
      out("usage: /cnc map %s (practice wheel outside battlegrounds, now %s)", MAP_KEYS, ns.MAPS[(wheelFor(nil))].name)
      return
    end
    if InCombatLockdown() then
      out("can't change the wheel in combat.")
      return
    end
    CnCDB.practiceMap = key
    if currentBattleground() and callsToBG() then
      out("practice wheel: %s (used outside battlegrounds; here the battleground picks the wheel).", ns.MAPS[key].name)
    else
      updatePrefix(true)
    end
  elseif cmd == "status" then
    status()
  elseif cmd == "timers" then
    if InCombatLockdown() then
      out("out of combat only.")
      return
    end
    out("testing the secure timers (up to 20 s)...")
    runSelfTest(true)
  elseif cmd == "debug" then
    ns.debug = not ns.debug
    out("debug %s.", ns.debug and "ON (prints to chat while the wheel is used)" or "OFF")
  else
    help()
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("UPDATE_BINDINGS")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")

frame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      CnCDB = CnCDB or {}
      CnCDB.test = nil -- old saved toggle (v0.1 to v0.3)
      defaults()
      R:Start()
    end
  elseif event == "PLAYER_LOGIN" then
    setup()
  elseif event == "UPDATE_BINDINGS" then
    if not W.built then return end
    if InCombatLockdown() then pendingSetup = true else applyBindings() end
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    if not W.built then return end
    if InCombatLockdown() then pendingSetup = true else updatePrefix() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if pendingSetup then setup() end
  end
end)
