-- Reads the file the player sends (CommandAndConquer-rapport.txt, made by
-- tools/CnC.cmd, or one SavedVariables file) and answers the questions of
-- probe/CnCProbe/Tests.lua.
--
--   lua5.1 tools/probe_report.lua rapport.txt > docs/PROBE_RESULTS.md
--   lua5.1 tools/probe_report.lua rapport.txt --clips     (also writes tools/clips/)
--   lua5.1 tools/probe_report.lua rapport.txt --journal   (the add-on's last lines too)
--
-- The file holds no player name and no chat text (the probe never stores
-- any), so the results can be committed. The report file itself cannot, nor
-- the journal: its times say when the player plays.
local Report = {}

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------

-- { CnCDB = { ... }, CnCProbeDB = { ... } }: one table per account.
function Report.Parse(text)
  local out = { CnCDB = {}, CnCProbeDB = {} }
  local parts = {}
  text = text:gsub("^\239\187\191", ""):gsub("\r\n", "\n")
  if text:find("^%-%-@@ ") then
    for part in ("\n" .. text):gsub("\n%-%-@@ ", "\1"):gmatch("\1([^\1]*)") do parts[#parts + 1] = part:match("^[^\n]*\n(.*)$") end
  else
    parts[1] = text
  end
  for _, part in ipairs(parts) do
    -- Data only: a saved file has nothing to call.
    local env = {}
    local chunk = assert(loadstring(part, "=report"))
    setfenv(chunk, env)
    chunk()
    for name, list in pairs(out) do
      if type(env[name]) == "table" then list[#list + 1] = env[name] end
    end
  end
  assert(#out.CnCProbeDB + #out.CnCDB > 0, "no data of Command & Conquer in this file")
  return out
end

function Report.Serialize(value, indent)
  if type(value) == "string" then return (("%q"):format(value):gsub("\n", "n"):gsub("\r", "\\r")) end
  if type(value) ~= "table" then return tostring(value) end
  indent = indent or ""
  local keys, parts = {}, {}
  for key in pairs(value) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
  end)
  for _, key in ipairs(keys) do
    parts[#parts + 1] = ("%s  [%s] = %s,\n"):format(indent, Report.Serialize(key), Report.Serialize(value[key], indent .. "  "))
  end
  return "{\n" .. table.concat(parts) .. indent .. "}"
end

---------------------------------------------------------------------------
-- Answers
---------------------------------------------------------------------------

local function verdict(yes, total)
  if total == 0 then return "NOT SEEN" end
  if yes == total then return "YES" end
  return yes == 0 and "NO" or "MIXED"
end

-- YES/NO over the rows where `test` gives an opinion (not nil).
local function sorted(counts)
  local keys = {}
  for key in pairs(counts) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b) if counts[a] == counts[b] then return a < b end return counts[a] > counts[b] end)
  return keys
end

local function rate(label, test)
  return function(rows)
    local yes, total = 0, 0
    for _, row in ipairs(rows) do
      local answer = test(row.data or {}, row)
      if answer ~= nil then total = total + 1 end
      if answer then yes = yes + 1 end
    end
    return verdict(yes, total), total == 0 and "" or ("%s: %d of %d"):format(label, yes, total)
  end
end

-- Different values of something, in the order they came.
local function list(describe)
  return function(rows)
    local seen, out, good = {}, {}, 0
    for _, row in ipairs(rows) do
      if row.ok then good = good + 1 end
      local text = describe(row.data or {})
      if text and not seen[text] then seen[text] = true; out[#out + 1] = text end
    end
    return verdict(good, #rows), table.concat(out, "; ")
  end
end

local function first(result)
  if type(result) ~= "table" then return tostring(result) end
  return result.missing and "function missing" or result.err and "error" or tostring(result[1])
end

local function calls(bg)
  return function(rows)
    local count, total, delay, timed = { ours = 0, hidden = 0, nothing = 0 }, 0, 0, 0
    for _, row in ipairs(rows) do
      if row.data.bg == bg then
        total, count[row.data.seen] = total + 1, count[row.data.seen] + 1
        if row.data.delay then delay, timed = delay + row.data.delay, timed + 1 end
      end
    end
    return verdict(total - count.nothing, total), total == 0 and "" or
      ("%d calls: %d read back, %d followed by a hidden line (maybe not ours), %d never seen, %.1f s on average"):format(total, count.ours,
        count.hidden, count.nothing, timed > 0 and delay / timed or 0)
  end
end

local QUESTIONS = {
  { "B01", "Battleground recognised, right wheel", list(function(d)
    return ("%s by %s, wheel %s (%s, map %s)"):format(d.bg == "OTHER" and "Unknown" or tostring(d.bg), tostring(d.how), tostring(d.wheel),
      tostring(d.seen), tostring(d.uiMap)) end) },
  { "B02", "Calls reach /bg", calls(true) },
  { "B02", "Practice calls reach the player", calls(false) },
  { "B03", "Pings accepted, carrier shown", rate("no error", function(d, row) if not d.arena1 and not d.arena2 then return nil end return row.ok end) },
  { "B03", "Pings accepted, no carrier shown", rate("no error", function(d, row) if d.arena1 or d.arena2 then return nil end return row.ok end) },
  { "B03", "Who is pinged", function(rows)
    local count, good, total = {}, 0, 0
    for _, row in ipairs(rows) do
      local d = row.data
      if d.bg and d.unit then
        local onCarrier = tostring(d.unit):find("^arena") ~= nil
        local name = (onCarrier and "the carrier" or d.unit == "target" and "the target" or tostring(d.unit))
          .. (d.error and ", refused: " .. tostring(d.error) or d.chat and ", seen in the chat" or "")
        count[name] = (count[name] or 0) + 1
        -- The target or nobody: the game showed no carrier of that side.
        if onCarrier then total = total + 1 end
        if onCarrier and row.ok then good = good + 1 end
      end
    end
    local parts = {}
    for i, name in ipairs(sorted(count)) do parts[i] = name .. ": " .. count[name] end
    return verdict(good, total), table.concat(parts, "; ") end },
  { "B04", "Carriers are units", list(function(d)
    return (d.unit and d.unit .. ": " or "") .. ("friend %s, me %s, name %s, class %s, health %s"):format(first(d.friend), first(d.me), tostring(d.name), tostring(d.class), tostring(d.health)) end) },
  { "B05", "State of the bases readable", list(function(d)
    return d.poi and ("%s (%s) at %s: %s"):format(tostring(d.name), tostring(d.poi), tostring(d.at), tostring(d.texture)) or "list of bases: " .. tostring(d.ids) end) },
  { "B06", "Position of the flag readable", list(function(d) return ("map %s, flag %s: %s"):format(tostring(d.map), tostring(d.flag), tostring(d.position)) end) },
  { "B07", "Own position readable", list(function(d) return ("map %s: %s"):format(tostring(d.map), tostring(d.position)) end) },
  { "B08", "What the game restricts", function(rows)
    local _, detail = list(function(d)
      return ("%s: %s, chat locked %s"):format(d.bg and "battleground" or "outside", d.active == "" and "nothing" or d.active, first(d.chat)) end)(rows)
    return #rows == 0 and "NOT SEEN" or "SEEN", detail end },
  { "B09", "Every icon of the wheel exists", list(function(d) return #d.missing == 0 and d.count .. " icons" or "missing: " .. table.concat(d.missing, ", ") end) },
  { "B10", "Secure timers (hover, undo)", list(function(d)
    return ("UnitIsUnit %s, UnitExists %s"):format(tostring(d.UnitIsUnit), tostring(d.UnitExists)) end) },
  { "B11", "Every event exists, camera freed by the wheel", list(function(d)
    return ("missing events: %s, camera functions: %s"):format(#d.missing > 0 and table.concat(d.missing, ", ") or "none", tostring(d.camera)) end) },
  { "B12", "Wheel key bound", list(function(d)
    return ("screen %.0f x %.0f, wheel size %s, pings %s, experimental %s"):format(d.screen[1], d.screen[2], tostring(d.scale), tostring(d.pings),
      tostring(d.experimental)) end) },
}

-- Rows of the latest version that saw the situation: an older one may have had
-- a bug since fixed. The detail names it when it is not the current one.
function Report.Answers(db)
  local versions, rows, out = {}, {}, {} -- rows[version][test], in the order of the file
  for _, row in ipairs(db.results or {}) do
    if not rows[row.v] then rows[row.v] = {}; versions[#versions + 1] = row.v end
    rows[row.v][row.test] = rows[row.v][row.test] or {}
    table.insert(rows[row.v][row.test], row)
  end
  for _, q in ipairs(QUESTIONS) do
    local answer, detail = "NOT SEEN", ""
    for i = #versions, 1, -1 do
      answer, detail = q[3](rows[versions[i]][q[1]] or {})
      if answer ~= "NOT SEEN" then
        -- client/probe/add-on
        if versions[i] ~= db.asked then detail = detail .. " [with " .. versions[i]:gsub("/", ", probe ", 1):gsub("/", ", add-on ", 1) .. "]" end
        break
      end
    end
    out[#out + 1] = { q[1], q[2], answer, (detail:gsub("|", "/")) }
  end
  return out
end

-- "3-2" on the Arathi wheel: "RETAKE > BS".
local labels
local function pathName(map, path)
  if not labels then
    local ns = {}
    assert(loadfile("CommandAndConquer/Data.lua"))("CommandAndConquer", ns)
    labels = ns.MAPS
  end
  local def = labels[map]
  if not def then return path end
  local action, rest = path:match("^(%d+)(.*)$")
  local a = def.actions[tonumber(action)]
  return (a and a.label or action) .. (rest or "")
end

function Report.Usage(db, lines)
  for _, map in ipairs({ "WSG", "AB", "DI" }) do
    local u = (db.usage or {})[map]
    if u then
      local results, paths, sent = {}, {}, 0
      for _, key in ipairs(sorted(u.results)) do
        results[#results + 1] = key .. " " .. u.results[key]
        if key:find("^sent") then sent = sent + u.results[key] end
      end
      for i, path in ipairs(sorted(u.paths)) do
        if i <= 12 then paths[#paths + 1] = pathName(map, path) .. " " .. u.paths[path] end
      end
      lines[#lines + 1] = ("- **%s**: %s; %.1f s per call; most used: %s"):format(map, table.concat(results, ", "),
        sent > 0 and u.seconds / sent or 0, table.concat(paths, ", "))
    end
  end
end

-- What the add-on's own journal tells (Report.lua): games, calls, and what
-- is sent right after a cancel, which was the call wanted.
function Report.Journal(lines)
  local maps, inside, last, order = {}, nil, nil, {}
  local function of(name)
    if not maps[name] then
      maps[name] = { games = 0, sent = 0, cancel = 0, calls = {}, after = {} }
      order[#order + 1] = name
    end
    return maps[name]
  end
  for _, line in ipairs(lines) do
    local h, m, sec, tag, text = line:match("^(%d+):(%d+):(%d+) %[(%w+)%] (.*)$")
    local at = h and h * 3600 + m * 60 + sec
    if tag == "zone" then
      local name = text:match("^entered a battleground: (.-) %(") or text:find("^entered") and "Unknown (before 0.9.2)"
      -- Entered again without leaving: a /reload.
      if name and inside ~= name then of(name).games = of(name).games + 1 end
      inside, last = name, nil
    elseif tag == "call" and inside then
      local result, msg = text:match("^%S+ ?%u*%s+(%l+): ?(.*)$")
      local path = msg and msg:match("%(([%d%-]+)%)")
      msg = msg and msg:gsub("%s*%([%d%-]+%).*$", "")
      local map = of(inside)
      if result == "cancel" then
        map.cancel = map.cancel + 1
        last = { at = at, path = path or "nothing" }
      elseif result == "sent" then
        map.sent = map.sent + 1
        map.calls[msg] = (map.calls[msg] or 0) + 1
        if last and (at - last.at) % 86400 <= 10 then
          local pair = last.path .. " then " .. msg
          map.after[pair] = (map.after[pair] or 0) + 1
        end
        last = nil
      end
    end
  end
  local out = {}
  for _, name in ipairs(order) do
    local map = maps[name]
    out[#out + 1] = ("- **%s**: %d games, %d calls, %d cancelled"):format(name, map.games, map.sent, map.cancel)
    local function top(label, counts, limit)
      local parts = {}
      for i, key in ipairs(sorted(counts)) do if i <= limit then parts[i] = key .. " (" .. counts[key] .. ")" end end
      if #parts > 0 then out[#out + 1] = "  - " .. label .. ": " .. table.concat(parts, "; ") end
    end
    top("most sent", map.calls, 8)
    top("cancelled, then sent within 10 s", map.after, 8)
  end
  return out
end

function Report.Markdown(data, journal)
  local lines = {
    "# Probe results", "",
    "Written by `tools/probe_report.lua`. NOT SEEN means the situation did not come up while playing. Nothing to do: it will.",
  }
  local answered = 0
  for _, db in ipairs(data.CnCProbeDB) do if db.results then
    answered = answered + 1
    local client = db.client or {}
    lines[#lines + 1] = ("\n## Client %s.%s (%s), add-on %s\n"):format(tostring(client.version), tostring(client.build), tostring(client.locale),
      tostring(db.addon))
    lines[#lines + 1] = ("%s sessions, %d results, %d clips.\n"):format(tostring(db.sessions), #(db.results or {}), #(db.clips or {}))
    lines[#lines + 1] = "| ID | Question | Answer | Detail |\n|---|---|---|---|"
    for _, answer in ipairs(Report.Answers(db)) do lines[#lines + 1] = "| " .. table.concat(answer, " | ") .. " |" end
    lines[#lines + 1] = "\n### Use of the wheel\n"
    Report.Usage(db, lines)
    if #(db.clips or {}) > 0 then
      lines[#lines + 1] = "\n### Clips\n"
      for i, clip in ipairs(db.clips) do
        lines[#lines + 1] = ("%d. %s%s, %s wheel: %s"):format(i, clip.why, clip.also and " (then " .. clip.also .. ")" or "",
          tostring(clip.map), tostring(clip.detail))
      end
    end
    if next(db.errors or {}) then
      lines[#lines + 1] = "\n### Errors\n"
      for _, message in ipairs(sorted((function(t) for k, e in pairs(db.errors) do t[k] = e.count end return t end)({}))) do
        lines[#lines + 1] = ("- %d x (%s) %s"):format(db.errors[message].count, tostring(db.errors[message].where), message)
      end
    end
  end end
  if answered == 0 then
    lines[#lines + 1] = "\nNothing from the silent probe yet: " .. (#data.CnCProbeDB > 0 and "the file is from the old manual one (before 1.0.0)."
      or "CnCProbe was not installed or not loaded.")
  end
  for _, db in ipairs(data.CnCDB) do
    local all = db.report and db.report.lines or {}
    lines[#lines + 1] = ("\n## Journal of the add-on (last %d lines)\n"):format(#all)
    for _, line in ipairs(Report.Journal(all)) do lines[#lines + 1] = line end
    if journal then
      lines[#lines + 1] = "\n```\n" .. table.concat(all, "\n", math.max(1, #all - 39)) .. "\n```"
    end
  end
  return table.concat(lines, "\n") .. "\n"
end

---------------------------------------------------------------------------

if arg and arg[0] and arg[0]:find("probe_report", 1, true) then
  local path = assert(arg[1], "usage: lua5.1 tools/probe_report.lua CommandAndConquer-rapport.txt [--clips]")
  local file = assert(io.open(path, "rb"))
  local data = Report.Parse(file:read("*a"))
  file:close()
  io.write(Report.Markdown(data, arg[2] == "--journal"))
  if arg[2] == "--clips" then
    for i, db in ipairs(data.CnCProbeDB) do
      if db.results and #(db.clips or {}) > 0 then
        os.execute("mkdir -p tools/clips")
        local name = ("tools/clips/%s-%d-%d.lua"):format(tostring((db.client or {}).build), db.clips[1].t or 0, i)
        local out = assert(io.open(name, "w"))
        out:write("-- Written by tools/probe_report.lua. Played again by tools/probesim.lua.\nreturn ", Report.Serialize(db.clips), "\n")
        out:close()
      end
    end
  end
end

return Report
