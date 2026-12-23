-- Wheel content, v0.8 (redesign validated by Dany on 19/11/2026), with the
-- v0.9 changes (Dany's feedback after his games of 2 and 3/12/2026): INC is
-- renamed WARN, EFC also has the flag room, and the CANCEL sectors are gone
-- (a red ring around the wheel cancels instead, see Wheel.lua).
-- v0.9.1 (Dany's evening of tests of the 0.9.0, 07/12/2026):
--   * WARN counts have a 0: "WARN: OUR RAMP clear" (bottom left sector).
--   * Pings only on the carriers (FC and EFC): an order about a place has
--     nobody to ping, the target was a random enemy.
--   * FC opens a ring of 3 first: DEF (places, now with the flag room),
--     TAKE and CAP (emergencies). Center = "FC: escort our carrier".
--   * Their side is written the way regulars do: E before the place
--     ("ERAMP", "EFR"); our side stays "OUR RAMP"; mid stays "MID".
--
-- Everything turns around the two flag carriers, plus very simple orders:
-- the target is pick-up groups, organised teams use Discord.
--
-- Sectors are numbered clockwise from the top.
--
-- Step 1, 5 sectors (pentagon, point up, no empty sector):
--   1 top EFC (their carrier, the most urgent), 2 top right ATTACK,
--   3 bottom right FC (our carrier), 4 bottom left DEF, 5 top left WARN.
--   Attack on the right, defence on the left, urgency on top.
--
-- Step 2, places in a "pyramid" (Dany's view of the map), the same on
-- both sides: the colour says the side, never a word.
--   1 top flag room, 2 top right roof, 3 bottom right ramp,
--   4 bottom mid, 5 bottom left GY, 6 top left tunnel.
--   Blue = our side, red = their side. Mid has no side.
--
-- Optional steps (release = send what is picked so far):
--   side ring: one big sector on top = the same place on the other side.
--   count ring: ALL top, 1 top right, 2 bottom right, 3 bottom, 5 top left;
--               WARN only: 0 bottom left ("clear", v0.9.1), and the top
--               sector changes side instead of ALL (see below).
--   FC ring (v0.9.1): DEF top, TAKE bottom right, CAP bottom left.
-- ATTACK released at once = TAKE (v0.11.2, Warsong Gulch): in his games of
-- 22/12/2026 Dany opened ATTACK, cancelled, then sent FC > TAKE.
-- Cancel: release the key with the cursor in the red ring around the wheel
-- (Wheel.lua), at any step. The center of a ring keeps its default call.
--
-- Messages: short pro abbreviation in capitals first, then a plain English
-- sentence for newcomers, with side and place in capitals (19/11/2026):
--   "EFC: their flag carrier is at OUR RAMP", "DEF: 3 defend OUR FLAG ROOM",
--   "ATTACK: everyone attack EROOF" (their side: E + place, v0.9.1).
--
-- Arathi Basin (v0.10, 20/12/2026): a second wheel, ns.MAPS.AB, picked
-- by the battleground (Core.lua). See the AB section below.
-- Darkspear Islands (v0.11, 23/12/2026): a third wheel, ns.MAPS.DI, and the
-- game's own map icons for the bases. See the DI section below.
--
-- This file is plain data plus pure functions: the add-on reads it, the
-- offline simulation and the website run the very same file.

local _, ns = ...

ns.VERSION = "0.11.3"

-- Ring indices (see RINGS in Wheel.lua).
ns.RING_ACTIONS = 1
ns.RING_PLACES = 2
ns.RING_SIDE = 3
ns.RING_COUNT = 4
ns.RING_COUNT2 = 5 -- count ring opened after a side change (WARN)
ns.RING_FC = 6     -- FC: DEF, TAKE, CAP (v0.9.1)
ns.RING_BASES = 7  -- 5 places in a pentagon: Arathi Basin (v0.10), Darkspear Islands (v0.11)

ns.OURS, ns.THEIRS, ns.NEUTRAL = "ours", "theirs", "neutral"

-- name: our side ("OUR RAMP"); ename: their side, the regulars' jargon
-- ("ERAMP", decision 07/12/2026).
ns.PLACES = {
  { key = "FR", label = "FR", icon = "fr", name = "FLAG ROOM", ename = "EFR" },
  { key = "ROOF", label = "ROOF", icon = "roof", name = "ROOF", ename = "EROOF" },
  { key = "RAMP", label = "RAMP", icon = "ramp", name = "RAMP", ename = "ERAMP" },
  { key = "MID", label = "MID", icon = "mid", name = "MID", neutral = true },
  { key = "GY", label = "GY", icon = "gy", name = "GRAVEYARD", ename = "EGY" },
  { key = "TUN", label = "TUN", icon = "tunnel", name = "TUNNEL", ename = "ETUNNEL" },
}

-- Count ring, by sector. key is also the label. zero: WARN only
-- ("nobody there", 07/12/2026), in the sector CANCEL left empty.
ns.COUNTS = {
  [1] = { key = "ALL", n = "all" },
  [2] = { key = "1", n = 1 },
  [3] = { key = "2", n = 2 },
  [4] = { key = "3", n = 3 },
  [5] = { key = "0", n = 0, zero = true },
  [6] = { key = "5", n = 5 },
}

-- Ping kinds, turned into "/ping" lines by ns.PingLine. Sent in the same
-- secure macro as the message ("/ping [@unit]" tested OK in a BG, 17/11).
-- Only the carriers are pinged (decision 07/12/2026): WARN, DEF and ATTACK
-- name a place, and the target was a random enemy, often far from it.
--   enemy:  their carrier, or the target if hostile
--   friend: our carrier, or the target if friendly
--   me:     yourself (only when you are the carrier)
-- The game shows the flag carriers as arena1 and arena2, in no fixed order
-- (seen in Warsong Gulch and in the Darkspear Islands, 23/12/2026): the macro
-- takes the hostile one or the friendly one (v0.11.3).
ns.CARRIER_UNITS = { "arena1", "arena2" }
ns.PING_EFC = { kind = "attack", who = "enemy", carrier = true, mark = true }
ns.PING_FC = { kind = "assist", who = "friend", carrier = true }
ns.PING_ME = { kind = "assist", who = "me" }

-- "OUR RAMP", "ERAMP" (their side), "MID".
local function where(place, side)
  if place.neutral then return place.name end
  if side == ns.OURS then return "OUR " .. place.name end
  return place.ename
end

local function other(side)
  if side == ns.OURS then return ns.THEIRS end
  return ns.OURS
end

local function sideOf(place, side)
  if place.neutral then return ns.NEUTRAL end
  return side
end

-- Players asked for (DEF, ATTACK): "DEF: 3 defend OUR FLAG ROOM".
local function playersMessage(abbr, verb, count, at)
  if count.n == "all" then
    return abbr .. ": everyone " .. verb .. " " .. at
  end
  return abbr .. ": " .. count.n .. " " .. verb .. " " .. at
end

-- Enemies seen (WARN, ex INC): "WARN: 3 enemies coming at OUR TUNNEL",
-- "WARN: 2 enemies at ETUNNEL", "WARN: OUR RAMP clear".
local function enemiesMessage(count, side, at)
  local verb = (side == ns.THEIRS) and " at " or " coming at "
  if not count then return "WARN: enemies" .. verb .. at end
  if count.n == 0 then return "WARN: " .. at .. " clear" end
  if count.n == "all" then return "WARN: all enemies" .. verb .. at end
  if count.n == 1 then return "WARN: 1 enemy" .. verb .. at end
  return "WARN: " .. count.n .. " enemies" .. verb .. at
end

ns.TAKE_MSG = "TAKE: emergency, take their flag now"

ns.ACTIONS = {
  {
    key = "EFC", label = "EFC", icon = "efc", ping = ns.PING_EFC,
    side = ns.OURS,          -- blue first: that's where we can catch him
    optional = true,         -- release after step 1 = ping their carrier
    msg = "EFC: attack their flag carrier",
    -- Flag room added in v0.9: blue = he just took our flag, red = he waits
    -- in their flag room for his flag to come home.
    placeMsg = function(at) return "EFC: their flag carrier is at " .. at end,
    flip = true,
  },
  {
    key = "ATTACK", label = "ATTACK", icon = "attack",
    side = ns.THEIRS,
    optional = true,         -- release after step 1 = TAKE, same as FC > TAKE
    msg = ns.TAKE_MSG, centerIcon = "take",
    placeMsg = function(at) return "ATTACK: attack " .. at end,
    countMsg = function(count, at) return playersMessage("ATTACK", "attack", count, at) end,
  },
  {
    key = "FC", label = "FC", icon = "flag", ping = ns.PING_FC,
    side = ns.THEIRS,        -- red first: he needs help to get out
    optional = true,         -- release after step 1 = ping our carrier
    msg = "FC: escort our carrier",
    meMsg = "FC: I have their flag, escort me",
    -- v0.9.1: a ring of 3 first (RING_FC). DEF opens the places (all six,
    -- the flag room too: CAP left that ring); released at once, DEF is the
    -- same as the center: escort our carrier, with the ping. TAKE and CAP
    -- are emergencies, said by anyone: no ping.
    choices = {
      [1] = { key = "DEF", label = "DEF", icon = "def", places = true },
      [2] = { key = "TAKE", label = "TAKE", icon = "take", msg = ns.TAKE_MSG },
      [3] = { key = "CAP", label = "CAP", icon = "cap", msg = "CAP: emergency, our flag is home, cap now" },
    },
    placeMsg = function(at) return "FC: escort our carrier, " .. at end,
    mePlaceMsg = function(at) return "FC: I have their flag, escort me, " .. at end,
    flip = true,
  },
  {
    key = "DEF", label = "DEF", icon = "def",
    side = ns.OURS,
    placeMsg = function(at) return "DEF: defend " .. at end,
    countMsg = function(count, at) return playersMessage("DEF", "defend", count, at) end,
  },
  {
    -- WARN (renamed from INC on 04/12/2026): enemies coming, or seen when
    -- scouting. Same behaviour, same war horn icon.
    key = "WARN", label = "WARN", icon = "inc",
    side = ns.OURS,          -- quick alert at home; red = scouting their side
    placeMsg = function(at, side) return enemiesMessage(nil, side, at) end,
    countMsg = function(count, at, side) return enemiesMessage(count, side, at) end,
    flipInCounts = true,     -- the count ring's top sector changes side
    zero = true,             -- 0 in the count ring: "WARN: OUR RAMP clear"
  },
}

---------------------------------------------------------------------------
-- Arathi Basin (v0.10, from docs/recherche-arathi.md, 20/12/2026)
--
-- No flag to carry: no EFC, FC, CAP, no side (a base changes hands during
-- the game, so its icon stays white and the message names it alone).
-- Same muscle memory as Warsong Gulch: ATTACK top right, DEF bottom left,
-- WARN top left (with its 0 = "clear"), so direct keys 2, 4 and 5 do the
-- same thing on both maps. Urgency on top: RETAKE.
--   1 top RETAKE (they are capping it), 2 top right ATTACK,
--   3 bottom right HELP (fight at a base, come), 4 bottom left DEF,
--   5 top left WARN.
-- Step 2, the 5 bases where they are on the map (north up, for both
-- factions, like the minimap): BS top (the center is the dead zone),
-- GM top right (NE), FARM bottom right (SE), LM bottom left (SW),
-- ST top left (NW). Then the count ring, as in Warsong Gulch.
---------------------------------------------------------------------------

ns.AB_PLACES = {
  { key = "BS", label = "BS", icon = "bs", name = "BLACKSMITH", neutral = true },
  { key = "GM", label = "GM", icon = "gm", name = "GOLD MINE", neutral = true },
  { key = "FARM", label = "FARM", icon = "farm", name = "FARM", neutral = true },
  { key = "LM", label = "LM", icon = "lm", name = "LUMBER MILL", neutral = true },
  { key = "ST", label = "ST", icon = "st", name = "STABLES", neutral = true },
}

ns.AB_ACTIONS = {
  {
    key = "RETAKE", label = "RETAKE", icon = "retake",
    side = ns.NEUTRAL,
    placeMsg = function(at) return "RETAKE: they are capping " .. at .. ", retake it now" end,
    countMsg = function(count, at) return playersMessage("RETAKE", "retake", count, at) .. " now" end,
  },
  {
    key = "ATTACK", label = "ATTACK", icon = "attack",
    side = ns.NEUTRAL,
    placeMsg = function(at) return "ATTACK: go take " .. at end,
    countMsg = function(count, at) return playersMessage("ATTACK", "go take", count, at) end,
  },
  {
    key = "HELP", label = "HELP", icon = "zerg",
    side = ns.NEUTRAL,
    placeMsg = function(at) return "HELP: fighting at " .. at .. ", need help" end,
    countMsg = function(count, at)
      if count.n == "all" then return "HELP: everyone come to " .. at end
      return "HELP: need " .. count.n .. " more at " .. at
    end,
  },
  {
    key = "DEF", label = "DEF", icon = "def",
    side = ns.NEUTRAL,
    placeMsg = function(at) return "DEF: defend " .. at end,
    countMsg = function(count, at) return playersMessage("DEF", "defend", count, at) end,
  },
  {
    key = "WARN", label = "WARN", icon = "inc",
    side = ns.NEUTRAL,
    placeMsg = function(at, side) return enemiesMessage(nil, side, at) end,
    countMsg = function(count, at, side) return enemiesMessage(count, side, at) end,
    zero = true,             -- 0 in the count ring: "WARN: BLACKSMITH clear"
  },
}

---------------------------------------------------------------------------
-- Darkspear Islands (v0.11, from docs/recherche-sombrelances.md, 23/12/2026)
--
-- 15 v 15, 4 bases to hold plus one neutral flag in the middle, to bring to
-- a base your team holds: carriers as in Warsong Gulch, bases as in Arathi.
-- Step 1 is therefore exactly Warsong Gulch's: EFC, ATTACK, FC, DEF, WARN.
-- No side, like Arathi: a base changes hands.
-- Step 2, 5 places where they are on the map (north up): MID (the flag) on
-- top, like Arathi's Blacksmith, then TOWER top right (NE), RUINS bottom
-- right (SE), CAMP bottom left (SW), COVE top left (NW).
-- FC opens the ring of 3, with what this battleground changes:
--   DEF   escort our carrier, then where he is;
--   TAKE  the flag is free in the middle, take it;
--   CAP   where our carrier must bring it (never the middle).
---------------------------------------------------------------------------

ns.DI_PLACES = {
  { key = "MID", label = "MID", icon = "mid", name = "MID", neutral = true, middle = true },
  { key = "TOWER", label = "TOWER", icon = "tower", name = "ABANDONED TOWER", neutral = true },
  { key = "RUINS", label = "RUINS", icon = "ruins", name = "RUINS", neutral = true },
  { key = "CAMP", label = "CAMP", icon = "camp", name = "CAMP", neutral = true },
  { key = "COVE", label = "COVE", icon = "cove", name = "SHIPWRECK COVE", neutral = true },
}

ns.DI_ACTIONS = {
  {
    key = "EFC", label = "EFC", icon = "efc", ping = ns.PING_EFC,
    side = ns.NEUTRAL,
    optional = true,
    msg = "EFC: attack their flag carrier",
    placeMsg = function(at) return "EFC: their flag carrier is at " .. at end,
  },
  {
    key = "ATTACK", label = "ATTACK", icon = "attack",
    side = ns.NEUTRAL,
    placeMsg = function(at) return "ATTACK: go take " .. at end,
    countMsg = function(count, at) return playersMessage("ATTACK", "go take", count, at) end,
  },
  {
    key = "FC", label = "FC", icon = "flag", ping = ns.PING_FC,
    side = ns.NEUTRAL,
    optional = true,
    msg = "FC: escort our carrier",
    meMsg = "FC: I have the flag, escort me",
    choices = {
      [1] = { key = "DEF", label = "DEF", icon = "def", places = true },
      [2] = { key = "TAKE", label = "TAKE", icon = "take", msg = "TAKE: the flag is free, take it now" },
      [3] = { key = "CAP", label = "CAP", icon = "cap", msg = "CAP: bring the flag to one of our bases", places = true,
        noMiddle = true, noPing = true,
        placeMsg = function(at) return "CAP: bring the flag to " .. at end },
    },
    placeMsg = function(at) return "FC: escort our carrier, " .. at end,
    mePlaceMsg = function(at) return "FC: I have the flag, escort me, " .. at end,
  },
  {
    key = "DEF", label = "DEF", icon = "def",
    side = ns.NEUTRAL,
    placeMsg = function(at) return "DEF: defend " .. at end,
    countMsg = function(count, at) return playersMessage("DEF", "defend", count, at) end,
  },
  {
    key = "WARN", label = "WARN", icon = "inc",
    side = ns.NEUTRAL,
    placeMsg = function(at, side) return enemiesMessage(nil, side, at) end,
    countMsg = function(count, at, side) return enemiesMessage(count, side, at) end,
    zero = true,             -- 0 in the count ring: "WARN: CAMP clear"
  },
}

-- The wheels, by battleground key (Core.lua picks one).
ns.MAPS = {
  WSG = { key = "WSG", name = "Warsong Gulch", actions = ns.ACTIONS, places = ns.PLACES, ringPlaces = ns.RING_PLACES },
  AB = { key = "AB", name = "Arathi Basin", actions = ns.AB_ACTIONS, places = ns.AB_PLACES, ringPlaces = ns.RING_BASES },
  DI = { key = "DI", name = "Darkspear Islands", actions = ns.DI_ACTIONS, places = ns.DI_PLACES, ringPlaces = ns.RING_BASES },
}
ns.MAP_ORDER = { "WSG", "AB", "DI" }

-- Direct bindings (skip step 1), by position on the pentagon so the same
-- keys work in every battleground (decision 23/11, done in v0.9).
-- Binding name -> action index (= sector of step 1).
ns.DIRECT = { CNC_1 = 1, CNC_2 = 2, CNC_3 = 3, CNC_4 = 4, CNC_5 = 5 }
ns.DIRECT_NAMES = { "1 top", "2 top right", "3 bottom right", "4 bottom left", "5 top left" }

ns.UNDO_MSG = "Ignore my last call"

---------------------------------------------------------------------------
-- Tree
---------------------------------------------------------------------------

-- Builds every path of the wheel. A path is "a-b-c..." (sector indices).
--   msgs[path]   message sent when released there (nil: nothing sent)
--   nexts[path]  ring opened after picking path
--   pings[path]  ping spec (see ns.PingLine)
--   meMsgs[path] message when you carry their flag (experimental)
--   views[base]  what a ring shows when it opens after base:
--                { ring = r, center = node, nodes = { [i] = node } }
--                node = { key, label, icon, side, big }
--   paths[path]  { action = a, choice, place = p, side = s, count = c, flipped, noPing }
-- mapKey: a key of ns.MAPS (Warsong Gulch when left out).
function ns.BuildTree(mapKey)
  local map = ns.MAPS[mapKey or "WSG"]
  local msgs, nexts, pings, meMsgs, views, paths = {}, {}, {}, {}, {}, {}

  local actionsView = { ring = ns.RING_ACTIONS, nodes = {} }
  views[""] = actionsView

  local function placeNode(place, side, big)
    return { key = place.key, label = place.label, icon = place.icon, side = sideOf(place, side), big = big }
  end

  -- Count ring after path p (place picked on side), messages for each count.
  local function addCounts(p, ring, action, place, side, withFlip)
    local view = { ring = ring, nodes = {}, center = placeNode(place, side) }
    views[p] = view
    nexts[p] = ring
    local at = where(place, side)
    for slot, count in pairs(ns.COUNTS) do
      if not (withFlip and slot == 1) and (action.zero or not count.zero) then
        local path = p .. "-" .. slot
        view.nodes[slot] = { key = count.key, label = count.key, count = true }
        msgs[path] = action.countMsg(count, at, side)
        paths[path] = { action = paths[p].action, place = place.key, side = sideOf(place, side), count = count.key, flipped = paths[p].flipped }
      end
    end
  end

  -- Places ring after path base (an action, or FC > DEF), and what follows.
  -- choice: the sector of the FC ring that opened it, when it has its own
  -- sentence (placeMsg) or leaves the middle out (noMiddle), as DI's CAP.
  local function addPlaces(base, action, choice)
    local placeMsg = choice and choice.placeMsg or action.placeMsg
    local mePlaceMsg = not (choice and choice.placeMsg) and action.mePlaceMsg or nil
    local noPing = choice and choice.noPing
    nexts[base] = map.ringPlaces
    local placesView = { ring = map.ringPlaces, nodes = {},
      center = { key = action.key, icon = (choice and choice.msg) and choice.icon or action.centerIcon or action.icon } }
    views[base] = placesView

    for slot, place in ipairs(map.places) do
      if not (choice and choice.noMiddle and place.middle) then
        local p = base .. "-" .. slot
        local side = action.side
        local at = where(place, side)
        placesView.nodes[slot] = placeNode(place, side)
        msgs[p] = placeMsg(at, side)
        if mePlaceMsg then meMsgs[p] = mePlaceMsg(at) end
        paths[p] = { action = action.key, choice = paths[base].choice, place = place.key, side = sideOf(place, side), noPing = noPing }

        if action.flip and not place.neutral then
          -- Side ring: one big sector, the same place on the other side.
          local flipSide = other(side)
          local fp = p .. "-1"
          nexts[p] = ns.RING_SIDE
          views[p] = { ring = ns.RING_SIDE, center = placeNode(place, side),
            nodes = { [1] = placeNode(place, flipSide, true) } }
          views[p].nodes[1].key = "FLIP"
          msgs[fp] = placeMsg(where(place, flipSide), flipSide)
          if mePlaceMsg then meMsgs[fp] = mePlaceMsg(where(place, flipSide)) end
          paths[fp] = { action = action.key, choice = paths[base].choice, place = place.key, side = flipSide, flipped = true }
        elseif action.countMsg then
          local withFlip = action.flipInCounts and not place.neutral
          addCounts(p, ns.RING_COUNT, action, place, side, withFlip)
          if withFlip then
            local flipSide = other(side)
            local fp = p .. "-1"
            local node = placeNode(place, flipSide)
            node.key = "FLIP"
            views[p].nodes[1] = node
            msgs[fp] = placeMsg(where(place, flipSide), flipSide)
            paths[fp] = { action = action.key, place = place.key, side = flipSide, flipped = true }
            addCounts(fp, ns.RING_COUNT2, action, place, flipSide, false)
          end
        end
      end
    end
  end

  for a, action in ipairs(map.actions) do
    local ap = "" .. a
    actionsView.nodes[a] = { key = action.key, label = action.label, icon = action.icon }
    paths[ap] = { action = action.key }
    if action.optional then
      msgs[ap] = action.msg
      meMsgs[ap] = action.meMsg
    end

    if action.choices then
      -- FC (v0.9.1): DEF, TAKE, CAP first; DEF then opens the places.
      nexts[ap] = ns.RING_FC
      local choicesView = { ring = ns.RING_FC, nodes = {}, center = { key = action.key, icon = action.icon } }
      views[ap] = choicesView
      for slot, choice in pairs(action.choices) do
        local cp = ap .. "-" .. slot
        choicesView.nodes[slot] = { key = choice.key, label = choice.label, icon = choice.icon }
        if choice.places then
          msgs[cp] = choice.msg or action.msg
          if not choice.msg then meMsgs[cp] = action.meMsg end
          paths[cp] = { action = action.key, choice = choice.key, noPing = choice.noPing }
          addPlaces(cp, action, choice)
        else
          msgs[cp] = choice.msg
          paths[cp] = { action = action.key, choice = choice.key, noPing = true }
        end
      end
    else
      addPlaces(ap, action)
    end
  end

  -- Pings: the action's (only the carriers have one), except the
  -- emergencies said by anyone (TAKE, CAP).
  for path in pairs(msgs) do
    local a = tonumber(path:match("^(%d+)"))
    if not paths[path].noPing then pings[path] = map.actions[a].ping end
  end
  return { map = map.key, msgs = msgs, nexts = nexts, pings = pings, meMsgs = meMsgs, views = views, paths = paths }
end

-- "/ping" (and skull mark) lines for a ping spec. opts:
--   enemyUnit, friendUnit  carrier units set by hand (experimental)
-- Macro conditions skip the line when no unit fits, and fall back from the
-- carrier to the target ("[@a] x; [@b] x").
function ns.PingLine(spec, opts)
  if not spec then return nil end
  opts = opts or {}
  if spec.who == "me" then
    return "/ping [@player] " .. spec.kind
  end
  local cond = (spec.who == "friend") and "help" or "harm"
  local target = "[@target," .. cond .. ",nodead] " .. spec.kind
  local unit = spec.carrier and ((spec.who == "friend") and opts.friendUnit or opts.enemyUnit)
  if not unit then
    local line = "/ping "
    if spec.carrier then
      for _, carrier in ipairs(ns.CARRIER_UNITS) do
        line = line .. "[@" .. carrier .. "," .. cond .. ",nodead] " .. spec.kind .. "; "
      end
    end
    return line .. target
  end
  local line = "/ping [@" .. unit .. ",exists,nodead] " .. spec.kind .. "; " .. target
  if spec.mark then
    line = line .. "\n/tm [@" .. unit .. ",exists,nodead] 8"
  end
  return line
end

-- Path from wheel keys, for situations and tests:
-- ns.PathFromKeys(tree, "WARN > RAMP > FLIP > 3") -> "5-3-1-4"
function ns.PathFromKeys(tree, text)
  local base, path = "", nil
  for token in text:gmatch("[^>%s]+") do
    local view = tree.views[base]
    if not view then return nil, "nothing to pick after " .. tostring(path) end
    local found
    for i, node in pairs(view.nodes) do
      if node.key == token:upper() then found = i end
    end
    if not found then return nil, "no \"" .. token .. "\" on that ring" end
    path = (base == "") and ("" .. found) or (base .. "-" .. found)
    base = path
  end
  if not path or not tree.msgs[path] then return nil, "this path sends nothing" end
  return path
end

ns.MEDIA = "Interface\\AddOns\\CommandAndConquer\\Media\\"

-- The wheel's icons (v0.11, asked by Dany on 23/12/2026): the game's own
-- spell and achievement icons, read from the game by file number. Nothing is
-- copied into the add-on. Numbers and names from the Forever client
-- (ManifestInterfaceData, build 1.60.1.71619, wago.tools), Interface\\Icons.
-- The website reads this table too: keep one "name = number" per line.
ns.ICONS = {
  -- actions
  efc = 236358,     -- Achievement_BG_kill_flag_carrier
  attack = 132147,  -- Ability_DualWield
  flag = 236350,    -- Achievement_BG_captureflag_WSG
  def = 236346,     -- Achievement_BG_AB_defendflags
  inc = 237377,     -- INV_Misc_Horn_04
  retake = 236372,  -- Achievement_BG_returnXflags_def_WSG
  zerg = 134149,    -- INV_Misc_GroupNeedMore
  take = 236397,    -- Achievement_BG_winWSG_3-0
  cap = 236362,     -- Achievement_BG_KillFlagCarriers_grabFlag_CapIt
  -- Warsong Gulch
  fr = 236373,      -- Achievement_BG_takeXflags_AB
  roof = 1008132,   -- 6OR_Garrison_Roof
  ramp = 236761,    -- Achievement_Zone_ElwynnForest
  mid = 236396,     -- Achievement_BG_winWSG
  gy = 236399,      -- Achievement_BG_Xkills_AVgraveyard
  tunnel = 6025441, -- UI_Delves (a cave entrance)
  -- Arathi Basin
  bs = 136241,      -- Trade_BlackSmithing
  gm = 134571,      -- INV_Ore_Gold_01
  farm = 975737,    -- Garrison_Building_Barn
  lm = 975739,      -- Garrison_Building_Lumbermill
  st = 975744,      -- Garrison_Building_Stables
  -- Darkspear Islands
  tower = 236394,   -- Achievement_BG_winSOA
  ruins = 236714,   -- Achievement_Zone_Azshara_01
  camp = 135805,    -- Spell_Fire_Fire
  cove = 1686581,   -- INV_Misc_Anchor
}
